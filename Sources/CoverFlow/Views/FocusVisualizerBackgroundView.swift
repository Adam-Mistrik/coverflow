import AppKit
import SwiftUI

/// Smooth continuous fluid phase & gentle breathing energy tracker.
/// Zero jump on pause — motion gently glides into a serene slow breath and resumes seamlessly on Play.
final class FluidAmbientMotionState {
    var phase: Double = 0
    var activity: Double = 0.25
    var lastDate: Date?

    func step(now: Date, isPlaying: Bool) -> (phase: Double, activity: Double) {
        let dt: Double
        if let last = lastDate {
            dt = max(0, min(0.05, now.timeIntervalSince(last)))
        } else {
            dt = 0.016
        }
        lastDate = now

        let target = isPlaying ? 1.0 : 0.18
        activity += (target - activity) * min(1.0, dt * (isPlaying ? 2.4 : 1.6))

        // Slow, hypnotic Apple Music fluid drift speed
        let speed = 0.12 + activity * 0.36
        phase += dt * speed
        return (phase, activity)
    }
}

/// Subtle, full-screen Apple Music-style fluid color atmosphere:
/// No harsh lines or bar charts — just silky, slowly drifting full-screen color washes sampled
/// directly from the currently playing album artwork, layered over deep pure black so white lyrics
/// and the hero artwork look effortlessly cinematic.
struct FocusVisualizerBackgroundView: View {
    let artworkImage: NSImage?
    let palette: AmbientPalette
    let isPlaying: Bool
    let isAmbientEnabled: Bool

    @ViewState private var motion = FluidAmbientMotionState()

    var body: some View {
        GeometryReader { geo in
            ZStack {
                Color.black

                if isAmbientEnabled {
                    // Soft full-bleed ultra-blurred artwork base strictly constrained to window bounds
                    if let artworkImage {
                        Image(nsImage: artworkImage)
                            .resizable()
                            .aspectRatio(contentMode: .fill)
                            .frame(width: geo.size.width, height: geo.size.height)
                            .scaleEffect(1.35)
                            .blur(radius: 120)
                            .saturation(1.35)
                            .opacity(isPlaying ? 0.34 : 0.22)
                            .animation(.easeInOut(duration: 0.8), value: isPlaying)
                            .clipped()
                    }

                    // Slowly drifting full-screen liquid color clouds in the exact accent palette of the playing album
                    TimelineView(.animation(minimumInterval: 1.0 / 60.0)) { timeline in
                        let state = motion.step(now: timeline.date, isPlaying: isPlaying)
                        Canvas { ctx, size in
                            drawFluidClouds(ctx: &ctx, size: size, phase: state.phase, activity: state.activity)
                        }
                    }
                    .frame(width: geo.size.width, height: geo.size.height)
                    .blendMode(.screen)

                    // Deep refined obsidian veil keeping the overall atmosphere rich, moody, and super legible
                    LinearGradient(
                        stops: [
                            .init(color: Color.black.opacity(0.62), location: 0.0),
                            .init(color: Color.black.opacity(0.36), location: 0.45),
                            .init(color: Color.black.opacity(0.68), location: 1.0)
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                }
            }
            .frame(width: geo.size.width, height: geo.size.height)
            .clipped()
        }
        .animation(.easeInOut(duration: 0.85), value: palette)
        .ignoresSafeArea()
        .allowsHitTesting(false)
    }

    private func drawFluidClouds(ctx: inout GraphicsContext, size: CGSize, phase: Double, activity: Double) {
        let w = size.width
        let h = size.height
        let maxDim = max(w, h)
        let breath = 0.88 + 0.12 * sin(phase * 1.4) * activity
        let intensity = (0.20 + 0.16 * activity) * breath

        let clouds: [(cx: Double, cy: Double, radiusFactor: Double, color: Color, alpha: Double)] = [
            (
                cx: 0.24 + cos(phase * 0.65) * 0.14,
                cy: 0.38 + sin(phase * 0.52) * 0.16,
                radiusFactor: 0.62,
                color: palette.accentColor,
                alpha: intensity * 1.05
            ),
            (
                cx: 0.78 + sin(phase * 0.58 + 1.1) * 0.16,
                cy: 0.34 + cos(phase * 0.49 + 0.7) * 0.16,
                radiusFactor: 0.60,
                color: palette.tertiaryColor,
                alpha: intensity * 0.92
            ),
            (
                cx: 0.66 + cos(phase * 0.46 + 2.4) * 0.18,
                cy: 0.76 + sin(phase * 0.61 + 1.9) * 0.14,
                radiusFactor: 0.64,
                color: palette.primaryColor,
                alpha: intensity * 0.95
            ),
            (
                cx: 0.22 + sin(phase * 0.42 + 3.2) * 0.15,
                cy: 0.80 + cos(phase * 0.55 + 2.6) * 0.14,
                radiusFactor: 0.56,
                color: palette.secondaryColor,
                alpha: intensity * 0.85
            )
        ]

        for cloud in clouds {
            let center = CGPoint(x: w * cloud.cx, y: h * cloud.cy)
            let radius = maxDim * cloud.radiusFactor
            let grad = Gradient(stops: [
                .init(color: cloud.color.opacity(cloud.alpha), location: 0.0),
                .init(color: cloud.color.opacity(cloud.alpha * 0.42), location: 0.45),
                .init(color: Color.clear, location: 1.0)
            ])
            ctx.fill(
                Path(ellipseIn: CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2)),
                with: .radialGradient(grad, center: center, startRadius: 0, endRadius: radius)
            )
        }
    }
}
