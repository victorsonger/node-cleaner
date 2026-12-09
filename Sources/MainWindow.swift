import AppKit
import SwiftUI

private enum SidebarInsets {
  static let list: CGFloat = 12
  static let row: CGFloat = 10
  static var content: CGFloat { list + row }
}

struct MainWindow: View {
  static let toolbarHeight: CGFloat = 52
  @ObservedObject var vm: Workspace
  @FocusState private var searching: Bool
  var sideToggle: some View {
    IconButton(name: "SidebarToggle", label: vm.language.text("切换侧边栏 ⌘⌥S")) { vm.sidebar.toggle() }
  }
  var body: some View {
    HStack(spacing: 0) {
      if vm.sidebar {
        sidebar.frame(width: 219)
        Divider()
      }
      VStack(spacing: 0) {
        toolbar
        Divider()
        if vm.destination == .settings {
          SettingsPane(vm: vm)
        } else {
          list.simultaneousGesture(TapGesture().onEnded { searching = false })
        }
      }
    }.background(Palette.window).frame(minWidth: 860, minHeight: 540)
      .background(
        ListKeyboard { event in
          guard !searching, vm.destination != .settings else { return false }
          let modifiers = event.modifierFlags.intersection([.command, .control, .option, .shift])
          if modifiers == .command && event.charactersIgnoringModifiers == "a" {
            vm.selected = Set(vm.visible.map(\.identity))
            return true
          }
          guard modifiers.isEmpty else { return false }
          switch event.keyCode {
          case 53:
            if vm.expanded != nil { vm.expanded = nil } else { vm.selected.removeAll() }
          case 49:
            if let id = vm.focus ?? vm.visible.first?.identity { vm.toggle(id) }
          case 125, 126:
            let list = vm.visible
            guard !list.isEmpty else { return false }
            let index =
              list.firstIndex { $0.identity == vm.focus }
              ?? (event.keyCode == 125 ? -1 : list.count)
            vm.focus =
              list[min(list.count - 1, max(0, index + (event.keyCode == 125 ? 1 : -1)))].identity
          default: return false
          }
          return true
        }
      )
      .background(WindowTitlebarHeight(height: Self.toolbarHeight))
      .ignoresSafeArea(.container, edges: .top)
      .onChange(of: searching) { vm.editing = $0 }
      .onDisappear { vm.editing = false }
  }
  var sidebar: some View {
    VStack(alignment: .leading, spacing: 0) {
      HStack {
        Spacer()
        sideToggle
      }.padding(.trailing, 14).frame(height: Self.toolbarHeight)
      ScrollView {
        VStack(alignment: .leading, spacing: 2) {
          subhead(vm.language.text("视图"))
          ForEach([Destination.cleanable, .all, .protected, .active], id: \.self) { d in
            nav(
              d, String(vm.scope(d).count),
              d == .cleanable ? .red : d == .protected ? .blue : .green)
          }
          subhead(vm.language.text("按应用")).padding(.top, 12)
          ForEach(vm.hosts.keys.sorted(), id: \.self) { name in
            let items = vm.hosts[name] ?? []
            nav(
              .host(name),
              "\(items.count) · "
                + memory(items.total).replacingOccurrences(of: " GB", with: "G")
                .replacingOccurrences(of: " MB", with: "M"),
              items.contains(where: \.isCleanable) ? .red : .green)
          }
        }.padding(.horizontal, SidebarInsets.list)
      }
      HealthCard(health: vm.health, language: vm.language).padding(12)
      Divider()
      Button {
        vm.navigate(.settings)
      } label: {
        HStack {
          Glyph(name: "Gear")
          Text(vm.language.text("设置"))
          Spacer()
          Text("⌘,").foregroundColor(.secondary)
        }
        .padding(.horizontal, 10).frame(height: 30).background(
          vm.destination == .settings ? Palette.blue.opacity(0.15) : .clear,
          in: RoundedRectangle(cornerRadius: 7))
      }.buttonStyle(.plain).padding(.horizontal, 10).padding(.vertical, 6)
    }.background(Palette.sidebar)
  }
  func subhead(_ title: String) -> some View {
    Text(title).font(.system(size: 11)).foregroundColor(Palette.muted).padding(
      .leading, SidebarInsets.row
    )
    .padding(.vertical, 6)
  }
  func nav(_ dest: Destination, _ count: String, _ color: Color) -> some View {
    Button {
      vm.navigate(dest)
    } label: {
      HStack(spacing: 8) {
        Circle().fill(color).frame(width: 7, height: 7)
        Text(dest.title(in: vm.language)).lineLimit(1)
        Spacer(minLength: 2)
        Text(count).font(.system(size: 11, design: .monospaced)).foregroundColor(
          dest == .cleanable ? .red : .secondary)
      }.padding(.horizontal, SidebarInsets.row).frame(height: 30).contentShape(Rectangle())
        .background(
          vm.destination == dest ? Palette.blue.opacity(0.16) : .clear,
          in: RoundedRectangle(cornerRadius: 7))
    }.buttonStyle(.plain).foregroundColor(vm.destination == dest ? Palette.blue : .primary)
  }
  var toolbar: some View {
    HStack(spacing: 10) {
      if !vm.sidebar { sideToggle.padding(.leading, 64 + SidebarInsets.content - 8) }
      Text(vm.destination.title(in: vm.language)).font(.system(size: 15, weight: .bold)).lineLimit(
        1)
      if vm.destination == .settings {
        Text(vm.language.text("外观、菜单栏与清理策略")).font(.caption).foregroundColor(.secondary)
        Spacer()
      } else {
        let visible = vm.visible
        ViewThatFits {
          Text(vm.language.text("process.summary", visible.count, memory(visible.total)))
          Text(vm.language.text("items.count", visible.count))
        }
        .font(.caption).padding(.horizontal, 8).padding(.vertical, 3).background(
          Palette.subtle, in: Capsule())
        Spacer(minLength: 0)
        HStack(spacing: 5) {
          Glyph(name: "Search")
          TextField(vm.language.text("搜索进程、PID、命令…"), text: $vm.query).textFieldStyle(.plain)
            .focused($searching)
          if !vm.query.isEmpty {
            Button {
              vm.query = ""
            } label: {
              Glyph(name: "Close")
            }.buttonStyle(.plain)
          }
        }.padding(.horizontal, 8).frame(minWidth: 90, maxWidth: 220).frame(height: 28).background(
          Palette.subtle, in: RoundedRectangle(cornerRadius: 7))
        Menu {
          Picker(vm.language.text("排序"), selection: $vm.sort) {
            ForEach(Sorting.allCases, id: \.self) { Text(vm.language.text($0.rawValue)).tag($0) }
          }
        } label: {
          Text(vm.language.text(vm.sort.rawValue))
        }.fixedSize()
        IconButton(name: "Refresh", label: vm.language.text("刷新 ⌘R")) { vm.refresh() }.disabled(
          vm.busy)
      }
    }.padding(.horizontal, 20).frame(height: Self.toolbarHeight)
  }
  var list: some View {
    let visible = vm.visible
    return ZStack(alignment: .bottom) {
      if visible.isEmpty {
        VStack(spacing: 12) {
          Image(systemName: vm.query.isEmpty ? "checkmark.circle" : "magnifyingglass").font(
            .largeTitle
          ).foregroundColor(vm.query.isEmpty ? .green : .secondary)
          Text(
            !vm.query.isEmpty
              ? vm.language.text("没有匹配的进程")
              : vm.destination == .cleanable
                ? vm.language.text("很干净！当前没有检测到孤儿 / 无用 Node 进程")
                : vm.language.text("当前没有匹配的 Node 进程"))
          if !vm.query.isEmpty {
            Button(vm.language.text("清除搜索条件")) { vm.query = "" }
          } else if vm.destination != .all {
            Button(vm.language.text("show.all", vm.items.count)) { vm.navigate(.all) }
          }
        }.frame(maxWidth: .infinity, maxHeight: .infinity)
      } else {
        ScrollViewReader { reader in
          ScrollView {
            LazyVStack(alignment: .leading, spacing: 4) {
              if case .host = vm.destination {
                selectAll(visible)
              } else if vm.destination == .cleanable {
                selectAll(visible)
              }
              rows(visible)
            }.padding(.horizontal, 20).padding(.top, 10).padding(.bottom, 76)
          }.onChange(of: vm.focus) { if let id = $0 { reader.scrollTo(id) } }
        }
      }
      VStack(spacing: 5) {
        if let status = vm.status {
          HStack {
            Text(status(vm.language))
            Button {
              vm.status = nil
            } label: {
              Glyph(name: "Close")
            }.buttonStyle(.plain)
          }
          .padding(8).background(.regularMaterial, in: Capsule())
        }
        if !vm.selected.isEmpty {
          let picked = vm.items.filter { vm.selected.contains($0.identity) }
          HStack(spacing: 12) {
            Text(vm.language.text("selection.count", picked.count)).bold()
            Text(vm.language.text("memory.estimate", memory(picked.total))).foregroundColor(
              Palette.green)
            Button(vm.language.text("取消")) { vm.selected.removeAll() }
            if let host = vm.selectedHost {
              Button(vm.language.text("end.host", vm.destination.title(in: vm.language))) {
                vm.clean(picked, host: host)
              }.foregroundColor(.red).disabled(vm.busy)
            }
            Button {
              vm.clean(picked)
            } label: {
              HStack {
                Glyph(name: "Trash")
                Text(vm.language.text("clean.selected", picked.count))
              }
            }
            .buttonStyle(.borderedProminent).tint(.red).disabled(vm.busy)
          }.padding(9).padding(.leading, 6).background(
            .regularMaterial, in: RoundedRectangle(cornerRadius: 14)
          )
          .overlay(RoundedRectangle(cornerRadius: 14).stroke(Palette.border)).shadow(
            color: .black.opacity(0.14), radius: 7, y: 3)
        }
      }.padding(.bottom, 12).font(.system(size: 12)).animation(
        .easeOut(duration: 0.16), value: vm.selected.isEmpty)
    }
  }
  func selectAll(_ items: [NodeProcItem]) -> some View {
    let ids = Set(items.map(\.identity))
    let all = ids.isSubset(of: vm.selected)
    return HStack {
      Spacer()
      Button(all ? vm.language.text("取消全选") : vm.language.text("全选")) {
        if all { vm.selected.subtract(ids) } else { vm.selected = ids }
      }.buttonStyle(.plain).foregroundColor(Palette.blue)
    }.frame(height: 24)
  }
  func rows(_ items: [NodeProcItem]) -> some View {
    ForEach(items) { item in ProcessRow(vm: vm, item: item).id(item.identity) }
  }
}

struct ListKeyboard: NSViewRepresentable {
  let handle: (NSEvent) -> Bool
  final class KeyView: NSView {
    var handle: ((NSEvent) -> Bool)?
    private var monitor: Any?
    override func viewDidMoveToWindow() {
      super.viewDidMoveToWindow()
      if let monitor {
        NSEvent.removeMonitor(monitor)
        self.monitor = nil
      }
      guard window != nil else { return }
      monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
        guard let self, let window = self.window, window.isKeyWindow,
          self.handle?(event) == true
        else { return event }
        return nil
      }
    }
    deinit { if let monitor { NSEvent.removeMonitor(monitor) } }
  }
  func makeNSView(context: Context) -> KeyView { KeyView() }
  func updateNSView(_ view: KeyView, context: Context) { view.handle = handle }
}

private struct WindowTitlebarHeight: NSViewRepresentable {
  let height: CGFloat

  final class Anchor: NSView {
    var headerHeight: CGFloat = 0
    override func viewDidMoveToWindow() {
      super.viewDidMoveToWindow()
      NotificationCenter.default.removeObserver(self)
      guard let window else { return }
      for name in [
        NSWindow.didResizeNotification, NSWindow.didBecomeKeyNotification,
        NSWindow.didExitFullScreenNotification,
      ] {
        NotificationCenter.default.addObserver(
          self, selector: #selector(scheduleAlignment),
          name: name, object: window)
      }
      scheduleAlignment()
    }

    @objc func scheduleAlignment() {
      DispatchQueue.main.async { [weak self] in self?.alignButtons() }
    }

    private func alignButtons() {
      guard let window, !window.styleMask.contains(.fullScreen) else { return }
      guard let close = window.standardWindowButton(.closeButton) else { return }
      let offsetX = SidebarInsets.content - close.convert(close.bounds, to: nil).minX
      let center = NSPoint(x: 0, y: window.frame.height - headerHeight / 2)
      for type: NSWindow.ButtonType in [.closeButton, .miniaturizeButton, .zoomButton] {
        guard let button = window.standardWindowButton(type), let parent = button.superview else {
          continue
        }
        let y = parent.convert(center, from: nil).y - button.frame.height / 2
        if abs(offsetX) > 0.01 || abs(button.frame.minY - y) > 0.01 {
          button.setFrameOrigin(NSPoint(x: button.frame.minX + offsetX, y: y))
        }
      }
    }
  }

  func makeNSView(context: Context) -> Anchor {
    let anchor = Anchor()
    anchor.headerHeight = height
    return anchor
  }

  func updateNSView(_ view: Anchor, context: Context) { view.scheduleAlignment() }
}
