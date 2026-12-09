import AppKit
import SwiftUI

struct ProcessRow: View {
  @ObservedObject var vm: Workspace
  let item: NodeProcItem
  @State private var hovered = false
  @State private var copied = false
  var expanded: Bool { vm.expanded == item.identity }
  var checked: Bool { vm.selected.contains(item.identity) }
  var tint: Color { item.category.color }
  var body: some View {
    VStack(spacing: 0) {
      HStack(spacing: 9) {
        Button {
          vm.focus = item.identity
          if checked {
            vm.selected.remove(item.identity)
          } else {
            vm.selected.insert(item.identity)
          }
        } label: {
          RoundedRectangle(cornerRadius: 4).fill(checked ? Palette.blue : Palette.window)
            .overlay(
              RoundedRectangle(cornerRadius: 4).stroke(checked ? Palette.blue : Palette.border)
            )
            .overlay {
              if checked {
                Image(systemName: "checkmark").font(.system(size: 10, weight: .bold))
                  .foregroundColor(.white)
              }
            }
            .frame(width: 16, height: 16)
        }.buttonStyle(.plain).accessibilityLabel(vm.language.text("select.item", item.shortTitle))
        Circle().fill(tint).frame(width: 7, height: 7)
        VStack(alignment: .leading, spacing: 4) {
          HStack(spacing: 6) {
            Text(item.shortTitle).font(.system(size: 13, weight: .semibold, design: .monospaced))
              .lineLimit(1).truncationMode(.middle)
            if expanded {
              badge(vm.language.text(item.category.rawValue), tint)
            } else if !item.descendants.isEmpty {
              badge(vm.language.text("child.count", item.descendants.count), Palette.muted)
            }
          }
          Text(
            vm.language.text(
              "row.summary", vm.language.text(item.category.rawValue), String(item.pid), item.etime)
              + (item.category == .orphanWorker ? vm.language.text(" · 父进程已退出") : "")
          )
          .font(.system(size: 11)).foregroundColor(Palette.muted).lineLimit(1)
        }
        Spacer(minLength: 0)
        HStack(spacing: 1.5) {
          ForEach(0..<8) { i in
            RoundedRectangle(cornerRadius: 1.5).fill(
              i < max(1, Int(ceil(min(1, item.rssMB / 512) * 8)))
                ? (item.isCleanable ? tint : Color.gray) : Palette.border
            ).frame(width: 6.5, height: 5)
          }
        }
        Text(memory(item.rssMB)).font(.system(size: 12, weight: .semibold, design: .monospaced))
          .frame(width: 74, alignment: .trailing)
        Text(String(format: "%.1f%%", item.cpu)).font(.system(size: 11, design: .monospaced))
          .foregroundColor(item.cpu >= 30 ? .orange : .secondary).frame(
            width: 46, alignment: .trailing)
        ZStack(alignment: .trailing) {
          if hovered || expanded {
            HStack(spacing: 4) {
              IconButton(
                name: expanded ? "ChevronUp" : "Info", label: vm.language.text("进程详情"), size: 24
              ) {
                vm.toggle(item.identity)
              }
              if !expanded {
                IconButton(name: "Close", label: vm.language.text("结束此进程"), size: 24) {
                  vm.clean([item])
                }.disabled(
                  vm.busy)
              }
            }
          }
        }.frame(width: 52)
      }.padding(.horizontal, 12).frame(height: 54).contentShape(Rectangle()).onTapGesture {
        vm.toggle(item.identity)
      }
      if expanded {
        Divider()
        details
      }
    }.background(expanded || checked ? Palette.selected : hovered ? Palette.hover : .clear)
      .clipShape(RoundedRectangle(cornerRadius: expanded ? 12 : 10))
      .overlay(
        RoundedRectangle(cornerRadius: expanded ? 12 : 10).stroke(
          checked
            ? Palette.blue
            : expanded || vm.focus == item.identity ? Palette.blue.opacity(0.35) : .clear)
      )
      .onHover { hovered = $0 }
  }
  func badge(_ text: String, _ color: Color) -> some View {
    Text(text).font(.system(size: 10)).lineLimit(1).foregroundColor(color).padding(.horizontal, 6)
      .padding(.vertical, 2).background(color.opacity(0.13), in: Capsule())
  }
  var details: some View {
    VStack(alignment: .leading, spacing: 10) {
      HStack(alignment: .center) {
        Text(vm.language.text("父链")).foregroundColor(.secondary)
        ScrollView(.horizontal, showsIndicators: false) {
          HStack {
            Text(item.parentChain)
            Text("›")
            Text(verbatim: "\(item.shortTitle) (\(item.pid))").bold().foregroundColor(Palette.green)
          }
          .font(.system(size: 11, design: .monospaced)).textSelection(.enabled)
        }.fixedSize(horizontal: false, vertical: true)
      }
      HStack(alignment: .top) {
        Text(vm.language.text("命令")).foregroundColor(.secondary)
        HStack(alignment: .top) {
          Text(item.args).font(.system(size: 11, design: .monospaced)).textSelection(.enabled)
            .frame(maxWidth: .infinity, alignment: .leading).fixedSize(
              horizontal: false, vertical: true)
          Button {
            NSPasteboard.general.clearContents()
            NSPasteboard.general.setString(item.args, forType: .string)
            copied = true
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { copied = false }
          } label: {
            HStack(spacing: 3) {
              Glyph(name: "Copy", size: 11)
              Text(copied ? vm.language.text("已复制") : vm.language.text("复制命令"))
            }.foregroundColor(copied ? Palette.green : Palette.blue)
          }
        }.padding(8).background(Palette.subtle, in: RoundedRectangle(cornerRadius: 8))
      }
      HStack {
        Text(vm.language.text("点击行首或按 空格 收起详情")).font(.caption).foregroundColor(.secondary)
        Spacer()
        let exists = item.executablePath.map { FileManager.default.fileExists(atPath: $0) } ?? false
        Button {
          if let path = item.executablePath, FileManager.default.fileExists(atPath: path) {
            NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: path)])
          } else {
            vm.status = { $0.text("文件路径已不存在") }
          }
        } label: {
          HStack {
            Glyph(name: "Folder")
            Text(vm.language.text("在 Finder 中显示"))
          }
        }.disabled(!exists)
        Button(vm.language.text("结束此进程")) { vm.clean([item]) }.foregroundColor(.red).disabled(
          vm.busy)
      }
    }.controlSize(.small).font(.system(size: 11)).padding(.leading, 40).padding(.trailing, 16)
      .padding(.vertical, 12).background(Palette.inspector)
  }
}
