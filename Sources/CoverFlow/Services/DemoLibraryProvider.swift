import AppKit
import CoreGraphics
import Foundation

/// Generates curated showcase albums with bespoke retro high-resolution artwork
/// so Cover Flow looks rich and authentic immediately on launch.
public enum DemoLibraryProvider {
    private struct AlbumSpec {
        let id: String
        let title: String
        let artist: String
        let year: String
        let genre: String
        let style: ArtworkStyle
        let tracks: [(String, TimeInterval)]
    }

    private enum ArtworkStyle {
        case prismDark
        case midnightSynth
        case blueNoteJazz
        case goldenVinyl
        case crimsonPulse
        case nordicFrost
        case bauhausGrid
        case emeraldTape
        case velvetMoon
        case amberHorizon
    }

    public static func makeDemoAlbums() -> [Album] {
        let specs: [AlbumSpec] = [
            AlbumSpec(
                id: "demo-midnight-horizon",
                title: "Midnight Horizon",
                artist: "Analog Echoes",
                year: "1984",
                genre: "Synthwave",
                style: .midnightSynth,
                tracks: [
                    ("Neon Boulevard", 234),
                    ("Chrome Reflection", 268),
                    ("Pacific Coast 1984", 215),
                    ("Cassette Memories", 242),
                    ("Starlight Overdrive", 295),
                    ("Afterglow", 198)
                ]
            ),
            AlbumSpec(
                id: "demo-velvet-sessions",
                title: "Blue Room Sessions",
                artist: "Miles & The Quartet",
                year: "1967",
                genre: "Jazz",
                style: .blueNoteJazz,
                tracks: [
                    ("Velvet Smoke", 342),
                    ("Rain on Fifth Avenue", 289),
                    ("Upright Soliloquy", 315),
                    ("Midnight Espresso", 264),
                    ("Autumn in Bratislava", 378)
                ]
            ),
            AlbumSpec(
                id: "demo-spectrum-optics",
                title: "Spectrum of Silence",
                artist: "Glass Meridian",
                year: "1973",
                genre: "Progressive Rock",
                style: .prismDark,
                tracks: [
                    ("First Light", 192),
                    ("Refraction", 318),
                    ("Orbiting Stillness", 276),
                    ("Chromatic Drift", 354),
                    ("Eclipse Finale", 290)
                ]
            ),
            AlbumSpec(
                id: "demo-golden-grooves",
                title: "Golden Grooves",
                artist: "The Sunday Collective",
                year: "1978",
                genre: "Soul / Funk",
                style: .goldenVinyl,
                tracks: [
                    ("Warm Needle", 224),
                    ("Brass & Honey", 251),
                    ("Sunset Roller", 239),
                    ("Velvet Groove", 283),
                    ("Last Dance on Vinyl", 266)
                ]
            ),
            AlbumSpec(
                id: "demo-crimson-telemetry",
                title: "Crimson Telemetry",
                artist: "Vektor Nine",
                year: "2008",
                genre: "Electronic",
                style: .crimsonPulse,
                tracks: [
                    ("Signal Lock", 205),
                    ("Red Shift", 248),
                    ("Pulse Modulation", 274),
                    ("Substation 04", 232),
                    ("Zero Kelvin", 301)
                ]
            ),
            AlbumSpec(
                id: "demo-nordic-air",
                title: "Nordic Air",
                artist: "Soren Lindqvist",
                year: "2014",
                genre: "Ambient Piano",
                style: .nordicFrost,
                tracks: [
                    ("Morning Fjord", 212),
                    ("Glass Snow", 245),
                    ("Paper Lanterns", 198),
                    ("Distant Pine", 267),
                    ("Winter Thaw", 229)
                ]
            ),
            AlbumSpec(
                id: "demo-geometric-pop",
                title: "Form & Rhythm",
                artist: "Kinetik Club",
                year: "2006",
                genre: "Indie Pop",
                style: .bauhausGrid,
                tracks: [
                    ("Primary Colors", 188),
                    ("Square Wave Heart", 214),
                    ("Architectural Love", 236),
                    ("Modernist Walk", 202),
                    ("Symmetry", 249)
                ]
            ),
            AlbumSpec(
                id: "demo-emerald-reel",
                title: "Magnetic Tape No. 3",
                artist: "Studio Kosice",
                year: "1996",
                genre: "Downtempo",
                style: .emeraldTape,
                tracks: [
                    ("Reel Start", 175),
                    ("Emerald Static", 256),
                    ("Late Tram Home", 284),
                    ("Lo-Fi Rain", 231),
                    ("Fade to Tape", 219)
                ]
            ),
            AlbumSpec(
                id: "demo-lunar-tides",
                title: "Lunar Tides",
                artist: "Nocturne Ensemble",
                year: "2011",
                genre: "Orchestral",
                style: .velvetMoon,
                tracks: [
                    ("Silver Crater", 261),
                    ("Tidal Pull", 312),
                    ("Strings in Orbit", 278),
                    ("Mare Tranquillitatis", 344)
                ]
            ),
            AlbumSpec(
                id: "demo-amber-highway",
                title: "Amber Highway",
                artist: "Canyon Radio",
                year: "1975",
                genre: "Classic Rock",
                style: .amberHorizon,
                tracks: [
                    ("Desert Mile 42", 246),
                    ("Dust & Chrome", 228),
                    ("Golden Hour Drive", 295),
                    ("Motel Neon", 262),
                    ("Open Road", 318)
                ]
            )
        ]

        return specs.enumerated().map { albumIndex, spec in
            let tracks = spec.tracks.enumerated().map { trackIdx, item in
                Track(
                    id: "\(spec.id)-t\(trackIdx + 1)",
                    title: item.0,
                    artist: spec.artist,
                    albumTitle: spec.title,
                    trackNumber: trackIdx + 1,
                    duration: item.1,
                    isExplicit: (albumIndex == 0 || albumIndex == 4) && trackIdx == 0,
                    audioQuality: AudioQualityInfo(
                        tier: albumIndex.isMultiple(of: 2) ? .hiResLossless : .lossless,
                        codec: "ALAC",
                        sampleRateHz: albumIndex.isMultiple(of: 2) ? 96000 : 44100,
                        bitDepth: albumIndex.isMultiple(of: 2) ? 24 : 16,
                        bitrateKbps: albumIndex.isMultiple(of: 2) ? 2840 : 1411
                    ),
                    source: .demo(seed: albumIndex * 10 + trackIdx)
                )
            }
            let artData = renderArtworkPNG(title: spec.title, artist: spec.artist, style: spec.style)
            return Album(
                id: spec.id,
                title: spec.title,
                artist: spec.artist,
                year: spec.year,
                genre: spec.genre,
                tracks: tracks,
                source: .demo,
                artworkData: artData
            )
        }
    }

    private static func renderArtworkPNG(title: String, artist: String, style: ArtworkStyle) -> Data? {
        let px = 600
        let size = NSSize(width: px, height: px)
        guard let rep = NSBitmapImageRep(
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
        ) else {
            return nil
        }
        rep.size = size

        NSGraphicsContext.saveGraphicsState()
        guard let nsCtx = NSGraphicsContext(bitmapImageRep: rep) else {
            NSGraphicsContext.restoreGraphicsState()
            return nil
        }
        NSGraphicsContext.current = nsCtx
        defer { NSGraphicsContext.restoreGraphicsState() }

        let ctx = nsCtx.cgContext
        let rect = CGRect(origin: .zero, size: size)
        let colorSpace = CGColorSpaceCreateDeviceRGB()

        func drawLinearGradient(_ colors: [NSColor], start: CGPoint, end: CGPoint) {
            let cgColors = colors.map { $0.cgColor } as CFArray
            if let gradient = CGGradient(colorsSpace: colorSpace, colors: cgColors, locations: nil) {
                ctx.drawLinearGradient(gradient, start: start, end: end, options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
            }
        }

        switch style {
        case .prismDark:
            drawLinearGradient([
                NSColor(red: 0.04, green: 0.04, blue: 0.07, alpha: 1),
                NSColor(red: 0.10, green: 0.11, blue: 0.16, alpha: 1)
            ], start: CGPoint(x: 0, y: 600), end: CGPoint(x: 600, y: 0))

            // Incoming white light beam
            ctx.setStrokeColor(NSColor.white.withAlphaComponent(0.9).cgColor)
            ctx.setLineWidth(5)
            ctx.move(to: CGPoint(x: 0, y: 265))
            ctx.addLine(to: CGPoint(x: 255, y: 315))
            ctx.strokePath()

            // Rainbow spectrum fan out
            let spectrum: [NSColor] = [
                .systemRed, .systemOrange, .systemYellow, .systemGreen, .systemBlue, .systemPurple
            ]
            for (i, col) in spectrum.enumerated() {
                ctx.setFillColor(col.withAlphaComponent(0.88).cgColor)
                let path = CGMutablePath()
                let yTop = 328.0 - Double(i) * 14.0
                let yBot = yTop - 13.0
                path.move(to: CGPoint(x: 342, y: 315 - Double(i) * 2))
                path.addLine(to: CGPoint(x: 600, y: yTop + 20))
                path.addLine(to: CGPoint(x: 600, y: yBot + 20))
                path.closeSubpath()
                ctx.addPath(path)
                ctx.fillPath()
            }

            // Glass prism triangle
            let tri = CGMutablePath()
            tri.move(to: CGPoint(x: 300, y: 440))
            tri.addLine(to: CGPoint(x: 185, y: 215))
            tri.addLine(to: CGPoint(x: 415, y: 215))
            tri.closeSubpath()
            ctx.setFillColor(NSColor(white: 0.15, alpha: 0.72).cgColor)
            ctx.addPath(tri)
            ctx.fillPath()
            ctx.setStrokeColor(NSColor.white.withAlphaComponent(0.9).cgColor)
            ctx.setLineWidth(4)
            ctx.addPath(tri)
            ctx.strokePath()

        case .midnightSynth:
            drawLinearGradient([
                NSColor(red: 0.08, green: 0.03, blue: 0.22, alpha: 1),
                NSColor(red: 0.36, green: 0.07, blue: 0.36, alpha: 1),
                NSColor(red: 0.94, green: 0.28, blue: 0.38, alpha: 1)
            ], start: CGPoint(x: 300, y: 600), end: CGPoint(x: 300, y: 210))

            // Retro segmented sun
            ctx.saveGState()
            let sunRect = CGRect(x: 170, y: 245, width: 260, height: 260)
            ctx.addEllipse(in: sunRect)
            ctx.clip()
            drawLinearGradient([
                NSColor(red: 1.0, green: 0.92, blue: 0.36, alpha: 1),
                NSColor(red: 1.0, green: 0.35, blue: 0.25, alpha: 1),
                NSColor(red: 0.85, green: 0.10, blue: 0.45, alpha: 1)
            ], start: CGPoint(x: 300, y: 505), end: CGPoint(x: 300, y: 245))
            ctx.setFillColor(NSColor(red: 0.11, green: 0.03, blue: 0.20, alpha: 1).cgColor)
            for slice in 0..<5 {
                let y = 260.0 + Double(slice) * 28.0
                ctx.fill(CGRect(x: 150, y: y, width: 300, height: Double(12 - slice * 2)))
            }
            ctx.restoreGState()

            // Dark ground & perspective neon grid
            ctx.setFillColor(NSColor(red: 0.05, green: 0.02, blue: 0.12, alpha: 1).cgColor)
            ctx.fill(CGRect(x: 0, y: 0, width: 600, height: 250))
            ctx.setStrokeColor(NSColor(red: 0.15, green: 0.88, blue: 1.0, alpha: 0.72).cgColor)
            ctx.setLineWidth(2)
            for row in 0..<8 {
                let y = 250.0 - pow(Double(row) / 7.0, 1.8) * 245.0
                ctx.move(to: CGPoint(x: 0, y: y))
                ctx.addLine(to: CGPoint(x: 600, y: y))
            }
            for col in -6...6 {
                ctx.move(to: CGPoint(x: 300 + Double(col) * 28, y: 250))
                ctx.addLine(to: CGPoint(x: 300 + Double(col) * 145, y: 0))
            }
            ctx.strokePath()

        case .blueNoteJazz:
            drawLinearGradient([
                NSColor(red: 0.03, green: 0.12, blue: 0.28, alpha: 1),
                NSColor(red: 0.07, green: 0.28, blue: 0.56, alpha: 1)
            ], start: CGPoint(x: 0, y: 600), end: CGPoint(x: 600, y: 0))

            // Iconic mid-century geometric blocks
            ctx.setFillColor(NSColor(red: 0.02, green: 0.06, blue: 0.14, alpha: 0.78).cgColor)
            ctx.fill(CGRect(x: 42, y: 42, width: 330, height: 420))
            ctx.setFillColor(NSColor(red: 0.20, green: 0.65, blue: 0.95, alpha: 0.85).cgColor)
            ctx.fill(CGRect(x: 395, y: 150, width: 165, height: 390))
            ctx.setFillColor(NSColor(red: 0.96, green: 0.82, blue: 0.34, alpha: 0.92).cgColor)
            ctx.fillEllipse(in: CGRect(x: 120, y: 185, width: 220, height: 220))
            ctx.setFillColor(NSColor(red: 0.03, green: 0.10, blue: 0.22, alpha: 1).cgColor)
            ctx.fillEllipse(in: CGRect(x: 192, y: 257, width: 76, height: 76))

        case .goldenVinyl:
            drawLinearGradient([
                NSColor(red: 0.18, green: 0.10, blue: 0.04, alpha: 1),
                NSColor(red: 0.42, green: 0.24, blue: 0.07, alpha: 1),
                NSColor(red: 0.15, green: 0.08, blue: 0.03, alpha: 1)
            ], start: CGPoint(x: 0, y: 600), end: CGPoint(x: 600, y: 0))

            // Concentric vinyl grooves
            let center = CGPoint(x: 300, y: 310)
            ctx.setFillColor(NSColor(white: 0.06, alpha: 1).cgColor)
            ctx.fillEllipse(in: CGRect(x: 75, y: 85, width: 450, height: 450))
            for r in stride(from: 95.0, through: 215.0, by: 7.0) {
                ctx.setStrokeColor(NSColor(red: 0.95, green: 0.78, blue: 0.36, alpha: 0.18).cgColor)
                ctx.setLineWidth(1.5)
                ctx.strokeEllipse(in: CGRect(x: center.x - r, y: center.y - r, width: r * 2, height: r * 2))
            }
            ctx.setFillColor(NSColor(red: 0.90, green: 0.63, blue: 0.16, alpha: 1).cgColor)
            ctx.fillEllipse(in: CGRect(x: 220, y: 230, width: 160, height: 160))
            ctx.setFillColor(NSColor.black.cgColor)
            ctx.fillEllipse(in: CGRect(x: 288, y: 298, width: 24, height: 24))

        case .crimsonPulse:
            drawLinearGradient([
                NSColor(red: 0.07, green: 0.02, blue: 0.03, alpha: 1),
                NSColor(red: 0.25, green: 0.03, blue: 0.07, alpha: 1)
            ], start: CGPoint(x: 0, y: 600), end: CGPoint(x: 600, y: 0))

            for ring in 0..<7 {
                let inset = CGFloat(55 + ring * 34)
                ctx.setStrokeColor(NSColor(red: 1.0, green: 0.18, blue: 0.28, alpha: 0.95 - Double(ring) * 0.11).cgColor)
                ctx.setLineWidth(CGFloat(10 - ring))
                ctx.strokeEllipse(in: CGRect(x: inset, y: inset + 20, width: 600 - inset * 2, height: 600 - inset * 2))
            }

        case .nordicFrost:
            drawLinearGradient([
                NSColor(red: 0.78, green: 0.87, blue: 0.94, alpha: 1),
                NSColor(red: 0.45, green: 0.62, blue: 0.76, alpha: 1),
                NSColor(red: 0.14, green: 0.25, blue: 0.36, alpha: 1)
            ], start: CGPoint(x: 300, y: 600), end: CGPoint(x: 300, y: 0))

            // Minimal mountain silhouettes
            let m1 = CGMutablePath()
            m1.move(to: CGPoint(x: 0, y: 150))
            m1.addLine(to: CGPoint(x: 190, y: 365))
            m1.addLine(to: CGPoint(x: 380, y: 210))
            m1.addLine(to: CGPoint(x: 510, y: 340))
            m1.addLine(to: CGPoint(x: 600, y: 245))
            m1.addLine(to: CGPoint(x: 600, y: 0))
            m1.addLine(to: CGPoint(x: 0, y: 0))
            m1.closeSubpath()
            ctx.setFillColor(NSColor(red: 0.08, green: 0.15, blue: 0.24, alpha: 0.88).cgColor)
            ctx.addPath(m1)
            ctx.fillPath()

            ctx.setFillColor(NSColor.white.withAlphaComponent(0.92).cgColor)
            ctx.fillEllipse(in: CGRect(x: 410, y: 420, width: 92, height: 92))

        case .bauhausGrid:
            ctx.setFillColor(NSColor(red: 0.94, green: 0.92, blue: 0.86, alpha: 1).cgColor)
            ctx.fill(rect)
            ctx.setFillColor(NSColor(red: 0.86, green: 0.21, blue: 0.16, alpha: 1).cgColor)
            ctx.fill(CGRect(x: 50, y: 260, width: 240, height: 290))
            ctx.setFillColor(NSColor(red: 0.12, green: 0.34, blue: 0.74, alpha: 1).cgColor)
            ctx.fillEllipse(in: CGRect(x: 240, y: 170, width: 300, height: 300))
            ctx.setFillColor(NSColor(red: 0.95, green: 0.76, blue: 0.14, alpha: 1).cgColor)
            ctx.fill(CGRect(x: 50, y: 50, width: 500, height: 120))
            ctx.setFillColor(NSColor(white: 0.1, alpha: 1).cgColor)
            ctx.fill(CGRect(x: 288, y: 50, width: 22, height: 500))
            ctx.fill(CGRect(x: 50, y: 250, width: 500, height: 22))

        case .emeraldTape:
            drawLinearGradient([
                NSColor(red: 0.04, green: 0.16, blue: 0.13, alpha: 1),
                NSColor(red: 0.09, green: 0.38, blue: 0.28, alpha: 1),
                NSColor(red: 0.03, green: 0.11, blue: 0.10, alpha: 1)
            ], start: CGPoint(x: 0, y: 600), end: CGPoint(x: 600, y: 0))

            // Reel-to-reel circles
            ctx.setStrokeColor(NSColor(red: 0.45, green: 0.96, blue: 0.74, alpha: 0.85).cgColor)
            ctx.setLineWidth(14)
            ctx.strokeEllipse(in: CGRect(x: 90, y: 220, width: 180, height: 180))
            ctx.strokeEllipse(in: CGRect(x: 330, y: 220, width: 180, height: 180))
            ctx.setLineWidth(4)
            ctx.move(to: CGPoint(x: 180, y: 220))
            ctx.addLine(to: CGPoint(x: 420, y: 220))
            ctx.strokePath()

        case .velvetMoon:
            drawLinearGradient([
                NSColor(red: 0.05, green: 0.04, blue: 0.14, alpha: 1),
                NSColor(red: 0.16, green: 0.10, blue: 0.28, alpha: 1)
            ], start: CGPoint(x: 0, y: 600), end: CGPoint(x: 600, y: 0))

            // Crescent moon
            ctx.setFillColor(NSColor(red: 0.93, green: 0.91, blue: 0.84, alpha: 1).cgColor)
            ctx.fillEllipse(in: CGRect(x: 155, y: 180, width: 290, height: 290))
            ctx.setFillColor(NSColor(red: 0.09, green: 0.06, blue: 0.20, alpha: 1).cgColor)
            ctx.fillEllipse(in: CGRect(x: 220, y: 215, width: 250, height: 250))

            // Subtle stars
            ctx.setFillColor(NSColor.white.withAlphaComponent(0.75).cgColor)
            for (x, y, r) in [(90, 500, 3), (140, 440, 2), (480, 470, 3), (520, 360, 2), (460, 190, 3), (110, 210, 2)] {
                ctx.fillEllipse(in: CGRect(x: x, y: y, width: r * 2, height: r * 2))
            }

        case .amberHorizon:
            drawLinearGradient([
                NSColor(red: 0.95, green: 0.62, blue: 0.20, alpha: 1),
                NSColor(red: 0.80, green: 0.30, blue: 0.14, alpha: 1),
                NSColor(red: 0.22, green: 0.09, blue: 0.08, alpha: 1)
            ], start: CGPoint(x: 300, y: 600), end: CGPoint(x: 300, y: 0))

            // Bold retro horizontal stripes
            let stripeColors: [NSColor] = [
                NSColor(red: 0.99, green: 0.86, blue: 0.44, alpha: 0.92),
                NSColor(red: 0.96, green: 0.56, blue: 0.18, alpha: 0.92),
                NSColor(red: 0.78, green: 0.22, blue: 0.12, alpha: 0.92)
            ]
            for (idx, col) in stripeColors.enumerated() {
                ctx.setFillColor(col.cgColor)
                ctx.fill(CGRect(x: 0, y: 250 - CGFloat(idx * 42), width: 600, height: 32))
            }
        }

        // Subtle vintage vinyl sleeve lighting + typography strip
        let isLight = (style == .bauhausGrid)
        let textColor = isLight ? NSColor(white: 0.08, alpha: 0.95) : NSColor.white.withAlphaComponent(0.95)
        let subColor = isLight ? NSColor(white: 0.18, alpha: 0.85) : NSColor.white.withAlphaComponent(0.75)

        if !isLight {
            drawLinearGradient([
                NSColor.black.withAlphaComponent(0.0),
                NSColor.black.withAlphaComponent(0.68)
            ], start: CGPoint(x: 300, y: 190), end: CGPoint(x: 300, y: 0))
        }

        let titleAttrs: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: 36, weight: .bold),
            .foregroundColor: textColor
        ]
        let artistAttrs: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: 21, weight: .medium),
            .foregroundColor: subColor
        ]

        NSAttributedString(string: title.uppercased(), attributes: titleAttrs)
            .draw(at: CGPoint(x: 36, y: 66))
        NSAttributedString(string: artist, attributes: artistAttrs)
            .draw(at: CGPoint(x: 36, y: 34))

        return rep.representation(using: .png, properties: [:])
    }
}
