import Darwin
import Foundation

enum ProcessScanner {
  static func runCommand(_ launchPath: String, _ args: [String]) -> String {
    let task = Process()
    task.executableURL = URL(fileURLWithPath: launchPath)
    task.arguments = args
    let pipe = Pipe()
    task.standardOutput = pipe
    task.standardError = FileHandle.nullDevice
    do {
      try task.run()
      let data = pipe.fileHandleForReading.readDataToEndOfFile()
      task.waitUntilExit()
      return String(data: data, encoding: .utf8) ?? ""
    } catch {
      return ""
    }
  }

  static func fetchHealth() -> SystemHealth {
    let out = runCommand(
      "/usr/sbin/sysctl", ["kern.memorystatus_vm_pressure_level", "vm.swapusage"])
    var h = SystemHealth()
    for line in out.split(separator: "\n") {
      let s = String(line)
      if s.hasPrefix("kern.memorystatus_vm_pressure_level:") {
        if let val = Int(s.split(separator: ":").last?.trimmingCharacters(in: .whitespaces) ?? "") {
          h.memPressureLevel = val
        }
      } else if s.hasPrefix("vm.swapusage:") {
        h.swapTotalMB = extractNumber(in: s, after: "total = ") ?? 0
        h.swapUsedMB = extractNumber(in: s, after: "used = ") ?? 0
      }
    }
    return h
  }

  private static func extractNumber(in text: String, after prefix: String) -> Double? {
    guard let range = text.range(of: prefix) else { return nil }
    let rest = text[range.upperBound...]
    let numStr = rest.drop(while: { $0.isWhitespace }).prefix { $0.isNumber || $0 == "." }
    return Double(numStr)
  }

  struct Entry {
    let process: RawProc
    let path: String
    let identity: ProcessIdentity
  }

  static func snapshot() -> [Int32: Entry] {
    let output = runCommand("/bin/ps", ["-axww", "-o", "pid=,ppid=,%cpu=,rss=,etime=,args="])
    var entries = [Int32: Entry]()
    for line in output.split(separator: "\n") {
      let columns = line.split(maxSplits: 5, whereSeparator: \.isWhitespace)
      guard columns.count == 6, let pid = Int32(columns[0]), let parent = Int32(columns[1]),
        let cpu = Double(columns[2]), let rss = Double(columns[3]),
        let identity = ProcessIdentity.current(pid)
      else { continue }
      var buffer = [CChar](repeating: 0, count: 4096)
      guard proc_pidpath(pid, &buffer, UInt32(buffer.count)) > 0 else { continue }
      let path = String(cString: buffer)
      let process = RawProc(
        pid: pid, ppid: parent, cpu: cpu, rssMB: rss / 1024,
        etime: String(columns[4]), displayName: URL(fileURLWithPath: path).lastPathComponent,
        args: String(columns[5]))
      entries[pid] = Entry(process: process, path: path, identity: identity)
    }
    return entries
  }

  static func arguments(_ pid: Int32) -> [String] {
    var mib = [CTL_KERN, KERN_PROCARGS2, pid]
    var length = 0
    guard sysctl(&mib, 3, nil, &length, nil, 0) == 0, length > 4 else { return [] }
    var bytes = [UInt8](repeating: 0, count: length)
    guard sysctl(&mib, 3, &bytes, &length, nil, 0) == 0 else { return [] }
    let count = bytes.withUnsafeBytes { Int($0.loadUnaligned(as: Int32.self)) }
    guard count > 0, let end = bytes[4..<length].firstIndex(of: 0) else { return [] }
    var i = end
    while i < length && bytes[i] == 0 { i += 1 }
    var args = [String]()
    while i < length && args.count < count {
      let j = bytes[i..<length].firstIndex(of: 0) ?? length
      args.append(String(decoding: bytes[i..<j], as: UTF8.self))
      i = j + 1
    }
    return args
  }

  static func appName(_ path: String) -> String? {
    guard let component = path.split(separator: "/").first(where: { $0.hasSuffix(".app") }) else {
      return nil
    }
    let name = String(component.dropLast(4))
    return ["Visual Studio Code": "VS Code", "Feishu": "Lark"][name] ?? name
  }

  static func scan() -> ([NodeProcItem], SystemHealth) {
    let table = snapshot()
    let children = Dictionary(grouping: table.values, by: { $0.process.ppid })
    // Only a detached, known worker executable/entry point is automatically cleanable.
    // A launchd parent alone is also normal for user services.
    var workers = Set<Int32>()
    var argv = [Int32: [String]]()
    for entry in table.values {
      let p = entry.process
      guard p.displayName == "node" || p.displayName == "cursor-agent-worker" else { continue }
      let args = arguments(p.pid)
      argv[p.pid] = args
      let script = args.dropFirst().first.map { URL(fileURLWithPath: $0).lastPathComponent } ?? ""
      if p.ppid == 1
        && (p.displayName == "cursor-agent-worker"
          || ["cursor-agent-worker", "cursor-agent-worker.js", "cursor-agent-worker.mjs"].contains(
            script))
      {
        workers.insert(p.pid)
      }
    }
    var items = [NodeProcItem]()
    for (pid, args) in argv {
      guard let entry = table[pid] else { continue }
      let p = entry.process
      var chain = [Entry]()
      var current = p.ppid
      var visited: Set<Int32> = [pid]
      while current > 1, visited.insert(current).inserted, let parent = table[current] {
        chain.append(parent)
        current = parent.process.ppid
      }
      let lineage = Array(chain.reversed()) + [entry]
      let owner = lineage.first { appName($0.path) != nil }
      let host = owner.flatMap { appName($0.path) }
      var hostIdentity: ProcessIdentity?
      if let owner, let range = owner.path.range(of: ".app/") {
        let url = URL(fileURLWithPath: String(owner.path[..<range.upperBound]))
        if let executable = Bundle(url: url)?.executableURL?.resolvingSymlinksInPath() {
          hostIdentity =
            lineage.first {
              URL(fileURLWithPath: $0.path).resolvingSymlinksInPath().path == executable.path
            }?.identity
        }
      }
      let category: ProcessCategory
      if workers.contains(pid) {
        category = .orphanWorker
      } else if chain.contains(where: { workers.contains($0.process.pid) }) {
        category = .orphanMCP
      } else if appName(entry.path) != nil
        || ["Cursor", "VS Code", "Antigravity", "Lark"].contains(host ?? "")
      {
        category = .protectedApp
      } else if p.ppid == 1 {
        category = .daemonScript
      } else {
        category = .activeNode
      }
      var queue = children[pid] ?? []
      var descendants = Set<ProcessIdentity>()
      while let child = queue.popLast() {
        if child.process.pid != pid && descendants.insert(child.identity).inserted {
          queue.append(contentsOf: children[child.process.pid] ?? [])
        }
      }
      let script = args.dropFirst().first {
        $0.hasPrefix("/") && FileManager.default.fileExists(atPath: $0)
      }
      let title = (script as NSString?)?.lastPathComponent ?? p.displayName
      let crumbs = chain.reversed().map {
        "\(appName($0.path) ?? $0.process.displayName) (\($0.process.pid))"
      }
      items.append(
        NodeProcItem(
          pid: pid, ppid: p.ppid, cpu: p.cpu, rssMB: p.rssMB,
          etime: p.etime, shortTitle: title, args: p.args,
          parentChain: crumbs.isEmpty && p.ppid == 1
            ? "launchd (1)" : crumbs.joined(separator: " › "),
          category: category, reason: category.isCleanable ? "所属 Worker 已脱离宿主" : category.rawValue,
          descendants: descendants, identity: entry.identity, hostIdentity: hostIdentity,
          hostApp: host ?? "独立进程",
          executablePath: script ?? entry.path))
    }
    return (items.sorted { $0.pid < $1.pid }, fetchHealth())
  }
}

struct ProcessIdentity: Hashable {
  let pid: Int32
  let seconds: UInt64
  let microseconds: UInt64
  static func current(_ pid: Int32) -> Self? {
    var info = proc_bsdinfo()
    let size = Int32(MemoryLayout.size(ofValue: info))
    guard pid > 1, proc_pidinfo(pid, PROC_PIDTBSDINFO, 0, &info, size) == size else { return nil }
    return Self(pid: pid, seconds: info.pbi_start_tvsec, microseconds: info.pbi_start_tvusec)
  }
}
