import SwiftUI

public enum FocusVisualizerStyle: String, CaseIterable, Sendable {
    case wavesAurora = "Vlny"
    case spectrum = "Spektrum"
    case minimal = "Čierna"

    public var next: FocusVisualizerStyle {
        switch self {
        case .wavesAurora: return .spectrum
        case .spectrum: return .minimal
        case .minimal: return .wavesAurora
        }
    }

    public var systemImage: String {
        switch self {
        case .wavesAurora: return "waveform.path.ecg"
        case .spectrum: return "chart.bar.fill"
        case .minimal: return "moon.fill"
        }
    }
}

/// Smoothly integrates time phase and energy decay so pausing playback
/// NEVER snaps or stutters — waves calmly breathe down to stillness and wake smoothly on Play.
final class VisualizerMotionState {
    var phase: Double = 0
    var energy: Double = 0.2
    var lastDate: Date?

    func step(now: Date, isPlaying: Bool) -> (phase: Double, energy: Double) {
        let dt: Double
        if let last = lastDate {
            dt = max(0, min(0.05, now.timeIntervalSince(last)))
        } else {
            dt = 0.016
        }
        lastDate = now

        let targetEnergy = isPlaying ? 1.0 : 0.14
        let lerpRate = isPlaying ? 4.2 : 2.6
        energy += (targetEnergy - energy) * min(1.0, dt * lerpRate)

        let speed = 0.35 + energy * 1.45
        phase += dt * speed
        return (phase, energy)
    }
}

/// GPU-accelerated deep-black animated visualizer background for the Apple Music Album + Lyrics Focus View:
/// - `wavesAurora`: Living slow-morphing album-color aurora clouds + silky multi-harmonic audio wave ribbons
/// - `spectrum`: Sharp minimalist architectural frequency bars dancing cleanly along the dark horizon
/// - `minimal`: Deep pure OLED black with subtle static artwork aura
struct FocusVisualizerBackgroundView: View {
    let palette: AmbientPalette
    let isPlaying: Bool
    let style: FocusVisualizerStyle
    let isAmbientEnabled: Bool

    @ViewState private var motion = VisualizerMotionState()

    var body: some View {
        ZStack {
            Color.black

            if style == .minimal {
                if isAmbientEnabled {
                    RadialGradient(
                        colors: [
                            palette.primaryColor.opacity(0.26),
                            palette.secondaryColor.opacity(0.10),
                            Color.black
                        ],
                        center: UnitPoint(x: 0.28, y: 0.54),
                        startRadius: 30,
                        endRadius: 520
                    )
                }
            } else {
                TimelineView(.animation(minimumInterval: 1.0 / 60.0)) { timeline in
                    let state = motion.step(now: timeline.date, isPlaying: isPlaying)
                    Canvas { ctx, size in
                        drawAmbientAurora(ctx: &ctx, size: size, phase: state.phase, energy: state.energy)
                        switch style {
                        case .wavesAurora:
                            drawWaveRibbons(ctx: &ctx, size: size, phase: state.phase, energy: state.energy)
                        case .spectrum:
                            drawArchitecturalSpectrum(ctx: &ctx, size: size, phase: state.phase, energy: state.energy)
                        case .minimal:
                            break
                        }
                    }
                }
            }
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
    }

    private func drawAmbientAurora(ctx: inout GraphicsContext, size: CGSize, phase: Double, energy: Double) {
        let baseAlpha = isAmbientEnabled ? (0.20 + energy * 0.14) : (0.06 + energy * 0.04)
        let primary = isAmbientEnabled ? palette.primaryColor : Color.white
        let secondary = isAmbientEnabled ? palette.secondaryColor : Color(white: 0.65)

        let orbs: [(cx: Double, cy: Double, r: Double, color: Color, alpha: Double)] = [
            (
                cx: 0.28 + cos(phase * 0.32) * 0.08,
                cy: 0.52 + sin(phase * 0.27) * 0.09,
                r: 0.44 + sin(phase * 0.41) * 0.04 * energy,
                color: primary,
                alpha: baseAlpha
            ),
            (
                cx: 0.72 + sin(phase * 0.24) * 0.10,
                cy: 0.44 + cos(phase * 0.30) * 0.10,
                r: 0.40 + cos(phase * 0.37) * 0.04 * energy,
                color: secondary,
                alpha: baseAlpha * 0.82
            ),
            (
                cx: 0.50 + cos(phase * 0.19 + 1.4) * 0.14,
                cy: 0.74 + sin(phase * 0.23 + 0.8) * 0.08,
                r: 0.36,
                color: primary,
                alpha: baseAlpha * 0.55
            )
        ]

        let maxDim = max(size.width, size.height)
        for orb in orbs {
            let center = CGPoint(x: size.width * orb.cx, y: size.height * orb.cy)
            let radius = maxDim * orb.r
            let grad = Gradient(colors: [
                orb.color.opacity(orb.alpha),
                orb.color.opacity(orb.alpha * 0.32),
                Color.clear
            ])
            ctx.fill(
                Path(ellipseIn: CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2)),
                with: .radialGradient(grad, center: center, startRadius: 0, endRadius: radius)
            )
        }
    }

    private func drawWaveRibbons(ctx: inout GraphicsContext, size: CGSize, phase: Double, energy: Double) {
        let w = size.width
        let h = size.height
        let primary = isAmbientEnabled ? palette.primaryColor : Color.white

        // 4 layered harmonic sine ribbons drifting across the lower-mid black canvas
        let layers: [(yRatio: Double, amp: Double, freq: Double, speed: Double, opacity: Double, width: CGFloat, useWhite: Bool)] = [
            (0.68, 34, 2.4, 1.00, 0.22, 1.5, false),
            (0.73, 26, 3.6, -0.78, 0.16, 1.2, true),
            (0.79, 20, 5.2, 1.25, 0.14, 1.0, false),
            (0.85, 14, 4.1, -0.95, 0.10, 0.9, true)
        ]

        let beatPulse = 0.78 + 0.22 * pow(0.5 + 0.5 * sin(phase * 3.1), 2.0)

        for (layerIdx, layer) in layers.enumerated() {
            var path = Path()
            let baseY = h * layer.yRatio
            let steps = 96
            let scaledAmp = layer.amp * energy * beatPulse

            for i in 0...steps {
                let t = Double(i) / Double(steps)
                let x = t * w
                let edgeFade = sin(t * .pi)
                let wave1 = sin(t * .pi * 2.0 * layer.freq + phase * layer.speed + Double(layerIdx) * 1.1)
                let wave2 = sin(t * .pi * 2.0 * (layer.freq * 1.73) - phase * (layer.speed * 0.65)) * 0.45
                let wave3 = cos(t * .pi * 2.0 * 0.9 + phase * 0.45) * 0.30
                let y = baseY + (wave1 + wave2 + wave3) * scaledAmp * edgeFade

                if i == 0 {
                    path.move(to: CGPoint(x: x, y: y))
                } else {
                    path.addLine(to: CGPoint(x: x, y: y))
                }
            }

            let strokeColor = layer.useWhite
                ? Color.white.opacity(layer.opacity * (0.45 + 0.55 * energy))
                : primary.opacity(layer.opacity * 1.5 * (0.45 + 0.55 * energy))

            ctx.stroke(
                path,
                with: .color(strokeColor),
                style: StrokeStyle(lineWidth: layer.width, lineCap: .square, lineJoin: .round)
            )

            // Soft subtle luminous fill fading downward into pure black below the ribbon
            var fillPath = path
            fillPath.addLine(to: CGPoint(x: w, y: h))
            fillPath.addLine(to: CGPoint(x: 0, y: h))
            fillPath.closeSubpath()

            let fillGrad = Gradient(colors: [
                strokeColor.opacity(0.28),
                Color.clear
            ])
            ctx.fill(
                fillPath,
                with: .linearGradient(fillGrad, startPoint: CGPoint(x: 0, y: baseY - scaledAmp), endPoint: CGPoint(x: 0, y: h))
            )
        }
    }

    private func drawArchitecturalSpectrum(ctx: inout GraphicsContext, size: CGSize, phase: Double, energy: Double) {
        let barCount = 56
        let totalWidth = size.width * 0.88
        let startX = (size.width - totalWidth) * 0.5
        let strideX = totalWidth / CGFloat(barCount)
        let barWidth = max(2, strideX * 0.42)
        let baselineY = size.height * 0.94
        let maxHeight = size.height * 0.24
        let primary = isAmbientEnabled ? palette.primaryColor : Color.white

        for i in 0..<barCount {
            let norm = Double(i) / Double(barCount - 1)
            let arch = pow(sin(norm * .pi), 0.7)
            let b1 = 0.5 + 0.5 * sin(phase * 2.4 + norm * 14.0)
            let b2 = 0.5 + 0.5 * cos(phase * 3.9 - norm * 23.0 + Double(i % 5))
            let b3 = 0.5 + 0.5 * sin(phase * 1.3 + norm * 6.5)
            let level = (b1 * 0.45 + b2 * 0.35 + b3 * 0.20) * arch
            let barH = max(3, maxHeight * level * (0.14 + 0.86 * energy))

            let x = startX + CGFloat(i) * strideX + (strideX - barWidth) * 0.5
            let rect = CGRect(x: x, y: baselineY - barH, width: barWidth, height: barH)

            let barGrad = Gradient(colors: [
                Color.white.opacity(0.26 * (0.35 + 0.65 * energy)),
                primary.opacity(0.32 * (0.35 + 0.65 * energy)),
                Color.clear
            ])
            ctx.fill(
                Path(rect),
                with: .linearGradient(barGrad, startPoint: CGPoint(x: x, y: rect.minY), endPoint: CGPoint(x: x, y: rect.maxY))
            )
        }
    }
}
