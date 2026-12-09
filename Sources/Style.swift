import AppKit
import SwiftUI

func tone(_ light: Int, _ dark: Int) -> Color {
  Color(
    nsColor: NSColor(name: nil) { appearance in
      let hex = appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua ? dark : light
      return NSColor(
        srgbRed: CGFloat(hex >> 16) / 255, green: CGFloat((hex >> 8) & 255) / 255,
        blue: CGFloat(hex & 255) / 255, alpha: 1)
    })
}
enum Palette {
  static let window = tone(0xffffff, 0x1c1c1e), sidebar = tone(0xf5f5f7, 0x232326)
  static let subtle = tone(0xf2f2f7, 0x2c2c2e), inspector = tone(0xfafafc, 0x242427)
  static let hover = tone(0xf5f5f7, 0x2a2a2d), selected = tone(0xeff6ff, 0x1a2b42)
  static let border = tone(0xe5e5ea, 0x38383a), muted = tone(0x6e6e73, 0x98989d)
  static let green = tone(0x1b8a3d, 0x30d158), blue = tone(0x007aff, 0x0a84ff)
  static let danger = tone(0xfff2f2, 0x331c1d)
}
func asset(_ name: String) -> NSImage {
  guard let url = Bundle.main.url(forResource: name, withExtension: "svg"),
    let img = NSImage(contentsOf: url)
  else { return NSImage(systemSymbolName: "hexagon", accessibilityDescription: nil)! }
  img.isTemplate = true
  return img
}
struct Glyph: View {
  let name: String
  var size: CGFloat = 14
  var body: some View {
    Image(nsImage: asset(name)).resizable().scaledToFit().frame(width: size, height: size)
  }
}
struct IconButton: View {
  let name: String, label: String
  var size: CGFloat = 26
  let action: () -> Void
  var body: some View {
    Button(action: action) {
      Glyph(name: name).frame(width: size, height: size).background(
        Palette.subtle, in: RoundedRectangle(cornerRadius: 6))
    }
    .buttonStyle(.plain).help(label).accessibilityLabel(label)
  }
}
struct HealthCard: View {
  let health: SystemHealth
  let language: AppLanguage
  var compact = false
  var ratio: Double { health.swapTotalMB > 0 ? min(1, health.swapUsedMB / health.swapTotalMB) : 0 }
  var pressure: some View {
    HStack(spacing: 4) {
      Circle().fill(health.pressureColor).frame(width: 6, height: 6)
      Text(language.text(health.pressureText)).foregroundColor(health.pressureColor)
    }
  }
  var body: some View {
    VStack(spacing: 7) {
      HStack {
        Text(compact ? "Swap" : language.text("Swap 已用")).foregroundColor(Palette.muted)
        if !compact { Spacer() }
        Text(String(format: "%.1f / %.1f GB", health.swapUsedMB / 1024, health.swapTotalMB / 1024))
          .font(.system(size: 11, weight: .semibold, design: .monospaced))
        if compact {
          Spacer()
          pressure
        }
      }
      GeometryReader { geo in
        Capsule().fill(Palette.subtle).overlay(alignment: .leading) {
          Capsule().fill(ratio > 0.85 ? Color.red : ratio >= 0.6 ? .orange : .blue).frame(
            width: geo.size.width * ratio)
        }
      }.frame(height: 5)
      if !compact {
        HStack {
          Text(language.text("内存压力")).foregroundColor(Palette.muted)
          Spacer()
          pressure
        }
      }
    }.font(.system(size: 11)).padding(12).background(
      compact ? Palette.hover : Palette.window, in: RoundedRectangle(cornerRadius: 10)
    )
    .overlay(RoundedRectangle(cornerRadius: 10).stroke(Palette.border, lineWidth: compact ? 0 : 1))
  }
}
