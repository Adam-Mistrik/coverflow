import AppKit
import CoreGraphics
import Foundation

guard CommandLine.arguments.count > 1 else {
    fputs("Usage: make_icon.swift <output_icns_path>\n", stderr)
    exit(1)
}
let outPath = URL(fileURLWithPath: CommandLine.arguments[1])

func renderIcon(px: Int) -> Data? {
    let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil,
        pixelsWide: px,
        pixelsHigh: px,
        bitsPerSample: 8,
        samplesPerPixel: 4,
        hasAlpha: true,
        isPlanar: false,
        colorSpaceName: .deviceRGB,
        bytesPerRow: 0,
        bitsPerPixel: 0
    )!
    rep.size = NSSize(width: px, height: px)

    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    defer { NSGraphicsContext.restoreGraphicsState() }

    guard let ctx = NSGraphicsContext.current?.cgContext else { return nil }
    let s = CGFloat(px)
    let rect = CGRect(x: 0, y: 0, width: s, height: s)
    let cs = CGColorSpaceCreateDeviceRGB()

    // macOS rounded squircle background (pitch-black glossy)
    let inset = s * 0.08
    let cardRect = rect.insetBy(dx: inset, dy: inset)
    let cornerRadius = cardRect.width * 0.225
    let rounded = CGPath(roundedRect: cardRect, cornerWidth: cornerRadius, cornerHeight: cornerRadius, transform: nil)

    ctx.saveGState()
    ctx.addPath(rounded)
    ctx.clip()

    if let bgGrad = CGGradient(
        colorsSpace: cs,
        colors: [
            NSColor(red: 0.14, green: 0.15, blue: 0.20, alpha: 1).cgColor,
            NSColor(red: 0.03, green: 0.03, blue: 0.05, alpha: 1).cgColor
        ] as CFArray,
        locations: [0, 1]
    ) {
        ctx.drawLinearGradient(bgGrad, start: CGPoint(x: s * 0.5, y: s), end: CGPoint(x: s * 0.5, y: 0), options: [])
    }

    // Left angled album cover
    func drawTrapezoid(points: [CGPoint], colors: [NSColor]) {
        let path = CGMutablePath()
        path.move(to: points[0])
        for p in points.dropFirst() { path.addLine(to: p) }
        path.closeSubpath()
        ctx.saveGState()
        ctx.addPath(path)
        ctx.clip()
        if let g = CGGradient(colorsSpace: cs, colors: colors.map(\.cgColor) as CFArray, locations: nil) {
            ctx.drawLinearGradient(g, start: points[0], end: points[2], options: [])
        }
        ctx.restoreGState()
        ctx.setStrokeColor(NSColor.white.withAlphaComponent(0.30).cgColor)
        ctx.setLineWidth(max(1, s * 0.006))
        ctx.addPath(path)
        ctx.strokePath()
    }

    // Left angled wing
    drawTrapezoid(
        points: [
            CGPoint(x: s * 0.14, y: s * 0.72),
            CGPoint(x: s * 0.28, y: s * 0.65),
            CGPoint(x: s * 0.28, y: s * 0.36),
            CGPoint(x: s * 0.14, y: s * 0.29)
        ],
        colors: [NSColor(red: 0.95, green: 0.32, blue: 0.36, alpha: 1), NSColor(red: 0.42, green: 0.08, blue: 0.34, alpha: 1)]
    )

    // Right angled wing
    drawTrapezoid(
        points: [
            CGPoint(x: s * 0.72, y: s * 0.65),
            CGPoint(x: s * 0.86, y: s * 0.72),
            CGPoint(x: s * 0.86, y: s * 0.29),
            CGPoint(x: s * 0.72, y: s * 0.36)
        ],
        colors: [NSColor(red: 0.16, green: 0.76, blue: 0.62, alpha: 1), NSColor(red: 0.07, green: 0.26, blue: 0.48, alpha: 1)]
    )

    // Center hero album cover
    let centerRect = CGRect(x: s * 0.295, y: s * 0.34, width: s * 0.41, height: s * 0.41)
    ctx.saveGState()
    ctx.addRect(centerRect)
    ctx.clip()
    if let heroGrad = CGGradient(
        colorsSpace: cs,
        colors: [
            NSColor(red: 0.25, green: 0.62, blue: 1.0, alpha: 1).cgColor,
            NSColor(red: 0.14, green: 0.22, blue: 0.68, alpha: 1).cgColor,
            NSColor(red: 0.06, green: 0.08, blue: 0.22, alpha: 1).cgColor
        ] as CFArray,
        locations: [0, 0.55, 1]
    ) {
        ctx.drawLinearGradient(heroGrad, start: CGPoint(x: centerRect.minX, y: centerRect.maxY), end: CGPoint(x: centerRect.maxX, y: centerRect.minY), options: [])
    }

    // Minimal glossy music note inside center cover
    ctx.setFillColor(NSColor.white.withAlphaComponent(0.95).cgColor)
    let noteCX = centerRect.midX
    let noteCY = centerRect.midY
    let r = centerRect.width * 0.11
    ctx.fillEllipse(in: CGRect(x: noteCX - r * 1.9, y: noteCY - r * 1.6, width: r * 1.5, height: r * 1.15))
    ctx.fillEllipse(in: CGRect(x: noteCX + r * 0.6, y: noteCY - r * 1.2, width: r * 1.5, height: r * 1.15))
    ctx.fill(CGRect(x: noteCX - r * 0.65, y: noteCY - r * 1.0, width: r * 0.42, height: r * 2.55))
    ctx.fill(CGRect(x: noteCX + r * 1.85, y: noteCY - r * 0.6, width: r * 0.42, height: r * 2.55))
    let beam = CGMutablePath()
    beam.move(to: CGPoint(x: noteCX - r * 0.65, y: noteCY + r * 1.55))
    beam.addLine(to: CGPoint(x: noteCX + r * 2.27, y: noteCY + r * 1.95))
    beam.addLine(to: CGPoint(x: noteCX + r * 2.27, y: noteCY + r * 1.40))
    beam.addLine(to: CGPoint(x: noteCX - r * 0.65, y: noteCY + r * 1.00))
    beam.closeSubpath()
    ctx.addPath(beam)
    ctx.fillPath()
    ctx.restoreGState()

    ctx.setStrokeColor(NSColor.white.withAlphaComponent(0.55).cgColor)
    ctx.setLineWidth(max(1, s * 0.008))
    ctx.stroke(centerRect)

    // Subtle mirror reflection beneath center cover
    let reflRect = CGRect(x: s * 0.295, y: s * 0.16, width: s * 0.41, height: s * 0.16)
    if let reflGrad = CGGradient(
        colorsSpace: cs,
        colors: [
            NSColor(red: 0.25, green: 0.56, blue: 0.96, alpha: 0.34).cgColor,
            NSColor(red: 0.10, green: 0.20, blue: 0.50, alpha: 0.0).cgColor
        ] as CFArray,
        locations: [0, 1]
    ) {
        ctx.saveGState()
        ctx.addRect(reflRect)
        ctx.clip()
        ctx.drawLinearGradient(reflGrad, start: CGPoint(x: reflRect.midX, y: reflRect.maxY), end: CGPoint(x: reflRect.midX, y: reflRect.minY), options: [])
        ctx.restoreGState()
    }

    // Classic iOS glossy upper glass highlight
    if let glassGrad = CGGradient(
        colorsSpace: cs,
        colors: [
            NSColor.white.withAlphaComponent(0.20).cgColor,
            NSColor.white.withAlphaComponent(0.02).cgColor
        ] as CFArray,
        locations: [0, 1]
    ) {
        ctx.drawLinearGradient(glassGrad, start: CGPoint(x: s * 0.5, y: cardRect.maxY), end: CGPoint(x: s * 0.5, y: s * 0.52), options: [])
    }

    ctx.restoreGState()

    // Outer subtle rim border
    ctx.setStrokeColor(NSColor.white.withAlphaComponent(0.24).cgColor)
    ctx.setLineWidth(max(1, s * 0.009))
    ctx.addPath(rounded)
    ctx.strokePath()

    return rep.representation(using: .png, properties: [:])
}

// Write native Apple ICNS container with embedded PNG chunks
let icnsEntries: [(String, Int)] = [
    ("icp4", 16),   // 16x16
    ("icp5", 32),   // 32x32
    ("icp6", 64),   // 64x64
    ("ic07", 128),  // 128x128
    ("ic08", 256),  // 256x256
    ("ic09", 512),  // 512x512
    ("ic10", 1024), // 1024x1024 (512@2x)
    ("ic11", 32),   // 16@2x
    ("ic12", 64),   // 32@2x
    ("ic13", 256),  // 128@2x
    ("ic14", 512)   // 256@2x
]

func appendBigEndian(_ value: UInt32, to data: inout Data) {
    var be = value.bigEndian
    withUnsafeBytes(of: &be) { data.append(contentsOf: $0) }
}

var body = Data()
var renderedCache: [Int: Data] = [:]
for (ostype, px) in icnsEntries {
    let pngData: Data
    if let cached = renderedCache[px] {
        pngData = cached
    } else if let created = renderIcon(px: px) {
        renderedCache[px] = created
        pngData = created
    } else {
        continue
    }
    body.append(contentsOf: ostype.utf8)
    appendBigEndian(UInt32(8 + pngData.count), to: &body)
    body.append(pngData)
}

var icns = Data("icns".utf8)
appendBigEndian(UInt32(8 + body.count), to: &icns)
icns.append(body)
try icns.write(to: outPath)
