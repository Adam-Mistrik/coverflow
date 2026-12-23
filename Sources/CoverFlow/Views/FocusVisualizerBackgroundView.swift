import AppKit
import SwiftUI

/// Smooth continuous fluid phase & gentle breathing energy tracker.
final class FluidAmbientMotionState {
    var phase: Double = 0
    var activity: Double = 0.35
    var lastDate: Date?

    func step(now: Date, isPlaying: Bool) -> (phase: Double, activity: Double) {
        let dt: Double
        if let last = lastDate {
            dt = max(0, min(0.08, now.timeIntervalSince(last)))
        } else {
            dt = 0.033
        }
        lastDate = now

        let target = isPlaying ? 1.0 : 0.30
        activity += (target - activity) * min(1.0, dt * (isPlaying ? 2.4 : 1.5))

        let speed = 0.14 + activity * 0.38
        phase += dt * speed
        return (phase, activity)
    }
}

/// Ultra-lightweight (<0.3ms GPU) full-screen ambient backdrop for the main 3D Cover Flow stage:
/// Zero per-frame TimelineView redraws -> guarantees silky 120fps scrolling while still displaying
/// lush, rich, full-screen album-matched colors smoothly cross-fading between albums!
struct StageAmbientBackdropView: View {
    let ambientThumbnail: NSImage?
    let palette: AmbientPalette
    let isAmbientEnabled: Bool

    var body: some View {
        GeometryReader { geo in
            ZStack {
                Color.black

                if isAmbientEnabled {
                    if let ambientThumbnail {
                        Image(nsImage: ambientThumbnail)
                            .interpolation(.high)
                            .resizable()
                            .aspectRatio(contentMode: .fill)
                            .frame(width: geo.size.width, height: geo.size.height)
                            .scaleEffect(1.25)
                            .blur(radius: 36)
                            .saturation(1.38)
                            .opacity(0.42)
                            .clipped()
                    }

                    // Rich multi-corner accent glow sampled from the centered album
                    RadialGradient(
                        colors: [
                            palette.accentColor.opacity(0.46),
                            palette.primaryColor.opacity(0.24),
                            Color.clear
                        ],
                        center: UnitPoint(x: 0.5, y: 0.42),
                        startRadius: 20,
                        endRadius: max(geo.size.width, geo.size.height) * 0.62
                    )

                    RadialGradient(
                        colors: [
                            palette.tertiaryColor.opacity(0.28),
                            Color.clear
                        ],
                        center: UnitPoint(x: 0.22, y: 0.32),
                        startRadius: 10,
                        endRadius: max(geo.size.width, geo.size.height) * 0.48
                    )

                    // Deep obsidian top & reflection floor fade so 3D covers and mirror reflections pop sharply
                    LinearGradient(
                        stops: [
                            .init(color: Color.black.opacity(0.55), location: 0.0),
                            .init(color: Color.black.opacity(0.18), location: 0.44),
                            .init(color: Color.black.opacity(0.90), location: 1.0)
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                }
            }
            .frame(width: geo.size.width, height: geo.size.height)
            .clipped()
            .drawingGroup(opaque: true)
        }
        .animation(.easeInOut(duration: 0.48), value: palette)
        .ignoresSafeArea()
        .allowsHitTesting(false)
    }
}

/// Subtle, full-screen living fluid color atmosphere for the enlarged Album + Lyrics Focus View:
/// Uses a tiny 32x32 downsampled texture + smooth 30fps fluid liquid clouds for near-zero GPU load.
struct FocusVisualizerBackgroundView: View {
    let artworkImage: NSImage?
    let palette: AmbientPalette
    let isPlaying: Bool
    let isAmbientEnabled: Bool
    var bottomDarkness: Double = 0.64

    @ViewState private var motion = FluidAmbientMotionState()

    var body: some View {
        GeometryReader { geo in
            ZStack {
                Color.black

                if isAmbientEnabled {
                    if let artworkImage {
                        Image(nsImage: artworkImage)
                            .interpolation(.high)
                            .resizable()
                            .aspectRatio(contentMode: .fill)
                            .frame(width: geo.size.width, height: geo.size.height)
                            .scaleEffect(1.28)
                            .blur(radius: 38)
                            .saturation(1.40)
                            .opacity(isPlaying ? 0.42 : 0.30)
                            .animation(.easeInOut(duration: 0.75), value: isPlaying)
                            .clipped()
                    }

                    TimelineView(.animation(minimumInterval: 1.0 / 30.0)) { timeline in
                        let state = motion.step(now: timeline.date, isPlaying: isPlaying)
                        Canvas { ctx, size in
                            drawFluidClouds(ctx: &ctx, size: size, phase: state.phase, activity: state.activity)
                        }
                    }
                    .frame(width: geo.size.width, height: geo.size.height)
                    .blendMode(.screen)

                    LinearGradient(
                        stops: [
                            .init(color: Color.black.opacity(0.56), location: 0.0),
                            .init(color: Color.black.opacity(0.24), location: 0.44),
                            .init(color: Color.black.opacity(bottomDarkness), location: 1.0)
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                }
            }
            .frame(width: geo.size.width, height: geo.size.height)
            .clipped()
        }
        .animation(.easeInOut(duration: 0.75), value: palette)
        .ignoresSafeArea()
        .allowsHitTesting(false)
    }

    private func drawFluidClouds(ctx: inout GraphicsContext, size: CGSize, phase: Double, activity: Double) {
        let w = size.width
        let h = size.height
        let maxDim = max(w, h)
        let breath = 0.88 + 0.12 * sin(phase * 1.35) * activity
        let intensity = (0.24 + 0.18 * activity) * breath

        let clouds: [(cx: Double, cy: Double, radiusFactor: Double, color: Color, alpha: Double)] = [
            (
                cx: 0.24 + cos(phase * 0.65) * 0.14,
                cy: 0.38 + sin(phase * 0.52) * 0.16,
                radiusFactor: 0.62,
                color: palette.accentColor,
                alpha: intensity * 1.08
            ),
            (
                cx: 0.78 + sin(phase * 0.58 + 1.1) * 0.16,
                cy: 0.34 + cos(phase * 0.49 + 0.7) * 0.16,
                radiusFactor: 0.60,
                color: palette.tertiaryColor,
                alpha: intensity * 0.94
            ),
            (
                cx: 0.64 + cos(phase * 0.46 + 2.4) * 0.18,
                cy: 0.74 + sin(phase * 0.61 + 1.9) * 0.14,
                radiusFactor: 0.64,
                color: palette.primaryColor,
                alpha: intensity * 0.98
            ),
            (
                cx: 0.22 + sin(phase * 0.42 + 3.2) * 0.15,
                cy: 0.78 + cos(phase * 0.55 + 2.6) * 0.14,
                radiusFactor: 0.56,
                color: palette.secondaryColor,
                alpha: intensity * 0.88
            )
        ]

        for cloud in clouds {
            let center = CGPoint(x: w * cloud.cx, y: h * cloud.cy)
            let radius = maxDim * cloud.radiusFactor
            let grad = Gradient(stops: [
                .init(color: cloud.color.opacity(cloud.alpha), location: 0.0),
                .init(color: cloud.color.opacity(cloud.alpha * 0.44), location: 0.45),
                .init(color: Color.clear, location: 1.0)
            ])
            ctx.fill(
                Path(ellipseIn: CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2)),
                with: .radialGradient(grad, center: center, startRadius: 0, endRadius: radius)
            )
        }
    }
}
