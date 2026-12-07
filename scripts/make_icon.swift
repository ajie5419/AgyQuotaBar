import AppKit
import Foundation

let args = CommandLine.arguments
guard args.count >= 2 else {
    fputs("Usage: make_icon.swift <output_iconset_dir>\n", stderr)
    exit(1)
}
let outDir = URL(fileURLWithPath: args[1], isDirectory: true)
try FileManager.default.createDirectory(at: outDir, withIntermediateDirectories: true)

let specs: [(String, Int)] = [
    ("icon_16x16.png", 16),
    ("icon_16x16@2x.png", 32),
    ("icon_32x32.png", 32),
    ("icon_32x32@2x.png", 64),
    ("icon_128x128.png", 128),
    ("icon_128x128@2x.png", 256),
    ("icon_256x256.png", 256),
    ("icon_256x256@2x.png", 512),
    ("icon_512x512.png", 512),
    ("icon_512x512@2x.png", 1024),
]

func renderIcon(pixels: Int) -> Data? {
    let size = CGFloat(pixels)
    guard let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil,
        pixelsWide: pixels,
        pixelsHigh: pixels,
        bitsPerSample: 8,
        samplesPerPixel: 4,
        hasAlpha: true,
        isPlanar: false,
        colorSpaceName: .deviceRGB,
        bytesPerRow: 0,
        bitsPerPixel: 0
    ) else { return nil }

    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)

    // macOS icon safe inset (~10% padding)
    let inset = size * 0.08
    let rect = NSRect(x: inset, y: inset, width: size - inset * 2, height: size - inset * 2)
    let radius = rect.width * 0.225

    // Soft drop shadow
    let shadow = NSShadow()
    shadow.shadowOffset = NSSize(width: 0, height: -size * 0.015)
    shadow.shadowBlurRadius = size * 0.03
    shadow.shadowColor = NSColor(calibratedWhite: 0, alpha: 0.22)

    let bgPath = NSBezierPath(roundedRect: rect, xRadius: radius, yRadius: radius)
    NSGraphicsContext.saveGraphicsState()
    shadow.set()
    NSColor.white.setFill()
    bgPath.fill()
    NSGraphicsContext.restoreGraphicsState()

    // Gradient fill inside squircle
    NSGraphicsContext.saveGraphicsState()
    bgPath.addClip()
    let gradient = NSGradient(colors: [
        NSColor(calibratedRed: 0.30, green: 0.56, blue: 0.99, alpha: 1.0),
        NSColor(calibratedRed: 0.22, green: 0.40, blue: 0.95, alpha: 1.0),
        NSColor(calibratedRed: 0.35, green: 0.33, blue: 0.91, alpha: 1.0)
    ])!
    gradient.draw(in: rect, angle: -60)

    // Subtle top highlight sheen
    let sheen = NSGradient(colors: [
        NSColor(calibratedWhite: 1.0, alpha: 0.22),
        NSColor(calibratedWhite: 1.0, alpha: 0.0)
    ])!
    sheen.draw(in: NSRect(x: rect.minX, y: rect.midY, width: rect.width, height: rect.height * 0.5), angle: -90)
    NSGraphicsContext.restoreGraphicsState()

    // White Antigravity arch mark centered
    let markW = rect.width * 0.54
    let markH = rect.height * 0.54
    let mx = rect.midX - markW / 2
    let my = rect.midY - markH / 2 + rect.height * 0.01

    let mark = NSBezierPath()
    mark.move(to: NSPoint(x: mx + markW * 0.10, y: my + markH * 0.08))
    mark.curve(
        to: NSPoint(x: mx + markW * 0.50, y: my + markH * 0.94),
        controlPoint1: NSPoint(x: mx + markW * 0.24, y: my + markH * 0.45),
        controlPoint2: NSPoint(x: mx + markW * 0.37, y: my + markH * 0.94)
    )
    mark.curve(
        to: NSPoint(x: mx + markW * 0.90, y: my + markH * 0.08),
        controlPoint1: NSPoint(x: mx + markW * 0.63, y: my + markH * 0.94),
        controlPoint2: NSPoint(x: mx + markW * 0.76, y: my + markH * 0.45)
    )
    mark.curve(
        to: NSPoint(x: mx + markW * 0.50, y: my + markH * 0.39),
        controlPoint1: NSPoint(x: mx + markW * 0.77, y: my + markH * 0.22),
        controlPoint2: NSPoint(x: mx + markW * 0.64, y: my + markH * 0.39)
    )
    mark.curve(
        to: NSPoint(x: mx + markW * 0.10, y: my + markH * 0.08),
        controlPoint1: NSPoint(x: mx + markW * 0.36, y: my + markH * 0.39),
        controlPoint2: NSPoint(x: mx + markW * 0.23, y: my + markH * 0.22)
    )
    mark.close()
    NSColor.white.setFill()
    mark.fill()

    NSGraphicsContext.restoreGraphicsState()
    return rep.representation(using: .png, properties: [:])
}

for (name, px) in specs {
    if let data = renderIcon(pixels: px) {
        try data.write(to: outDir.appendingPathComponent(name))
    }
}
