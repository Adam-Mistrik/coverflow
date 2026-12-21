import SwiftUI

/// Authentic minimalist Apple Music Lossless double-wave glyph rendered sharply in Canvas.
struct LosslessGlyphView: View {
    var size: CGFloat = 13

    var body: some View {
        Canvas { ctx, sz in
            let midY = sz.height * 0.5
            let w = sz.width

            func drawWave(amplitude: CGFloat, phase: CGFloat, opacity: Double, lineWidth: CGFloat) {
                var path = Path()
                let steps = 28
                for i in 0...steps {
                    let t = CGFloat(i) / CGFloat(steps)
                    let x = t * w
                    // Bell envelope so waves taper cleanly to zero at left & right ends
                    let env = sin(t * .pi)
                    let y = midY + sin(t * .pi * 2.5 + phase) * amplitude * env
                    if i == 0 {
                        path.move(to: CGPoint(x: x, y: y))
                    } else {
                        path.addLine(to: CGPoint(x: x, y: y))
                    }
                }
                ctx.stroke(
                    path,
                    with: .color(.white.opacity(opacity)),
                    style: StrokeStyle(lineWidth: lineWidth, lineCap: .square, lineJoin: .round)
                )
            }

            drawWave(amplitude: sz.height * 0.40, phase: 0.0, opacity: 0.96, lineWidth: 1.3)
            drawWave(amplitude: sz.height * 0.28, phase: .pi, opacity: 0.55, lineWidth: 1.0)
        }
        .frame(width: size * 1.45, height: size)
    }
}

/// Sharp, borderless Lossless / Hi-Res Lossless / Dolby Atmos audio quality badge.
/// Clicking opens a compact pure-black technical quality sheet (bit depth, sample rate, codec).
struct AudioQualityBadgeView: View {
    let quality: AudioQualityInfo
    var compact: Bool = false

    @ViewState private var showInfoPopover = false
    @ViewState private var isHovering = false

    var body: some View {
        Button {
            showInfoPopover.toggle()
        } label: {
            HStack(spacing: compact ? 4 : 6) {
                if quality.tier.isLosslessOrBetter {
                    LosslessGlyphView(size: compact ? 10 : 12)
                }

                Text(quality.badgeLabel)
                    .font(.system(size: compact ? 9.5 : 11, weight: .semibold))
                    .foregroundStyle(.white.opacity(isHovering ? 1.0 : 0.88))
                    .lineLimit(1)

                if !compact, let sr = quality.formattedSampleRate, quality.tier.isLosslessOrBetter {
                    Text(sr)
                        .font(.system(size: 10, weight: .medium).monospacedDigit())
                        .foregroundStyle(.white.opacity(0.54))
                        .lineLimit(1)
                }
            }
            .padding(.horizontal, compact ? 6 : 9)
            .padding(.vertical, compact ? 2.5 : 4.5)
            .background(
                Rectangle()
                    .fill(Color.white.opacity(isHovering ? 0.16 : 0.10))
            )
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            isHovering = hovering
        }
        .help("Klikni pre detail kvality zvuku")
        .popover(isPresented: $showInfoPopover, arrowEdge: .bottom) {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 7) {
                    if quality.tier.isLosslessOrBetter {
                        LosslessGlyphView(size: 15)
                    }
                    Text(quality.badgeLabel)
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(.white)
                }

                if !quality.technicalSummary.isEmpty {
                    Text(quality.technicalSummary)
                        .font(.system(size: 12, weight: .semibold).monospacedDigit())
                        .foregroundStyle(.white.opacity(0.84))
                }

                Text(explanationText)
                    .font(.system(size: 11.5))
                    .foregroundStyle(.white.opacity(0.56))
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(14)
            .frame(width: 260, alignment: .leading)
            .background(Color.black)
        }
    }

    private var explanationText: String {
        switch quality.tier {
        case .hiResLossless:
            return "Bezstratový zvuk vo vysokom rozlíšení (nad 48 kHz) prehrávaný bez rekompresie."
        case .lossless:
            if quality.codec.contains("Apple Music") {
                return "Prehráva priamo cez natívny engine apky Hudba podľa tvojho nastavenia Kvality zvuku (Lossless)."
            }
            return "Bezstratová kvalita zvuku dekódovaná natívne cez CoreAudio bez straty dát."
        case .dolbyAtmos:
            return "Priestorový zvuk Dolby Atmos."
        case .standard:
            return "Štandardná komprimovaná kvalita zo zdrojového súboru."
        }
    }
}
