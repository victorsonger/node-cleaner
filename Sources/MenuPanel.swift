import AppKit
import SwiftUI

struct MenuPanel: View {
  @ObservedObject var vm: Workspace
  @Environment(\.openWindow) var openWindow
  @State private var panelAnchor = NSView()

  private func openMain() {
    panelAnchor.window?.close()
    NSApp.setActivationPolicy(.regular)
    openWindow(id: "main")
    NSApp.activate(ignoringOtherApps: true)
  }
  var body: some View {
    let orphans = vm.orphan
    VStack(alignment: .leading, spacing: 12) {
      HStack {
        VStack(alignment: .leading, spacing: 3) {
          Text("可清理孤儿 · \(orphans.count) 个").font(.headline).monospacedDigit()
          if !orphans.isEmpty {
            Text("预计释放 \(memory(orphans.total))").font(.caption).foregroundColor(.secondary)
          }
        }
        Spacer()
        if !orphans.isEmpty {
          Button("一键清理") { vm.clean(orphans) }.buttonStyle(.borderedProminent).tint(.red)
            .disabled(vm.busy)
        }
      }
      HealthCard(health: vm.health, compact: true)
      HStack {
        Text("内存占用排行").font(.caption).foregroundColor(.secondary)
        Spacer()
        IconButton(name: "Refresh", label: "刷新") { vm.refresh() }.keyboardShortcut("r").disabled(vm.busy)
        IconButton(name: "ExternalLink", label: "打开主窗口", action: openMain)
      }
      ForEach(Array(vm.items.sorted { $0.rssMB > $1.rssMB }.prefix(4))) { item in
        HStack(spacing: 8) {
          Circle().fill(item.category.color).frame(width: 7, height: 7)
          VStack(alignment: .leading, spacing: 2) {
            Text(item.shortTitle).font(.system(size: 12, weight: .semibold, design: .monospaced))
              .lineLimit(1)
            Text(item.isCleanable ? item.category.rawValue : item.hostApp).font(.caption)
              .foregroundColor(.secondary)
          }
          Spacer()
          Text(memory(item.rssMB)).font(.system(size: 11, design: .monospaced))
          if item.isCleanable {
            IconButton(name: "Close", label: "结束此进程", size: 20) { vm.clean([item]) }.disabled(
              vm.busy)
          }
        }.padding(.horizontal, 8).frame(height: 39).background(
          item.isCleanable ? Palette.hover : .clear, in: RoundedRectangle(cornerRadius: 8))
      }
      if vm.items.isEmpty { Text(vm.busy ? "正在扫描…" : "当前没有 Node 进程").foregroundColor(.secondary) }
      if let status = vm.status { Text(status).font(.caption).foregroundColor(.secondary) }
      Divider()
      HStack {
        Button("打开主窗口  ⌘O", action: openMain).keyboardShortcut("o").foregroundColor(Palette.blue)
        Spacer()
        Button("退出") { NSApp.terminate(nil) }
      }.buttonStyle(.plain)
    }.padding(16).frame(width: 360).background(Palette.window)
      .background(PanelAnchor(view: panelAnchor))
  }
}

private struct PanelAnchor: NSViewRepresentable {
  let view: NSView

  func makeNSView(context: Context) -> NSView { view }
  func updateNSView(_ view: NSView, context: Context) {}
}
