import SwiftUI

struct SettingsPane: View {
  @ObservedObject var vm: Workspace
  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 14) {
        section("外观主题") {
          HStack {
            caption("主题模式", "选择应用界面明暗风格")
            Spacer()
            ForEach(Theme.allCases, id: \.self) { mode in
              Button {
                vm.theme = mode
              } label: {
                VStack(spacing: 4) {
                  HStack(spacing: 0) {
                    Rectangle().fill(mode == .dark ? Color.gray.opacity(0.4) : .white)
                    Rectangle().fill(mode == .light ? Color.white : Color(white: 0.12))
                  }.overlay(alignment: .topLeading) {
                    VStack(alignment: .leading, spacing: 3) {
                      Capsule().fill(.gray.opacity(0.4)).frame(width: 22, height: 4)
                      Capsule().fill(.blue).frame(width: 15, height: 4)
                    }.padding(6)
                  }.frame(width: 52, height: 32).clipShape(RoundedRectangle(cornerRadius: 6))
                    .overlay(
                      RoundedRectangle(cornerRadius: 6).stroke(
                        vm.theme == mode ? Palette.blue : Palette.border,
                        lineWidth: vm.theme == mode ? 2 : 1))
                  Text(mode.rawValue).font(.caption).foregroundColor(
                    vm.theme == mode ? Palette.blue : .secondary)
                }
              }.buttonStyle(.plain)
            }
          }.padding(16)
        }
        section("菜单栏") {
          row("在菜单栏显示图标", "常驻顶部菜单栏，随时查看孤儿进程与内存状态", $vm.showMenu, preview: true)
          Divider()
          row("在菜单栏显示孤儿数量", "检测到可清理进程时在图标旁显示数字计数", $vm.badge).disabled(!vm.showMenu)
        }
        section("清理策略") {
          row("连同子进程一起清理", "结束目标进程时同步终止关联子进程树", $vm.children)
          Divider()
          row("无响应时强制 SIGKILL", "发送 SIGTERM 3 秒无响应后自动强制终止", $vm.force)
          Divider()
          row("清理受保护进程前二次确认", "选中活跃服务或应用组件时弹出安全提示", $vm.confirm)
        }
      }.padding(.horizontal, 28).padding(.vertical, 18)
    }.frame(maxWidth: .infinity, maxHeight: .infinity).background(Palette.inspector)
  }
  func section<V: View>(_ title: String, @ViewBuilder _ content: () -> V) -> some View {
    VStack(alignment: .leading, spacing: 5) {
      Text(title).font(.system(size: 12, weight: .semibold)).foregroundColor(.secondary).padding(
        .leading, 4)
      VStack(spacing: 0) { content() }.background(
        Palette.window, in: RoundedRectangle(cornerRadius: 12)
      )
      .overlay(RoundedRectangle(cornerRadius: 12).stroke(Palette.border))
    }
  }
  func caption(_ title: String, _ subtitle: String) -> some View {
    VStack(alignment: .leading, spacing: 3) {
      Text(title).font(.system(size: 13, weight: .medium))
      Text(subtitle).font(.caption).foregroundColor(.secondary)
    }
  }
  func row(_ title: String, _ subtitle: String, _ value: Binding<Bool>, preview: Bool = false)
    -> some View
  {
    HStack {
      caption(title, subtitle)
      Spacer()
      if preview {
        HStack(spacing: 3) {
          Glyph(name: "MenuBarHex", size: 16)
          Text("预览").font(.caption)
        }.padding(4).background(Palette.subtle, in: RoundedRectangle(cornerRadius: 6))
      }
      Toggle(title, isOn: value).labelsHidden().toggleStyle(.switch).controlSize(.small).tint(
        Palette.blue)
    }.padding(.horizontal, 16).frame(height: 52)
  }
}
