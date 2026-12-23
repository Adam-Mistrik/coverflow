import AppKit
import CoreGraphics
import Foundation

/// Extracts a 4-tone vibrant + deep palette directly from the album artwork's regions
/// so the full-screen ambient motion harmonizes authentically with the playing album cover.
public enum ArtworkColorExtractor {
    public static func extractPalette(from image: NSImage?) -> AmbientPalette {
        guard let image,
              let cgImage = image.cgImage(forProposedRect: nil, context: nil, hints: nil) else {
            return .classicDark
        }

        let sampleSize = 24
        var pixels = [UInt8](repeating: 0, count: sampleSize * sampleSize * 4)
        let colorSpace = CGColorSpaceCreateDeviceRGB()

        guard let ctx = CGContext(
            data: &pixels,
            width: sampleSize,
            height: sampleSize,
            bitsPerComponent: 8,
            bytesPerRow: sampleSize * 4,
            space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else {
            return .classicDark
        }

        ctx.interpolationQuality = .low
        ctx.draw(cgImage, in: CGRect(x: 0, y: 0, width: sampleSize, height: sampleSize))

        struct Bucket {
            var r: Double = 0
            var g: Double = 0
            var b: Double = 0
            var w: Double = 0
            func average(fallback: (Double, Double, Double)) -> (Double, Double, Double) {
                guard w > 0.001 else { return fallback }
                return (r / w, g / w, b / w)
            }
        }

        // 4 quadrant buckets + most vibrant pixel for authentic Apple Music accent color extraction
        var q = [Bucket(), Bucket(), Bucket(), Bucket()]
        var bestSatScore: Double = -1
        var bestRGB: (Double, Double, Double) = (0.20, 0.34, 0.58)

        for y in 0..<sampleSize {
            for x in 0..<sampleSize {
                let offset = (y * sampleSize + x) * 4
                let r = Double(pixels[offset]) / 255.0
                let g = Double(pixels[offset + 1]) / 255.0
                let b = Double(pixels[offset + 2]) / 255.0
                let a = Double(pixels[offset + 3]) / 255.0
                guard a > 0.5 else { continue }

                let maxC = max(r, g, b)
                let minC = min(r, g, b)
                let sat = maxC > 0.001 ? (maxC - minC) / maxC : 0
                let lum = 0.299 * r + 0.587 * g + 0.114 * b

                let weight = 0.25 + sat * 2.4 * (1.0 - abs(lum - 0.48))
                let qIndex = (y < sampleSize / 2 ? 0 : 2) + (x < sampleSize / 2 ? 0 : 1)
                q[qIndex].r += r * weight
                q[qIndex].g += g * weight
                q[qIndex].b += b * weight
                q[qIndex].w += weight

                let score = sat * (0.45 + 0.55 * (1.0 - abs(lum - 0.50)))
                if lum > 0.10 && lum < 0.90 && score > bestSatScore {
                    bestSatScore = score
                    bestRGB = (r, g, b)
                }
            }
        }

        let tl = q[0].average(fallback: bestRGB)
        let tr = q[1].average(fallback: bestRGB)
        let bl = q[2].average(fallback: bestRGB)
        let br = q[3].average(fallback: bestRGB)

        // Blend quadrant tones with the vibrant album accent so every region feels harmonious & rich
        let p = (
            clamp(bestRGB.0 * 0.55 + tl.0 * 0.45, 0.06, 0.80),
            clamp(bestRGB.1 * 0.55 + tl.1 * 0.45, 0.06, 0.80),
            clamp(bestRGB.2 * 0.55 + tl.2 * 0.45, 0.08, 0.86)
        )
        let s = (
            clamp(br.0 * 0.65 + bl.0 * 0.35, 0.04, 0.62),
            clamp(br.1 * 0.65 + bl.1 * 0.35, 0.04, 0.62),
            clamp(br.2 * 0.65 + bl.2 * 0.35, 0.05, 0.68)
        )
        let t = (
            clamp(tr.0 * 0.65 + bestRGB.0 * 0.35, 0.05, 0.72),
            clamp(tr.1 * 0.65 + bestRGB.1 * 0.35, 0.05, 0.72),
            clamp(tr.2 * 0.65 + bestRGB.2 * 0.35, 0.06, 0.78)
        )
        let acc = (
            clamp(bestRGB.0, 0.08, 0.88),
            clamp(bestRGB.1, 0.08, 0.88),
            clamp(bestRGB.2, 0.10, 0.92)
        )

        return AmbientPalette(
            primaryR: p.0, primaryG: p.1, primaryB: p.2,
            secondaryR: s.0, secondaryG: s.1, secondaryB: s.2,
            tertiaryR: t.0, tertiaryG: t.1, tertiaryB: t.2,
            accentR: acc.0, accentG: acc.1, accentB: acc.2
        )
    }

    private static func clamp(_ value: Double, _ lo: Double, _ hi: Double) -> Double {
        Swift.max(lo, Swift.min(hi, value))
    }

    /// Creates a tiny 32x32 downsampled texture of the album artwork for ultra-fast GPU ambient blur
    /// (280x cheaper than blurring a 600x600 Retina image at 115px radius every frame!).
    public static func makeAmbientThumbnail(from image: NSImage?) -> NSImage? {
        guard let image,
              let cgImage = image.cgImage(forProposedRect: nil, context: nil, hints: nil) else {
            return nil
        }
        let px = 32
        let colorSpace = CGColorSpaceCreateDeviceRGB()
        guard let ctx = CGContext(
            data: nil,
            width: px,
            height: px,
            bitsPerComponent: 8,
            bytesPerRow: px * 4,
            space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else {
            return nil
        }
        ctx.interpolationQuality = .medium
        ctx.draw(cgImage, in: CGRect(x: 0, y: 0, width: px, height: px))
        guard let smallCG = ctx.makeImage() else { return nil }
        return NSImage(cgImage: smallCG, size: NSSize(width: px, height: px))
    }
}
