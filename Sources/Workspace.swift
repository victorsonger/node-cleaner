import AppKit
import SwiftUI

enum Destination: Hashable {
  case all, cleanable, active, protected, settings
  case host(String)
  func title(in language: AppLanguage) -> String {
    switch self {
    case .all: return language.text("全部 Node")
    case .cleanable: return language.text("可清理孤儿")
    case .active: return language.text("活跃进程")
    case .protected: return language.text("应用组件")
    case .settings: return language.text("设置")
    case .host(let name): return language.hostName(name)
    }
  }
}
enum Sorting: String, CaseIterable {
  case memory = "内存"
  case cpu = "CPU"
  case time = "运行时间"
  case pid = "PID"
}
enum Theme: String, CaseIterable {
  case system = "跟随系统"
  case light = "浅色"
  case dark = "深色"
  func apply() {
    NSApp.appearance =
      self == .system ? nil : NSAppearance(named: self == .light ? .aqua : .darkAqua)
  }
}
func memory(_ mb: Double) -> String {
  mb >= 1024 ? String(format: "%.2f GB", mb / 1024) : String(format: "%.1f MB", mb)
}
extension Array where Element == NodeProcItem {
  var total: Double { reduce(0) { $0 + $1.rssMB } }
}
@MainActor final class Workspace: ObservableObject {
  @AppStorage("appLanguage") var language = AppLanguage.system
  @AppStorage("appearanceMode") var theme = Theme.system { didSet { theme.apply() } }
  @AppStorage("showMenuBarIcon") var showMenu = true
  @AppStorage("showOrphanBadgeInMenuBar") var badge = true
  @AppStorage("includeDescendants") var children = true
  @AppStorage("forceKillFallback") var force = true
  @AppStorage("confirmProtectedKill") var confirm = true
  @Published var items: [NodeProcItem] = []
  @Published var health = SystemHealth()
  @Published var destination = Destination.all
  @Published var previous = Destination.all
  @Published var query = ""
  @Published var sort = Sorting.memory
  @Published var selected = Set<ProcessIdentity>()
  @Published var expanded: ProcessIdentity?
  @Published var focus: ProcessIdentity?
  @Published var busy = false
  @Published var status: ((AppLanguage) -> String)?
  @Published var sidebar = true
  private var timer: Timer?
  init() {
    let timer = Timer(timeInterval: 12, repeats: true) { [weak self] _ in
      Task { @MainActor in
        guard let self, self.showMenu, !self.editing else { return }
        self.refresh()
      }
    }
    RunLoop.main.add(timer, forMode: .common)
    self.timer = timer
  }
  deinit { timer?.invalidate() }
  var editing = false
  var orphan: [NodeProcItem] { items.filter(\.isCleanable) }
  var hosts: [String: [NodeProcItem]] { Dictionary(grouping: items, by: \.hostApp) }
  func scope(_ dest: Destination) -> [NodeProcItem] {
    items.filter {
      switch dest {
      case .cleanable: return $0.isCleanable
      case .active: return [.activeNode, .daemonScript].contains($0.category)
      case .protected: return $0.category == .protectedApp
      case .host(let name): return $0.hostApp == name
      default: return true
      }
    }
  }
  var visible: [NodeProcItem] {
    scope(destination).filter {
      query.isEmpty
        || "\($0.pid) \($0.shortTitle) \($0.args) \($0.parentChain)"
          .localizedCaseInsensitiveContains(query)
    }.sorted {
      switch sort {
      case .memory where $0.rssMB != $1.rssMB: return $0.rssMB > $1.rssMB
      case .cpu where $0.cpu != $1.cpu: return $0.cpu > $1.cpu
      case .time where $0.runtime != $1.runtime: return $0.runtime > $1.runtime
      default: return $0.pid < $1.pid
      }
    }
  }
  var selectedHost: ProcessIdentity? {
    guard case .host = destination, query.isEmpty else { return nil }
    let members = scope(destination)
    guard let id = members.first?.hostIdentity, members.allSatisfy({ $0.hostIdentity == id }),
      selected == Set(members.map(\.identity))
    else { return nil }
    return id
  }
  func navigate(_ dest: Destination) {
    if dest == .settings && destination == .settings {
      destination = previous
    } else {
      if destination != .settings { previous = destination }
      destination = dest
    }
    expanded = nil
    focus = nil
    selected.removeAll()
  }
  func toggle(_ id: ProcessIdentity) {
    focus = id
    expanded = expanded == id ? nil : id
  }
  func refresh() {
    guard !busy else { return }
    busy = true
    Task {
      let snapshot = await Task.detached(priority: .utility) { ProcessScanner.scan() }.value
      items = snapshot.0
      health = snapshot.1
      let live = Set(items.map(\.identity))
      selected.formIntersection(live)
      if let expanded, !live.contains(expanded) { self.expanded = nil }
      if let focus, !live.contains(focus) { self.focus = nil }
      busy = false
    }
  }
  func clean(_ requested: [NodeProcItem], host: ProcessIdentity? = nil) {
    guard !busy, !requested.isEmpty else { return }
    if let host, selectedHost != host { return }
    let hostName = requested.first?.hostApp ?? ""
    if confirm && (host != nil || requested.contains(where: { !$0.isCleanable })) {
      let dialog = NSAlert()
      dialog.alertStyle = .warning
      dialog.messageText = language.text("confirm.selection", requested.count)
      dialog.informativeText = language.text("其中包含正在运行的服务或应用组件。结束后，所属应用的功能可能中断。")
      if let host {
        dialog.messageText = language.text("confirm.host", hostName)
        dialog.informativeText =
          language.text("confirm.host.detail", String(host.pid), requested.count)
      }
      dialog.addButton(withTitle: language.text("取消"))
      dialog.addButton(withTitle: language.text("结束进程"))
      guard dialog.runModal() == .alertSecondButtonReturn else { return }
    }
    busy = true
    let include = children
    let fallback = force
    Task {
      let message = await Task.detached {
        let fresh = ProcessScanner.scan().0
        let byID = Dictionary(uniqueKeysWithValues: fresh.map { ($0.identity, $0) })
        var targets = Set<ProcessIdentity>()
        if let host {
          let members = fresh.filter { $0.hostApp == hostName }
          guard !members.isEmpty, members.allSatisfy({ $0.hostIdentity == host }),
            Set(members.map(\.identity)) == Set(requested.map(\.identity)),
            ProcessIdentity.current(host.pid) == host
          else {
            return { (language: AppLanguage) in language.text("应用进程已变化，请重新检查并全选。") }
          }
          targets.insert(host)
        }
        var skipped = 0
        for old in requested {
          guard let item = byID[old.identity], !old.isCleanable || item.isCleanable else {
            skipped += 1
            continue
          }
          targets.insert(item.identity)
          if include { targets.formUnion(old.descendants.intersection(item.descendants)) }
        }
        var sent = Set<ProcessIdentity>()
        for id in targets {
          if ProcessIdentity.current(id.pid) == id && kill(id.pid, SIGTERM) == 0 {
            sent.insert(id)
          } else {
            skipped += 1
          }
        }
        if !sent.isEmpty { try? await Task.sleep(nanoseconds: 3_000_000_000) }
        var forced = 0
        if fallback {
          for id in sent where ProcessIdentity.current(id.pid) == id {
            if kill(id.pid, SIGKILL) == 0 { forced += 1 }
          }
          if forced > 0 { try? await Task.sleep(nanoseconds: 300_000_000) }
        }
        let ended = sent.filter { id in
          if let current = ProcessIdentity.current(id.pid) { return current != id }
          return kill(id.pid, 0) == -1 && errno == ESRCH
        }.count
        return { (language: AppLanguage) in
          language.text("result.summary", ended, forced, skipped + sent.count - ended)
        }
      }.value
      status = message
      busy = false
      refresh()
    }
  }
}
