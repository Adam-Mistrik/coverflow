import AppKit
import SwiftUI

/// Native macOS live GPU blur backing for authentic Liquid Glass capsules.
struct LiquidGlassBlurView: NSViewRepresentable {
    var material: NSVisualEffectView.Material = .hudWindow
    var blendingMode: NSVisualEffectView.BlendingMode = .withinWindow

    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = material
        view.blendingMode = blendingMode
        view.state = .active
        view.isEmphasized = false
        return view
    }

    func updateNSView(_ nsView: NSVisualEffectView, context: Context) {
        nsView.material = material
        nsView.blendingMode = blendingMode
        nsView.state = .active
    }
}

/// Authentic Apple Liquid Glass capsule/rounded-rect surface with real-time blur,
/// subtle inner specular sheen, and dual-catchlight refractive rim border.
struct LiquidGlassSurface<S: InsettableShape>: View {
    let shape: S
    var tintOpacity: Double = 0.10
    var shadowRadius: CGFloat = 18

    var body: some View {
        ZStack {
            LiquidGlassBlurView(material: .hudWindow, blendingMode: .withinWindow)
                .clipShape(shape)

            // Subtle dark-tinted glass depth so white typography stays crystal-legible over bright albums
            shape
                .fill(Color.black.opacity(0.24))

            // Top specular light reflection across the curved liquid surface
            shape
                .fill(
                    LinearGradient(
                        stops: [
                            .init(color: .white.opacity(tintOpacity + 0.08), location: 0.0),
                            .init(color: .white.opacity(tintOpacity * 0.35), location: 0.28),
                            .init(color: .clear, location: 0.58),
                            .init(color: .white.opacity(0.04), location: 1.0)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )

            // Refractive specular rim (brighter top-left & subtle bottom-right edge bounce)
            shape
                .strokeBorder(
                    LinearGradient(
                        stops: [
                            .init(color: .white.opacity(0.46), location: 0.0),
                            .init(color: .white.opacity(0.14), location: 0.35),
                            .init(color: .white.opacity(0.06), location: 0.68),
                            .init(color: .white.opacity(0.24), location: 1.0)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 0.9
                )
        }
        .shadow(color: .black.opacity(0.42), radius: shadowRadius, y: 8)
    }
}

/// Minimalist Liquid Glass pill button style (replaces heavy skeuomorphic chrome everywhere).
struct ClassicGlossyButtonStyle: ButtonStyle {
    var accent: Bool = false
    var compact: Bool = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: compact ? 12 : 13, weight: .medium))
            .foregroundStyle(.white.opacity(configuration.isPressed ? 0.72 : 0.94))
            .padding(.horizontal, compact ? 12 : 16)
            .padding(.vertical, compact ? 6 : 8)
            .background(
                ZStack {
                    if accent {
                        Capsule()
                            .fill(
                                LinearGradient(
                                    colors: [Color.white.opacity(0.28), Color.white.opacity(0.14)],
                                    startPoint: .top,
                                    endPoint: .bottom
                                )
                            )
                    } else {
                        LiquidGlassBlurView(material: .hudWindow, blendingMode: .withinWindow)
                            .clipShape(Capsule())
                        Capsule()
                            .fill(Color.white.opacity(configuration.isPressed ? 0.14 : 0.07))
                    }

                    Capsule()
                        .strokeBorder(
                            LinearGradient(
                                colors: [Color.white.opacity(accent ? 0.52 : 0.34), Color.white.opacity(0.10)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ),
                            lineWidth: 0.85
                        )
                }
            )
            .shadow(color: .black.opacity(0.28), radius: 8, y: 3)
            .scaleEffect(configuration.isPressed ? 0.96 : 1.0)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

/// Weightless minimalist icon control with liquid glass hover halo (no heavy frame at rest).
struct LiquidGlassIconButton: View {
    let systemName: String
    var hitSize: CGFloat = 36
    var iconSize: CGFloat = 17
    var isPrimary: Bool = false
    var isActive: Bool = false
    var helpText: String
    let action: () -> Void

    @ViewState private var isHovering = false

    var body: some View {
        Button(action: action) {
            ZStack {
                Circle()
                    .fill(circleFill)
                    .overlay(
                        Circle()
                            .strokeBorder(circleBorder, lineWidth: isPrimary ? 0.95 : 0.75)
                    )
                    .opacity(showCircle ? 1.0 : 0.0)

                Image(systemName: systemName)
                    .font(.system(size: iconSize, weight: isPrimary ? .semibold : .medium))
                    .foregroundStyle(iconColor)
                    .symbolRenderingMode(.hierarchical)
                    .offset(x: (isPrimary && systemName == "play.fill") ? 1.5 : 0)
            }
            .frame(width: hitSize, height: hitSize)
            .contentShape(Circle())
            .scaleEffect(isHovering ? 1.08 : 1.0)
            .animation(.spring(response: 0.24, dampingFraction: 0.76), value: isHovering)
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            isHovering = hovering
        }
        .help(helpText)
    }

    private var showCircle: Bool {
        isPrimary || isHovering || isActive
    }

    private var circleFill: LinearGradient {
        if isPrimary {
            return LinearGradient(
                colors: isHovering
                    ? [Color.white.opacity(0.32), Color.white.opacity(0.16)]
                    : [Color.white.opacity(0.22), Color.white.opacity(0.09)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        }
        if isActive {
            return LinearGradient(
                colors: [Color.white.opacity(0.22), Color.white.opacity(0.10)],
                startPoint: .top,
                endPoint: .bottom
            )
        }
        return LinearGradient(
            colors: [Color.white.opacity(0.16), Color.white.opacity(0.06)],
            startPoint: .top,
            endPoint: .bottom
        )
    }

    private var circleBorder: Color {
        if isPrimary { return Color.white.opacity(isHovering ? 0.56 : 0.36) }
        if isActive { return Color.white.opacity(0.38) }
        return Color.white.opacity(0.22)
    }

    private var iconColor: Color {
        if isPrimary { return .white }
        if isActive { return .white }
        return .white.opacity(isHovering ? 0.98 : 0.78)
    }
}

/// Refined Apple Liquid Glass scrubber bar:
/// Ultra-clean translucent track at rest (5px), smoothly swells to 8px with subtle luminous bead
/// on hover or drag — zero clunky retro knobs, instant click-to-seek and buttery drag-to-seek.
struct LiquidGlassScrubber: View {
    var value: Double
    var range: ClosedRange<Double>
    var restingHeight: CGFloat = 5
    var activeHeight: CGFloat = 8
    var disabled: Bool = false
    var onDragChanged: (Double) -> Void
    var onDragEnded: (Double) -> Void

    @ViewState private var isHovering = false
    @ViewState private var isDragging = false

    var body: some View {
        GeometryReader { geo in
            let width = max(32, geo.size.width)
            let span = max(0.0001, range.upperBound - range.lowerBound)
            let normalized = max(0, min(1, (value - range.lowerBound) / span))
            let expanded = (isHovering || isDragging) && !disabled
            let barHeight = expanded ? activeHeight : restingHeight
            let fillWidth = max(barHeight, normalized * width)

            ZStack(alignment: .leading) {
                // Translucent glass track channel
                Capsule()
                    .fill(Color.white.opacity(expanded ? 0.22 : 0.15))
                    .overlay(
                        Capsule()
                            .strokeBorder(Color.white.opacity(expanded ? 0.22 : 0.10), lineWidth: 0.5)
                    )
                    .frame(height: barHeight)

                // Luminous liquid fill
                Capsule()
                    .fill(
                        LinearGradient(
                            colors: [
                                Color.white.opacity(expanded ? 0.98 : 0.86),
                                Color.white.opacity(expanded ? 0.88 : 0.72)
                            ],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                    .shadow(color: .white.opacity(isDragging ? 0.45 : 0.16), radius: isDragging ? 7 : 3)
                    .frame(width: disabled ? 0 : fillWidth, height: barHeight)

                // Subtle glass bead appears cleanly only on hover / drag
                if expanded {
                    Circle()
                        .fill(Color.white)
                        .shadow(color: .black.opacity(0.35), radius: 3, y: 1)
                        .frame(width: isDragging ? 14 : 11, height: isDragging ? 14 : 11)
                        .offset(x: max(0, min(width - (isDragging ? 14 : 11), normalized * width - (isDragging ? 7 : 5.5))))
                        .transition(.scale.combined(with: .opacity))
                }
            }
            .frame(height: 20)
            .contentShape(Rectangle())
            .animation(.spring(response: 0.24, dampingFraction: 0.80), value: expanded)
            .animation(.easeOut(duration: 0.10), value: isDragging)
            .onHover { hovering in
                isHovering = hovering
            }
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { drag in
                        guard !disabled else { return }
                        isDragging = true
                        let ratio = max(0, min(1, drag.location.x / width))
                        onDragChanged(range.lowerBound + ratio * span)
                    }
                    .onEnded { drag in
                        guard !disabled else { return }
                        let ratio = max(0, min(1, drag.location.x / width))
                        isDragging = false
                        onDragEnded(range.lowerBound + ratio * span)
                    }
            )
        }
        .frame(height: 20)
    }
}

/// Isolated playback timeline scrubber observing ONLY `PlaybackProgress` for 120fps stage performance.
struct PlaybackTimelineScrubberView: View {
    let progress: PlaybackProgress
    let hasTrack: Bool
    let onSeek: (TimeInterval) -> Void

    @ViewState private var isScrubbing = false
    @ViewState private var scrubPreviewTime: TimeInterval = 0

    var body: some View {
        let totalDur = max(progress.duration, 1)
        let shownTime = isScrubbing ? scrubPreviewTime : min(progress.currentTime, totalDur)
        let remaining = max(0, totalDur - shownTime)

        HStack(spacing: 10) {
            Text(TimeFormatter.format(shownTime))
                .font(.system(size: 10.5, weight: .medium).monospacedDigit())
                .foregroundStyle(.white.opacity(hasTrack ? 0.68 : 0.30))
                .frame(width: 36, alignment: .trailing)

            LiquidGlassScrubber(
                value: shownTime,
                range: 0...totalDur,
                restingHeight: 4.5,
                activeHeight: 7.5,
                disabled: !hasTrack,
                onDragChanged: { newVal in
                    isScrubbing = true
                    scrubPreviewTime = newVal
                },
                onDragEnded: { finalVal in
                    scrubPreviewTime = finalVal
                    isScrubbing = false
                    onSeek(finalVal)
                }
            )

            Text("-\(TimeFormatter.format(remaining))")
                .font(.system(size: 10.5, weight: .medium).monospacedDigit())
                .foregroundStyle(.white.opacity(hasTrack ? 0.68 : 0.30))
                .frame(width: 40, alignment: .leading)
        }
    }
}

/// Minimalist floating Apple Liquid Glass top HUD:
/// Three weightless translucent floating glass islands over the full-bleed ambient Cover Flow stage —
/// zero heavy bars, zero harsh borders, larger serene playback controls, expandable smoked-glass search.
struct UnifiedTopHUDView: View {
    @Bindable var viewModel: CoverFlowViewModel
    var isSearchFocused: FocusState<Bool>.Binding

    @ViewState private var isSearchExpanded = false

    private var showSearchField: Bool {
        isSearchExpanded || !viewModel.searchQuery.isEmpty || isSearchFocused.wrappedValue
    }

    var body: some View {
        HStack(alignment: .center, spacing: 14) {
            // LEFT FLOATING LIQUID GLASS PILL: Hide · Source · Volume
            HStack(spacing: 6) {
                LiquidGlassIconButton(
                    systemName: "chevron.up",
                    hitSize: 30,
                    iconSize: 12,
                    helpText: "Skryť ovládanie (H)"
                ) {
                    viewModel.toggleHUDVisibility()
                }

                // Minimalist Library Source switcher
                Menu {
                    Section("Zdroj hudby") {
                        ForEach(LibrarySource.allCases) { source in
                            Button {
                                viewModel.selectedSource = source
                            } label: {
                                Label(
                                    viewModel.selectedSource == source ? "✓ \(source.rawValue)" : source.rawValue,
                                    systemImage: source.systemImage
                                )
                            }
                        }
                    }

                    Divider()

                    Button {
                        viewModel.openLocalFolderPicker()
                    } label: {
                        Label("Pridať lokálny priečinok…", systemImage: "folder.badge.plus")
                    }

                    Button {
                        viewModel.selectedSource = .appleMusic
                        Task { await viewModel.refreshAppleMusicLibrary() }
                    } label: {
                        Label("Obnoviť Apple Music", systemImage: "arrow.clockwise")
                    }

                    Divider()

                    Button {
                        withAnimation(.easeInOut(duration: 0.45)) {
                            viewModel.isAmbientGlowEnabled.toggle()
                        }
                    } label: {
                        Label(
                            viewModel.isAmbientGlowEnabled ? "Ambientné pozadie: Zapnuté" : "Ambientné pozadie: Čierne",
                            systemImage: "sparkles.rectangle.stack"
                        )
                    }
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: viewModel.selectedSource.systemImage)
                            .font(.system(size: 11.5, weight: .medium))
                        Text(viewModel.selectedSource.rawValue)
                            .font(.system(size: 12, weight: .medium))
                            .lineLimit(1)
                        Image(systemName: "chevron.down")
                            .font(.system(size: 8.5, weight: .semibold))
                            .opacity(0.65)
                    }
                    .foregroundStyle(.white.opacity(0.92))
                    .padding(.horizontal, 6)
                    .padding(.vertical, 4)
                }
                .menuStyle(.borderlessButton)
                .fixedSize()

                Rectangle()
                    .fill(Color.white.opacity(0.14))
                    .frame(width: 0.7, height: 16)
                    .padding(.horizontal, 2)

                // Minimalist Liquid Glass Volume slider
                HStack(spacing: 6) {
                    Button {
                        viewModel.volume = viewModel.volume > 0.01 ? 0 : 0.8
                    } label: {
                        Image(systemName: volumeIconName)
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(.white.opacity(0.80))
                            .frame(width: 16)
                    }
                    .buttonStyle(.plain)
                    .help("Stlmiť / Zapnúť zvuk (M)")

                    LiquidGlassScrubber(
                        value: viewModel.volume,
                        range: 0...1,
                        restingHeight: 4,
                        activeHeight: 6.5,
                        onDragChanged: { val in viewModel.volume = val },
                        onDragEnded: { val in viewModel.volume = val }
                    )
                    .frame(width: 66)
                }
                .padding(.trailing, 4)
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 5)
            .background(LiquidGlassSurface(shape: Capsule(), tintOpacity: 0.08, shadowRadius: 14))

            Spacer(minLength: 8)

            // CENTER FLOATING LIQUID GLASS PLAYER ISLAND: Larger minimalist controls + thin luminous scrubber
            VStack(spacing: 3) {
                HStack(spacing: 12) {
                    LiquidGlassIconButton(
                        systemName: "shuffle",
                        hitSize: 30,
                        iconSize: 12.5,
                        isActive: viewModel.isShuffled,
                        helpText: "Náhodné poradie (S)"
                    ) {
                        viewModel.isShuffled.toggle()
                    }

                    LiquidGlassIconButton(
                        systemName: "backward.fill",
                        hitSize: 38,
                        iconSize: 17,
                        helpText: "Predchádzajúca skladba (⌘←)"
                    ) {
                        viewModel.previousTrack()
                    }

                    LiquidGlassIconButton(
                        systemName: viewModel.isPlaying ? "pause.fill" : "play.fill",
                        hitSize: 44,
                        iconSize: 20,
                        isPrimary: true,
                        helpText: "Prehrať / Pozastaviť (Medzerník)"
                    ) {
                        viewModel.togglePlayPause()
                    }

                    LiquidGlassIconButton(
                        systemName: "forward.fill",
                        hitSize: 38,
                        iconSize: 17,
                        helpText: "Ďalšia skladba (⌘→)"
                    ) {
                        viewModel.nextTrack()
                    }

                    LiquidGlassIconButton(
                        systemName: viewModel.repeatMode.systemImage,
                        hitSize: 30,
                        iconSize: 12.5,
                        isActive: viewModel.repeatMode != .off,
                        helpText: "Opakovanie (R)"
                    ) {
                        viewModel.cycleRepeatMode()
                    }
                }

                // Minimalist track label (fixed height -> zero layout shift on pause)
                Group {
                    if let track = viewModel.currentTrack {
                        HStack(spacing: 5) {
                            Text(track.title)
                                .font(.system(size: 11.5, weight: .semibold))
                                .foregroundStyle(.white.opacity(0.92))
                                .lineLimit(1)
                            Text("·")
                                .foregroundStyle(.white.opacity(0.42))
                            Text(track.artist)
                                .font(.system(size: 11.5, weight: .regular))
                                .foregroundStyle(.white.opacity(0.62))
                                .lineLimit(1)
                        }
                    } else {
                        Text(viewModel.centeredAlbum?.title ?? "CoverFlow")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(.white.opacity(0.42))
                            .lineLimit(1)
                    }
                }
                .frame(height: 15)

                PlaybackTimelineScrubberView(
                    progress: viewModel.progress,
                    hasTrack: viewModel.currentTrack != nil,
                    onSeek: { seconds in
                        viewModel.seek(to: seconds)
                    }
                )
            }
            .padding(.horizontal, 20)
            .padding(.top, 7)
            .padding(.bottom, 6)
            .frame(minWidth: 340, maxWidth: 450)
            .background(LiquidGlassSurface(shape: RoundedRectangle(cornerRadius: 22, style: .continuous), tintOpacity: 0.11, shadowRadius: 22))

            Spacer(minLength: 8)

            // RIGHT FLOATING LIQUID GLASS PILL: Vinyl · Lyrics · Now Playing · Expandable Smoked Search
            HStack(spacing: 4) {
                LiquidGlassIconButton(
                    systemName: "opticaldisc",
                    hitSize: 34,
                    iconSize: 15.5,
                    isActive: viewModel.vinylAlbumID != nil,
                    helpText: "Vytiahnuť / zasunúť vinyl (V)"
                ) {
                    viewModel.toggleVinylCenteredAlbum()
                }

                LiquidGlassIconButton(
                    systemName: "quote.bubble",
                    hitSize: 34,
                    iconSize: 15,
                    isActive: viewModel.showLyricsPanel,
                    helpText: "Text piesne (L)"
                ) {
                    viewModel.toggleLyricsPanel()
                }

                // Minimalist Now Playing button with fixed live pulse dot
                ZStack(alignment: .topTrailing) {
                    LiquidGlassIconButton(
                        systemName: "music.note.list",
                        hitSize: 34,
                        iconSize: 15,
                        isActive: viewModel.showNowPlayingSheet,
                        helpText: "Now Playing a fronta (N)"
                    ) {
                        if viewModel.currentTrack == nil {
                            viewModel.jumpToNowPlayingAlbum()
                        }
                        viewModel.showNowPlayingSheet.toggle()
                    }

                    Circle()
                        .fill(Color.white)
                        .shadow(color: .white.opacity(0.8), radius: 3)
                        .frame(width: 5, height: 5)
                        .offset(x: -5, y: 6)
                        .opacity(viewModel.isPlaying ? 1.0 : 0.0)
                        .animation(.easeInOut(duration: 0.25), value: viewModel.isPlaying)
                        .allowsHitTesting(false)
                }
                .popover(isPresented: $viewModel.showNowPlayingSheet, arrowEdge: .bottom) {
                    NowPlayingPopoverView(viewModel: viewModel)
                }

                Rectangle()
                    .fill(Color.white.opacity(0.14))
                    .frame(width: 0.7, height: 16)
                    .padding(.horizontal, 3)

                // Expandable smoked Liquid Glass Search (no harsh white oval!)
                HStack(spacing: 6) {
                    Button {
                        withAnimation(.spring(response: 0.30, dampingFraction: 0.82)) {
                            if showSearchField && viewModel.searchQuery.isEmpty {
                                isSearchExpanded = false
                                isSearchFocused.wrappedValue = false
                            } else {
                                isSearchExpanded = true
                                isSearchFocused.wrappedValue = true
                            }
                        }
                    } label: {
                        Image(systemName: "magnifyingglass")
                            .font(.system(size: 13.5, weight: .medium))
                            .foregroundStyle(.white.opacity(showSearchField ? 0.95 : 0.78))
                            .frame(width: 24, height: 24)
                    }
                    .buttonStyle(.plain)
                    .help("Hľadať album, interpreta alebo skladbu (⌘F)")

                    if showSearchField {
                        TextField("Hľadať…", text: $viewModel.searchQuery)
                            .textFieldStyle(.plain)
                            .font(.system(size: 12.5))
                            .foregroundStyle(.white)
                            .focused(isSearchFocused)
                            .frame(width: 124)
                            .transition(.opacity)

                        if !viewModel.searchQuery.isEmpty {
                            Button {
                                viewModel.searchQuery = ""
                            } label: {
                                Image(systemName: "xmark.circle.fill")
                                    .font(.system(size: 12))
                                    .foregroundStyle(.white.opacity(0.55))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                .padding(.horizontal, showSearchField ? 8 : 3)
                .padding(.vertical, 3)
                .background(
                    Capsule()
                        .fill(Color.white.opacity(showSearchField ? 0.11 : 0.0))
                )
                .animation(.spring(response: 0.32, dampingFraction: 0.84), value: showSearchField)
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 5)
            .background(LiquidGlassSurface(shape: Capsule(), tintOpacity: 0.08, shadowRadius: 14))
        }
        .padding(.leading, 82)
        .padding(.trailing, 18)
        .padding(.top, 12)
        .padding(.bottom, 4)
    }

    private var volumeIconName: String {
        if viewModel.volume < 0.01 { return "speaker.slash.fill" }
        if viewModel.volume < 0.45 { return "speaker.wave.1.fill" }
        return "speaker.wave.2.fill"
    }
}

/// Floating Liquid Glass reveal pill when the top HUD is hidden.
struct HiddenHUDRevealPill: View {
    let onShow: () -> Void
    @ViewState private var isHovering = false

    var body: some View {
        Button(action: onShow) {
            HStack(spacing: 5) {
                Image(systemName: "chevron.down")
                    .font(.system(size: 10, weight: .semibold))
                Text("Zobraziť")
                    .font(.system(size: 11.5, weight: .medium))
            }
            .foregroundStyle(.white.opacity(isHovering ? 0.98 : 0.72))
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .background(LiquidGlassSurface(shape: Capsule(), tintOpacity: isHovering ? 0.14 : 0.06, shadowRadius: 10))
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            isHovering = hovering
        }
        .help("Zobraziť ovládanie (H)")
    }
}

/// Refined Liquid Glass Now Playing popover.
struct NowPlayingPopoverView: View {
    @Bindable var viewModel: CoverFlowViewModel

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let track = viewModel.currentTrack {
                HStack(spacing: 12) {
                    Group {
                        if let album = viewModel.currentPlayingAlbum, let img = viewModel.artworkImage(for: album) {
                            Image(nsImage: img)
                                .resizable()
                                .aspectRatio(contentMode: .fill)
                        } else {
                            PlaceholderArtworkView(title: track.albumTitle, artist: track.artist)
                        }
                    }
                    .frame(width: 60, height: 60)
                    .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 9, style: .continuous).strokeBorder(.white.opacity(0.24), lineWidth: 0.7))

                    VStack(alignment: .leading, spacing: 3) {
                        HStack(spacing: 5) {
                            Text(track.title)
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundStyle(.white)
                                .lineLimit(1)
                            if track.isExplicit {
                                ExplicitBadgeView()
                            }
                        }
                        Text(track.artist)
                            .font(.system(size: 12.5))
                            .foregroundStyle(.white.opacity(0.72))
                            .lineLimit(1)
                        Text(track.albumTitle)
                            .font(.system(size: 11.5))
                            .foregroundStyle(.white.opacity(0.48))
                            .lineLimit(1)
                    }
                    Spacer(minLength: 4)
                }

                HStack(spacing: 8) {
                    Button {
                        viewModel.jumpToNowPlayingAlbum()
                        viewModel.showNowPlayingSheet = false
                    } label: {
                        Label("Prejsť na album", systemImage: "square.stack.3d.forward.dottedline")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(ClassicGlossyButtonStyle(accent: true, compact: true))

                    Button {
                        viewModel.showNowPlayingSheet = false
                        viewModel.toggleLyricsPanel()
                    } label: {
                        Label("Text piesne", systemImage: "quote.bubble")
                    }
                    .buttonStyle(ClassicGlossyButtonStyle(compact: true))
                }

                if let album = viewModel.currentPlayingAlbum, !album.tracks.isEmpty {
                    Rectangle().fill(Color.white.opacity(0.12)).frame(height: 0.6)
                    Text("Skladby v albume")
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.48))
                        .textCase(.uppercase)

                    ScrollView {
                        LazyVStack(spacing: 2) {
                            ForEach(album.tracks) { item in
                                let active = (item.id == track.id)
                                Button {
                                    viewModel.playAlbum(album, startingAt: item)
                                } label: {
                                    HStack(spacing: 8) {
                                        Text("\(item.trackNumber)")
                                            .font(.system(size: 10.5).monospacedDigit())
                                            .foregroundStyle(active ? .white : .white.opacity(0.42))
                                            .frame(width: 18, alignment: .trailing)
                                        Text(item.title)
                                            .font(.system(size: 12, weight: active ? .semibold : .regular))
                                            .foregroundStyle(active ? .white : .white.opacity(0.84))
                                            .lineLimit(1)
                                        Spacer()
                                        Text(item.formattedDuration)
                                            .font(.system(size: 10.5).monospacedDigit())
                                            .foregroundStyle(.white.opacity(0.46))
                                    }
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 5.5)
                                    .background(
                                        RoundedRectangle(cornerRadius: 7, style: .continuous)
                                            .fill(active ? Color.white.opacity(0.14) : Color.clear)
                                    )
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                    .frame(maxHeight: 200)
                }
            } else {
                VStack(spacing: 10) {
                    Image(systemName: "music.note")
                        .font(.system(size: 26, weight: .light))
                        .foregroundStyle(.white.opacity(0.46))
                    Text("Momentálne nič nehrá")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(.white.opacity(0.88))
                    if let centered = viewModel.centeredAlbum {
                        Button("Prehrať „\(centered.title)“") {
                            viewModel.playAlbum(centered)
                        }
                        .buttonStyle(ClassicGlossyButtonStyle(accent: true, compact: true))
                    }
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 16)
            }
        }
        .padding(14)
        .frame(width: 315)
        .background(
            LiquidGlassBlurView(material: .popover, blendingMode: .behindWindow)
        )
    }
}

/// Minimalist translucent Liquid Glass Cover Flow scrubber along the very bottom edge.
struct ClassicCoverFlowScrollbar: View {
    @Bindable var viewModel: CoverFlowViewModel
    @ViewState private var isDragging = false

    var body: some View {
        let count = viewModel.activeAlbums.count
        if count > 1 {
            GeometryReader { geo in
                let trackWidth = max(120, geo.size.width)
                let thumbWidth = max(44, min(124, trackWidth / CGFloat(max(2, count / 2))))
                let available = max(1, trackWidth - thumbWidth)
                let progress = CGFloat(viewModel.scrollPosition) / CGFloat(count - 1)
                let clampedProgress = max(0, min(1, progress))
                let thumbX = clampedProgress * available

                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(Color.white.opacity(0.10))
                        .overlay(Capsule().strokeBorder(Color.white.opacity(0.16), lineWidth: 0.5))
                        .frame(height: 6)

                    Capsule()
                        .fill(Color.white.opacity(isDragging ? 0.88 : 0.52))
                        .frame(width: thumbWidth, height: 4.5)
                        .offset(x: thumbX)
                }
                .frame(height: 16)
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { value in
                            isDragging = true
                            let normalized = (value.location.x - thumbWidth / 2) / available
                            viewModel.scrub(to: Double(normalized))
                        }
                        .onEnded { _ in
                            isDragging = false
                            viewModel.snapToNearestAlbum()
                        }
                )
            }
            .frame(maxWidth: 400, maxHeight: 16)
            .padding(.horizontal, 24)
        }
    }
}
