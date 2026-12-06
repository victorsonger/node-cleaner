import AppKit
import CoreGraphics
import Foundation

guard CommandLine.arguments.count >= 3 else {
    fputs("Usage: make_icon.swift <input_image> <output_png>\n", stderr)
    exit(1)
}

let inputPath = CommandLine.arguments[1]
let outputPath = CommandLine.arguments[2]

guard let nsImage = NSImage(contentsOfFile: inputPath),
      let cgSource = nsImage.cgImage(forProposedRect: nil, context: nil, hints: nil),
      let tiff = nsImage.tiffRepresentation,
      let rep = NSBitmapImageRep(data: tiff) else {
    fputs("Failed to load input image: \(inputPath)\n", stderr)
    exit(1)
}

// Auto-detect squircle bounding box by comparing against corner background color
let w = rep.pixelsWide
let h = rep.pixelsHigh
let bg = rep.colorAt(x: 4, y: 4) ?? NSColor.white

func colorDiff(_ x: Int, _ y: Int) -> CGFloat {
    guard let c = rep.colorAt(x: x, y: y) else { return 0 }
    return abs(c.redComponent - bg.redComponent)
        + abs(c.greenComponent - bg.greenComponent)
        + abs(c.blueComponent - bg.blueComponent)
}

var left = 0, right = w - 1, top = 0, bottom = h - 1
let thresh: CGFloat = 0.08
for x in 0..<(w / 3) { if colorDiff(x, h / 2) > thresh { left = x; break } }
for x in stride(from: w - 1, through: (w * 2) / 3, by: -1) { if colorDiff(x, h / 2) > thresh { right = x; break } }
for y in 0..<(h / 3) { if colorDiff(w / 2, y) > thresh { top = y; break } }
for y in stride(from: h - 1, through: (h * 2) / 3, by: -1) { if colorDiff(w / 2, y) > thresh { bottom = y; break } }

// Inset slightly (3px) to avoid any anti-aliased fringe from the JPG background
let inset = 3
let cropX = min(max(0, left + inset), w - 10)
let cropY = min(max(0, top + inset), h - 10)
let cropW = max(10, (right - inset) - cropX)
let cropH = max(10, (bottom - inset) - cropY)
// Make square crop centered on detected box
let side = min(cropW, cropH)
let sqX = cropX + (cropW - side) / 2
let sqY = cropY + (cropH - side) / 2

let canvasSize = 1024
let colorSpace = CGColorSpaceCreateDeviceRGB()
guard let ctx = CGContext(
    data: nil,
    width: canvasSize,
    height: canvasSize,
    bitsPerComponent: 8,
    bytesPerRow: 0,
    space: colorSpace,
    bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
) else {
    fputs("Failed to create CGContext\n", stderr)
    exit(1)
}

ctx.clear(CGRect(x: 0, y: 0, width: canvasSize, height: canvasSize))
ctx.interpolationQuality = .high

// macOS HIG standard icon safe area: 824x824 centered inside 1024x1024
let iconRect = CGRect(x: 100, y: 100, width: 824, height: 824)
let cornerRadius: CGFloat = 185.0
let clipPath = CGPath(roundedRect: iconRect, cornerWidth: cornerRadius, cornerHeight: cornerRadius, transform: nil)

// Subtle macOS drop shadow
ctx.saveGState()
ctx.setShadow(offset: CGSize(width: 0, height: -10), blur: 20, color: CGColor(red: 0, green: 0, blue: 0, alpha: 0.22))
ctx.addPath(clipPath)
ctx.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 1))
ctx.fillPath()
ctx.restoreGState()

let cropRect = CGRect(x: sqX, y: sqY, width: side, height: side)
let cropped = cgSource.cropping(to: cropRect) ?? cgSource

ctx.saveGState()
ctx.addPath(clipPath)
ctx.clip()
ctx.draw(cropped, in: iconRect)
ctx.restoreGState()

guard let outCG = ctx.makeImage() else {
    fputs("Failed to create output CGImage\n", stderr)
    exit(1)
}

let outRep = NSBitmapImageRep(cgImage: outCG)
guard let pngData = outRep.representation(using: .png, properties: [:]) else {
    fputs("Failed to encode PNG\n", stderr)
    exit(1)
}

try pngData.write(to: URL(fileURLWithPath: outputPath))
print("Detected box: (\(sqX), \(sqY), \(side)x\(side)) -> \(outputPath)")
