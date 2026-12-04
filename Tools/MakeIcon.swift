// Renders Resources/AppIcon.icns and docs/icon.png. Run from the project root: swift Tools/MakeIcon.swift
import AppKit

let iconset = URL(fileURLWithPath: "Resources/AppIcon.iconset")
try? FileManager.default.removeItem(at: iconset)
try! FileManager.default.createDirectory(at: iconset, withIntermediateDirectories: true)

func render(_ px: Int) -> Data {
    let s = CGFloat(px)
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: px, pixelsHigh: px, bitsPerSample: 8,
                               samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
                               bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)

    // macOS icon grid: 824pt body on a 1024 canvas.
    let inset = s * 100 / 1024
    let side = s - inset * 2
    let rect = NSRect(x: inset, y: inset, width: side, height: side)
    let body = NSBezierPath(roundedRect: rect, xRadius: side * 0.225, yRadius: side * 0.225)

    NSGraphicsContext.saveGraphicsState()
    let shadow = NSShadow()
    shadow.shadowBlurRadius = s * 0.025
    shadow.shadowOffset = NSSize(width: 0, height: -s * 0.01)
    shadow.shadowColor = NSColor.black.withAlphaComponent(0.28)
    shadow.set()
    NSColor.black.setFill()
    body.fill()
    NSGraphicsContext.restoreGraphicsState()

    // Sunset gradient: warm sibling of TranslateBar's blue.
    NSGradient(colors: [NSColor(srgbRed: 1.00, green: 0.72, blue: 0.30, alpha: 1),
                        NSColor(srgbRed: 1.00, green: 0.42, blue: 0.40, alpha: 1),
                        NSColor(srgbRed: 0.85, green: 0.25, blue: 0.62, alpha: 1)])!
        .draw(in: body, angle: -65)

    // Glassy sheen on the upper half.
    NSGraphicsContext.saveGraphicsState()
    body.addClip()
    NSGradient(colors: [NSColor.white.withAlphaComponent(0.34), NSColor.white.withAlphaComponent(0)])!
        .draw(in: NSRect(x: inset, y: inset + side * 0.42, width: side, height: side * 0.58), angle: -90)
    NSGraphicsContext.restoreGraphicsState()

    // Glass dial: a frosted disc, a faint track and a bright arc that is running out.
    let center = NSPoint(x: rect.midX, y: rect.midY)
    let radius = side * 0.30
    let ringWidth = side * 0.075

    let disc = NSBezierPath(ovalIn: NSRect(x: center.x - radius - ringWidth, y: center.y - radius - ringWidth,
                                           width: (radius + ringWidth) * 2, height: (radius + ringWidth) * 2))
    NSColor.white.withAlphaComponent(0.16).setFill()
    disc.fill()
    NSColor.white.withAlphaComponent(0.45).setStroke()
    disc.lineWidth = max(1, s * 0.005)
    disc.stroke()

    let track = NSBezierPath()
    track.appendArc(withCenter: center, radius: radius, startAngle: 0, endAngle: 360)
    track.lineWidth = ringWidth
    NSColor.white.withAlphaComponent(0.25).setStroke()
    track.stroke()

    // Arc from 12 o'clock, clockwise, about 70% of the way round.
    let start: CGFloat = 90, end: CGFloat = 90 - 360 * 0.70
    let arc = NSBezierPath()
    arc.appendArc(withCenter: center, radius: radius, startAngle: start, endAngle: end, clockwise: true)
    arc.lineWidth = ringWidth
    arc.lineCapStyle = .round
    NSGraphicsContext.saveGraphicsState()
    let glow = NSShadow()
    glow.shadowBlurRadius = s * 0.02
    glow.shadowColor = NSColor.white.withAlphaComponent(0.6)
    glow.set()
    NSColor.white.setStroke()
    arc.stroke()
    NSGraphicsContext.restoreGraphicsState()

    // Knob at the end of the arc.
    let rad = end * .pi / 180
    let knob = NSPoint(x: center.x + cos(rad) * radius, y: center.y + sin(rad) * radius)
    let k = ringWidth * 0.95
    NSColor.white.setFill()
    NSBezierPath(ovalIn: NSRect(x: knob.x - k, y: knob.y - k, width: k * 2, height: k * 2)).fill()
    NSColor(srgbRed: 1.00, green: 0.42, blue: 0.40, alpha: 1).setFill()
    let dot = k * 0.45
    NSBezierPath(ovalIn: NSRect(x: knob.x - dot, y: knob.y - dot, width: dot * 2, height: dot * 2)).fill()

    // Hourglass in the middle.
    let config = NSImage.SymbolConfiguration(pointSize: side * 0.24, weight: .bold)
        .applying(.init(paletteColors: [.white]))
    if let glass = NSImage(systemSymbolName: "hourglass", accessibilityDescription: nil)?.withSymbolConfiguration(config) {
        let g = glass.size
        glass.draw(in: NSRect(x: center.x - g.width / 2, y: center.y - g.height / 2, width: g.width, height: g.height))
    }

    // Fine rim light.
    NSColor.white.withAlphaComponent(0.3).setStroke()
    body.lineWidth = max(1, s * 0.004)
    body.stroke()

    NSGraphicsContext.restoreGraphicsState()
    return rep.representation(using: .png, properties: [:])!
}

let sizes: [(Int, String)] = [(16, "16x16"), (32, "16x16@2x"), (32, "32x32"), (64, "32x32@2x"),
                              (128, "128x128"), (256, "128x128@2x"), (256, "256x256"), (512, "256x256@2x"),
                              (512, "512x512"), (1024, "512x512@2x")]
for (px, name) in sizes {
    try! render(px).write(to: iconset.appendingPathComponent("icon_\(name).png"))
}
try? FileManager.default.createDirectory(at: URL(fileURLWithPath: "docs"), withIntermediateDirectories: true)
try! render(1024).write(to: URL(fileURLWithPath: "docs/icon.png"))
print("wrote \(iconset.path) and docs/icon.png")
