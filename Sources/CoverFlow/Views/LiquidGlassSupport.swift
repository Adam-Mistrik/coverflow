import AppKit
import SwiftUI

/// Fallback live macOS GPU blur for macOS 14–15 where native `.glassEffect()` is unavailable.
struct FallbackGlassBlurView: NSViewRepresentable {
    var material: NSVisualEffectView.Material = .hudWindow
    var blendingMode: NSVisualEffectView.BlendingMode = .withinWindow

    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = material
        view.blendingMode = blendingMode
        view.state = .active
        return view
    }

    func updateNSView(_ nsView: NSVisualEffectView, context: Context) {
        nsView.material = material
        nsView.blendingMode = blendingMode
        nsView.state = .active
    }
}

/// Applies Apple's official native macOS 26/27 Liquid Glass (`.glassEffect`) when available,
/// with a seamless native `NSVisualEffectView` fallback on macOS 14–15 / older SDKs.
struct AppleLiquidGlassModifier<S: Shape>: ViewModifier {
    let shape: S
    var clear: Bool = false
    var interactive: Bool = false
    var tint: Color? = nil

    func body(content: Content) -> some View {
        #if compiler(>=6.2)
        if #available(macOS 26.0, *) {
            content.glassEffect(resolvedNativeGlass, in: shape)
        } else {
            fallbackBody(content)
        }
        #else
        fallbackBody(content)
        #endif
    }

    #if compiler(>=6.2)
    @available(macOS 26.0, *)
    private var resolvedNativeGlass: Glass {
        var g: Glass = clear ? .clear : .regular
        if let tint {
            g = g.tint(tint)
        }
        if interactive {
            g = g.interactive()
        }
        return g
    }
    #endif

    private func fallbackBody(_ content: Content) -> some View {
        content.background(
            ZStack {
                FallbackGlassBlurView(material: .hudWindow, blendingMode: .withinWindow)
                    .clipShape(shape)
                if let tint {
                    shape.fill(tint.opacity(0.28))
                } else {
                    shape.fill(Color.white.opacity(clear ? 0.14 : 0.09))
                }
            }
        )
    }
}

/// Applies native Apple `.buttonStyle(.glass)` / `.buttonStyle(.glassProminent)` on macOS 26+
/// so buttons get real Apple Liquid Glass press bounce and cursor-reactive light refraction.
struct AppleGlassButtonModifier: ViewModifier {
    var prominent: Bool = false
    var compact: Bool = false

    func body(content: Content) -> some View {
        #if compiler(>=6.2)
        if #available(macOS 26.0, *) {
            if prominent {
                content
                    .buttonStyle(.glassProminent)
                    .tint(.white)
                    .controlSize(compact ? .small : .regular)
            } else {
                content
                    .buttonStyle(.glass)
                    .controlSize(compact ? .small : .regular)
            }
        } else {
            content.buttonStyle(ClassicGlossyButtonStyle(accent: prominent, compact: compact))
        }
        #else
        content.buttonStyle(ClassicGlossyButtonStyle(accent: prominent, compact: compact))
        #endif
    }
}

/// Container that groups sibling Liquid Glass controls so they merge and refract together natively on macOS 26/27.
struct AppleLiquidGlassContainer<Content: View>: View {
    var spacing: CGFloat = 8
    @ViewBuilder var content: () -> Content

    var body: some View {
        #if compiler(>=6.2)
        if #available(macOS 26.0, *) {
            GlassEffectContainer(spacing: spacing) {
                content()
            }
        } else {
            content()
        }
        #else
        content()
        #endif
    }
}

extension View {
    func appleLiquidGlass<S: Shape>(
        in shape: S,
        clear: Bool = false,
        interactive: Bool = false,
        tint: Color? = nil
    ) -> some View {
        modifier(AppleLiquidGlassModifier(shape: shape, clear: clear, interactive: interactive, tint: tint))
    }

    func appleGlassButton(prominent: Bool = false, compact: Bool = false) -> some View {
        modifier(AppleGlassButtonModifier(prominent: prominent, compact: compact))
    }
}
