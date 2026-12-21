import AppKit
import CoreGraphics
import Foundation

/// Extracts a vibrant + deep ambient color palette from album artwork
/// for the dynamic blurred Apple Music-style stage glow.
public enum ArtworkColorExtractor {
    public static func extractPalette(from image: NSImage?) -> AmbientPalette {
        guard let image,
              let cgImage = image.cgImage(forProposedRect: nil, context: nil, hints: nil) else {
            return .classicDark
        }

        let sampleSize = 20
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

        var weightedR: Double = 0
        var weightedG: Double = 0
        var weightedB: Double = 0
        var totalWeight: Double = 0

        var bestSatScore: Double = -1
        var bestR: Double = 0.22
        var bestG: Double = 0.36
        var bestB: Double = 0.62

        for i in stride(from: 0, to: pixels.count, by: 4) {
            let r = Double(pixels[i]) / 255.0
            let g = Double(pixels[i + 1]) / 255.0
            let b = Double(pixels[i + 2]) / 255.0
            let a = Double(pixels[i + 3]) / 255.0
            guard a > 0.5 else { continue }

            let maxC = max(r, g, b)
            let minC = min(r, g, b)
            let sat = maxC > 0.001 ? (maxC - minC) / maxC : 0
            let lum = 0.299 * r + 0.587 * g + 0.114 * b

            // Prefer colorful mid-bright pixels over pure black/white
            let weight = 0.2 + sat * 2.2 * (1.0 - abs(lum - 0.5))
            weightedR += r * weight
            weightedG += g * weight
            weightedB += b * weight
            totalWeight += weight

            let score = sat * (0.45 + 0.55 * (1.0 - abs(lum - 0.52)))
            if lum > 0.12 && lum < 0.90 && score > bestSatScore {
                bestSatScore = score
                bestR = r
                bestG = g
                bestB = b
            }
        }

        guard totalWeight > 0 else { return .classicDark }

        let avgR = weightedR / totalWeight
        let avgG = weightedG / totalWeight
        let avgB = weightedB / totalWeight

        // Blend average and most vibrant color for a lush, cinematic glow that never washes out text
        let pR = clampChannel(bestR * 0.58 + avgR * 0.42, min: 0.08, max: 0.78)
        let pG = clampChannel(bestG * 0.58 + avgG * 0.42, min: 0.08, max: 0.78)
        let pB = clampChannel(bestB * 0.58 + avgB * 0.42, min: 0.10, max: 0.86)

        let sR = clampChannel(avgR * 0.52, min: 0.03, max: 0.42)
        let sG = clampChannel(avgG * 0.52, min: 0.03, max: 0.42)
        let sB = clampChannel(avgB * 0.58, min: 0.05, max: 0.48)

        return AmbientPalette(
            primaryR: pR, primaryG: pG, primaryB: pB,
            secondaryR: sR, secondaryG: sG, secondaryB: sB
        )
    }

    private static func clampChannel(_ value: Double, min lo: Double, max hi: Double) -> Double {
        Swift.max(lo, Swift.min(hi, value))
    }
}
