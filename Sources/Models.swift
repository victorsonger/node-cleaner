import AppKit
import Foundation
import SwiftUI

// MARK: - Data Models

enum ProcessCategory: String, CaseIterable {
  case orphanWorker = "孤儿 Worker"
  case orphanMCP = "孤儿 MCP"
  case orphanNode = "孤儿 Node"
  case daemonScript = "常驻脚本"
  case protectedApp = "应用组件"
  case activeNode = "活跃 Node"

  var isCleanable: Bool {
    switch self {
    case .orphanWorker, .orphanMCP, .orphanNode:
      return true
    case .daemonScript, .protectedApp, .activeNode:
      return false
    }
  }

  var color: Color {
    switch self {
    case .orphanWorker: return .red
    case .orphanMCP: return .orange
    case .orphanNode: return Color(red: 0.85, green: 0.55, blue: 0.0)
    case .daemonScript: return .purple
    case .protectedApp: return .blue
    case .activeNode: return Color(red: 0.05, green: 0.62, blue: 0.42)
    }
  }
}

struct RawProc {
  let pid: Int32
  let ppid: Int32
  let cpu: Double
  let rssMB: Double
  let etime: String
  let displayName: String
  let args: String
}

struct NodeProcItem: Identifiable, Hashable {
  var id: Int32 { pid }
  let pid: Int32
  let ppid: Int32
  let cpu: Double
  let rssMB: Double
  let etime: String
  let shortTitle: String
  let args: String
  let parentChain: String
  let category: ProcessCategory
  let reason: String
  let descendants: Set<ProcessIdentity>
  let identity: ProcessIdentity
  let hostIdentity: ProcessIdentity?
  let hostApp: String
  let executablePath: String?
  var runtime: Int {
    let parts = etime.components(separatedBy: "-")
    return (parts.count == 2 ? (Int(parts[0]) ?? 0) * 86400 : 0)
      + parts.last!.split(separator: ":").reduce(0) { $0 * 60 + (Int($1) ?? 0) }
  }

  var isCleanable: Bool { category.isCleanable }
}

struct SystemHealth {
  var swapUsedMB: Double = 0
  var swapTotalMB: Double = 0
  var memPressureLevel: Int = 0

  var pressureText: String {
    switch memPressureLevel {
    case 1: return "正常"
    case 2: return "警告"
    case 4: return "严重"
    default: return "未知"
    }
  }

  var pressureColor: Color {
    switch memPressureLevel {
    case 1: return Color(red: 0.05, green: 0.62, blue: 0.42)
    case 2: return .orange
    case 4: return .red
    default: return .secondary
    }
  }
}
