import AppKit
import SwiftUI

/// Stores continuous vinyl rotation phase without jumping or snapping back to 0° when playback pauses.
final class VinylRotationTracker {
    var accumulatedDegrees: Double = 0
    var lastTimestamp: Date?

    /// 33⅓ RPM = 200°/sec; gentle visual speed (~96°/sec) looks silky & authentic on screen.
    func angle(at now: Date, isSpinning: Bool) -> Double {
        if isSpinning {
            if let last = lastTimestamp {
                let dt = max(0, min(0.1, now.timeIntervalSince(last)))
                accumulatedDegrees = (accumulatedDegrees + dt * 96.0).truncatingRemainder(dividingBy: 360.0)
            }
            lastTimestamp = now
        } else {
            lastTimestamp = nil
        }
        return accumulatedDegrees
    }
}

/// Photorealistic 12-inch glossy black vinyl LP record that smoothly slides out of the top
/// of the album jacket, displays the album's own artwork on the center record label,
/// and rotates seamlessly without any stutter when paused or resumed.
struct VinylDiscView: View {
    let album: Album
    let artworkImage: NSImage?
    let diameter: CGFloat
    let isSpinning: Bool

    @ViewState private var tracker = VinylRotationTracker()

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 60.0, paused: !isSpinning)) { timeline in
            let degrees = tracker.angle(at: timeline.date, isSpinning: isSpinning)

            ZStack {
                // Deep black vinyl body
                Circle()
                    .fill(
                        RadialGradient(
                            colors: [
                                Color(red: 0.11, green: 0.11, blue: 0.13),
                                Color(red: 0.04, green: 0.04, blue: 0.05),
                                Color(red: 0.08, green: 0.08, blue: 0.10),
                                Color(red: 0.03, green: 0.03, blue: 0.04)
                            ],
                            center: .center,
                            startRadius: diameter * 0.16,
                            endRadius: diameter * 0.50
                        )
                    )

                // Concentric fine LP micro-grooves
                Canvas { context, size in
                    let center = CGPoint(x: size.width / 2, y: size.height / 2)
                    let minR = size.width * 0.21
                    let maxR = size.width * 0.48
                    var r = minR
                    var idx = 0
                    while r < maxR {
                        let rect = CGRect(x: center.x - r, y: center.y - r, width: r * 2, height: r * 2)
                        let alpha: Double = idx.isMultiple(of: 7) ? 0.13 : 0.055
                        context.stroke(
                            Path(ellipseIn: rect),
                            with: .color(.white.opacity(alpha)),
                            lineWidth: idx.isMultiple(of: 7) ? 0.9 : 0.55
                        )
                        r += 2.6
                        idx += 1
                    }
                }
                .clipShape(Circle())

                // Realistic dual anisotropic light reflection bands (static relative to stage lamp!)
                Circle()
                    .fill(
                        AngularGradient(
                            stops: [
                                .init(color: .clear, location: 0.00),
                                .init(color: .white.opacity(0.20), location: 0.11),
                                .init(color: .white.opacity(0.04), location: 0.19),
                                .init(color: .clear, location: 0.30),
                                .init(color: .clear, location: 0.50),
                                .init(color: .white.opacity(0.18), location: 0.61),
                                .init(color: .white.opacity(0.03), location: 0.69),
                                .init(color: .clear, location: 0.82),
                                .init(color: .clear, location: 1.00)
                            ],
                            center: .center
                        )
                    )
                    .blendMode(.screen)

                // Rotating center record label with album art + spindle hole
                ZStack {
                    // Outer label bevel ring
                    Circle()
                        .fill(Color(white: 0.12))
                        .frame(width: diameter * 0.36, height: diameter * 0.36)

                    if let artworkImage {
                        Image(nsImage: artworkImage)
                            .resizable()
                            .aspectRatio(contentMode: .fill)
                            .frame(width: diameter * 0.335, height: diameter * 0.335)
                            .clipShape(Circle())
                    } else {
                        Circle()
                            .fill(
                                LinearGradient(
                                    colors: [Color(red: 0.85, green: 0.28, blue: 0.22), Color(red: 0.45, green: 0.10, blue: 0.12)],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                            )
                            .frame(width: diameter * 0.335, height: diameter * 0.335)
                    }

                    // Label paper ring & subtle dark tint for vintage LP look
                    Circle()
                        .strokeBorder(Color.white.opacity(0.32), lineWidth: 1.2)
                        .frame(width: diameter * 0.335, height: diameter * 0.335)

                    // Inner stamped ring
                    Circle()
                        .strokeBorder(Color.black.opacity(0.42), lineWidth: 1.5)
                        .frame(width: diameter * 0.12, height: diameter * 0.12)

                    // Center spindle hole
                    Circle()
                        .fill(Color.black)
                        .overlay(Circle().strokeBorder(Color.white.opacity(0.35), lineWidth: 0.8))
                        .frame(width: diameter * 0.045, height: diameter * 0.045)
                }
                .rotationEffect(.degrees(degrees))

                // Subtle glossy rim bevel
                Circle()
                    .strokeBorder(
                        LinearGradient(
                            colors: [.white.opacity(0.34), .white.opacity(0.06), .white.opacity(0.20)],
                            startPoint: .top,
                            endPoint: .bottom
                        ),
                        lineWidth: 1.1
                    )
            }
            .frame(width: diameter, height: diameter)
            .shadow(color: .black.opacity(0.75), radius: 18, y: 6)
        }
    }
}
