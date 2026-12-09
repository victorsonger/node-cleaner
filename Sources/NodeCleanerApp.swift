import AppKit
import SwiftUI

final class AppDelegate: NSObject, NSApplicationDelegate {
  func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }
}
@main struct NodeCleanerApp: App {
  @NSApplicationDelegateAdaptor(AppDelegate.self) var delegate
  @StateObject private var vm = Workspace()
  @AppStorage("showMenuBarIcon") private var inserted = true
  var body: some Scene {
    Window("NodeCleaner", id: "main") {
      MainWindow(vm: vm)
        .environment(\.locale, vm.language.locale)
        .onAppear {
          vm.theme.apply()
          vm.refresh()
          NSApp.activate(ignoringOtherApps: true)
        }
    }.defaultSize(width: 980, height: 620).windowStyle(.hiddenTitleBar)
      .commands {
        CommandGroup(replacing: .appSettings) {
          Button(vm.language.text("设置")) { vm.navigate(.settings) }.keyboardShortcut(",")
        }
        CommandMenu(vm.language.text("进程")) {
          Button(vm.language.text("刷新")) { vm.refresh() }.keyboardShortcut("r")
          Button(vm.language.text("切换侧边栏")) { vm.sidebar.toggle() }.keyboardShortcut(
            "s", modifiers: [.command, .option])
        }
      }
    MenuBarExtra(isInserted: $inserted) {
      MenuPanel(vm: vm).environment(\.locale, vm.language.locale)
    } label: {
      MenuLabel(vm: vm)
    }
    .menuBarExtraStyle(.window)
  }
}
struct MenuLabel: View {
  @ObservedObject var vm: Workspace
  var body: some View {
    HStack(spacing: 2) {
      Image(nsImage: asset("MenuBarHex"))
      if vm.badge && !vm.orphan.isEmpty { Text("\(vm.orphan.count)").monospacedDigit() }
    }.accessibilityLabel("NodeCleaner")
  }
}
