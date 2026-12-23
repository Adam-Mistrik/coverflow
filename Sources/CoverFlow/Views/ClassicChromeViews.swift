import AppKit
import SwiftUI

/// Clean rounded Apple Liquid Glass button style for empty states, popovers, and toasts.
struct ClassicGlossyButtonStyle: ButtonStyle {
    var accent: Bool = false
    var compact: Bool = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: compact ? 12 : 13, weight: .semibold))
            .foregroundStyle(accent ? Color.black : Color.white.opacity(configuration.isPressed ? 0.72 : 1.0))
            .padding(.horizontal, compact ? 14 : 18)
            .padding(.vertical, compact ? 6.5 : 8.5)
            .background {
                if accent {
                    Capsule().fill(Color.white.opacity(configuration.isPressed ? 0.82 : 0.96))
                }
            }
            .modifier(ConditionalGlassCapsuleModifier(enabled: !accent, interactive: true))
            .scaleEffect(configuration.isPressed ? 0.96 : 1.0)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

private struct ConditionalGlassCapsuleModifier: ViewModifier {
    let enabled: Bool
    let interactive: Bool

    func body(content: Content) -> some View {
        if enabled {
            content.appleLiquidGlass(in: Capsule(), clear: false, interactive: interactive)
        } else {
            content
        }
    }
}

/// Pure frameless minimalist icon button: bold crisp white symbol floating directly on black,
/// subtle round active dot underneath, zero borders and zero boxes.
struct MinimalWhiteIconButton: View {
    let systemName: String
    var hitSize: CGFloat = 36
    var iconSize: CGFloat = 17
    var isPrimary: Bool = false
    var isActive: Bool = false
    var showActiveIndicator: Bool = false
    var helpText: String
    let action: () -> Void

    @ViewState private var isHovering = false

    var body: some View {
        Button(action: action) {
            ZStack {
                Image(systemName: systemName)
                    .font(.system(size: iconSize, weight: isPrimary ? .bold : .semibold))
                    .foregroundStyle(Color.white.opacity(iconOpacity))
                    .shadow(color: .white.opacity(isHovering || isPrimary ? 0.22 : 0.0), radius: isPrimary ? 9 : 5)
                    .offset(x: (isPrimary && systemName == "play.fill") ? 1.5 : 0)

                if showActiveIndicator {
                    Circle()
                        .fill(Color.white)
                        .frame(width: 4.5, height: 4.5)
                        .offset(y: hitSize * 0.44)
                        .opacity(isActive ? 1.0 : 0.0)
                        .animation(.easeInOut(duration: 0.16), value: isActive)
                }
            }
            .frame(width: hitSize, height: hitSize)
            .contentShape(Circle())
            .scaleEffect(isHovering ? 1.10 : 1.0)
            .animation(.spring(response: 0.22, dampingFraction: 0.74), value: isHovering)
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            isHovering = hovering
        }
        .help(helpText)
    }

    private var iconOpacity: Double {
        if isPrimary { return 1.0 }
        if isActive { return 1.0 }
        return isHovering ? 1.0 : 0.84
    }
}

/// Apple Liquid Glass standard rounded capsule scrubber with refractive Liquid Glass circular ball thumb:
/// Uses native macOS `.glassEffect` on the track & optical lens ball (graceful blur fallback on macOS 14–15).
struct MinimalWhiteScrubber: View {
    var value: Double
    var range: ClosedRange<Double>
    var restingHeight: CGFloat = 5
    var activeHeight: CGFloat = 7
    var knobSize: CGFloat = 13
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
            let activeKnob = isDragging ? knobSize + 5 : (isHovering ? knobSize + 2 : knobSize)
            let usable = max(1, width - knobSize)
            let centerX = knobSize / 2 + normalized * usable

            ZStack(alignment: .leading) {
                // Native Liquid Glass translucent track channel
                Capsule()
                    .fill(Color.white.opacity(expanded ? 0.18 : 0.12))
                    .frame(height: barHeight)
                    .appleLiquidGlass(in: Capsule(), clear: true, interactive: false)

                // Pure white luminous progress fill
                Capsule()
                    .fill(Color.white.opacity(expanded ? 0.98 : 0.90))
                    .frame(width: disabled ? 0 : max(barHeight, centerX), height: barHeight)

                // Authentic Apple Liquid Glass circular ball thumb (refractive clear droplet when dragging!)
                if !disabled {
                    Circle()
                        .fill(Color.white.opacity(isDragging ? 0.28 : 0.88))
                        .frame(width: activeKnob, height: activeKnob)
                        .appleLiquidGlass(in: Circle(), clear: true, interactive: true)
                        .shadow(color: .black.opacity(0.32), radius: isDragging ? 8 : 4, y: 2)
                        .offset(x: max(0, min(width - activeKnob, centerX - activeKnob / 2)))
                }
            }
            .frame(height: 24)
            .contentShape(Rectangle())
            .animation(.spring(response: 0.24, dampingFraction: 0.78), value: expanded)
            .animation(.spring(response: 0.20, dampingFraction: 0.76), value: isDragging)
            .onHover { hovering in
                isHovering = hovering
            }
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { drag in
                        guard !disabled else { return }
                        isDragging = true
                        let ratio = max(0, min(1, (drag.location.x - knobSize / 2) / usable))
                        onDragChanged(range.lowerBound + ratio * span)
                    }
                    .onEnded { drag in
                        guard !disabled else { return }
                        let ratio = max(0, min(1, (drag.location.x - knobSize / 2) / usable))
                        isDragging = false
                        onDragEnded(range.lowerBound + ratio * span)
                    }
            )
        }
        .frame(height: 24)
    }
}

/// Isolated playback timeline scrubber observing ONLY `PlaybackProgress`.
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

        HStack(spacing: 11) {
            Text(TimeFormatter.format(shownTime))
                .font(.system(size: 11, weight: .semibold).monospacedDigit())
                .foregroundStyle(Color.white.opacity(hasTrack ? 0.94 : 0.34))
                .frame(width: 38, alignment: .trailing)

            MinimalWhiteScrubber(
                value: shownTime,
                range: 0...totalDur,
                restingHeight: 4,
                activeHeight: 6,
                knobSize: 11,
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
                .font(.system(size: 11, weight: .semibold).monospacedDigit())
                .foregroundStyle(Color.white.opacity(hasTrack ? 0.94 : 0.34))
                .frame(width: 42, alignment: .leading)
        }
    }
}

/// Mathematically dead-center, frameless pure-white top HUD with sleek rounded controls.
struct UnifiedTopHUDView: View {
    @Bindable var viewModel: CoverFlowViewModel
    var isSearchFocused: FocusState<Bool>.Binding

    @ViewState private var isSearchExpanded = false

    private var showSearchField: Bool {
        isSearchExpanded || !viewModel.searchQuery.isEmpty || isSearchFocused.wrappedValue
    }

    var body: some View {
        ZStack(alignment: .center) {
            // LAYER 1: Left & Right controls
            HStack(alignment: .center) {
                HStack(spacing: 12) {
                    // Always keep Hide button available (in both CoverFlow AND Focus View)
                    MinimalWhiteIconButton(
                        systemName: "chevron.up",
                        hitSize: 28,
                        iconSize: 13,
                        helpText: "Skryť ovládanie (H)"
                    ) {
                        viewModel.toggleHUDVisibility()
                    }

                    if viewModel.focusedAlbum != nil {
                        Button {
                            viewModel.closeAlbumFocus()
                        } label: {
                            HStack(spacing: 5) {
                                Image(systemName: "chevron.left")
                                    .font(.system(size: 12, weight: .bold))
                                Text("CoverFlow")
                                    .font(.system(size: 12.5, weight: .semibold))
                            }
                            .foregroundStyle(.white)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                            .appleLiquidGlass(in: Capsule(), clear: false, interactive: true)
                        }
                        .buttonStyle(.plain)
                        .help("Späť do Cover Flow (Esc)")
                    } else {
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
                                    viewModel.isAmbientGlowEnabled ? "Ambientné pozadie: Zapnuté" : "Ambientné pozadie: Čistá čierna",
                                    systemImage: "sparkles.rectangle.stack"
                                )
                            }
                        } label: {
                            HStack(spacing: 5) {
                                Image(systemName: viewModel.selectedSource.systemImage)
                                    .font(.system(size: 11.5, weight: .semibold))
                                Text(viewModel.selectedSource.rawValue)
                                    .font(.system(size: 12.5, weight: .semibold))
                                    .lineLimit(1)
                                Image(systemName: "chevron.down")
                                    .font(.system(size: 8.5, weight: .bold))
                                    .opacity(0.75)
                            }
                            .foregroundStyle(.white)
                        }
                        .menuStyle(.borderlessButton)
                        .fixedSize()
                    }

                    HStack(spacing: 7) {
                        Button {
                            viewModel.volume = viewModel.volume > 0.01 ? 0 : 0.8
                        } label: {
                            Image(systemName: volumeIconName)
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundStyle(.white)
                                .frame(width: 17)
                        }
                        .buttonStyle(.plain)
                        .help("Stlmiť / Zapnúť zvuk (M)")

                        MinimalWhiteScrubber(
                            value: viewModel.volume,
                            range: 0...1,
                            restingHeight: 3.5,
                            activeHeight: 5.5,
                            knobSize: 9.5,
                            onDragChanged: { val in viewModel.volume = val },
                            onDragEnded: { val in viewModel.volume = val }
                        )
                        .frame(width: 66)
                    }
                }

                Spacer(minLength: 0)

                HStack(spacing: 10) {
                    if viewModel.focusedAlbum == nil {
                        MinimalWhiteIconButton(
                            systemName: "opticaldisc",
                            hitSize: 32,
                            iconSize: 16.5,
                            isActive: viewModel.vinylAlbumID != nil,
                            showActiveIndicator: true,
                            helpText: "Vytiahnuť / zasunúť vinyl (V)"
                        ) {
                            viewModel.toggleVinylCenteredAlbum()
                        }

                        MinimalWhiteIconButton(
                            systemName: "quote.bubble",
                            hitSize: 32,
                            iconSize: 16,
                            isActive: viewModel.showLyricsPanel,
                            showActiveIndicator: true,
                            helpText: "Text piesne (L)"
                        ) {
                            viewModel.toggleLyricsPanel()
                        }
                    }

                    ZStack(alignment: .topTrailing) {
                        MinimalWhiteIconButton(
                            systemName: "music.note.list",
                            hitSize: 32,
                            iconSize: 16,
                            isActive: viewModel.showNowPlayingSheet,
                            showActiveIndicator: true,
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
                            .offset(x: -4, y: 5)
                            .opacity(viewModel.isPlaying ? 1.0 : 0.0)
                            .animation(.easeInOut(duration: 0.22), value: viewModel.isPlaying)
                            .allowsHitTesting(false)
                    }
                    .popover(isPresented: $viewModel.showNowPlayingSheet, arrowEdge: .bottom) {
                        NowPlayingPopoverView(viewModel: viewModel)
                    }

                    if viewModel.focusedAlbum == nil {
                        HStack(spacing: 6) {
                            Button {
                                withAnimation(.spring(response: 0.28, dampingFraction: 0.84)) {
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
                                    .font(.system(size: 15, weight: .semibold))
                                    .foregroundStyle(.white)
                                    .frame(width: 28, height: 28)
                            }
                            .buttonStyle(.plain)
                            .help("Hľadať album, interpreta alebo skladbu (⌘F)")

                            if showSearchField {
                                TextField("Hľadať…", text: $viewModel.searchQuery)
                                    .textFieldStyle(.plain)
                                    .font(.system(size: 12.5, weight: .medium))
                                    .foregroundStyle(.white)
                                    .focused(isSearchFocused)
                                    .frame(width: 120)
                                    .transition(.opacity)

                                if !viewModel.searchQuery.isEmpty {
                                    Button {
                                        viewModel.searchQuery = ""
                                    } label: {
                                        Image(systemName: "xmark.circle.fill")
                                            .font(.system(size: 12.5))
                                            .foregroundStyle(.white.opacity(0.75))
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                        .padding(.horizontal, showSearchField ? 10 : 0)
                        .padding(.vertical, 3)
                        .modifier(ConditionalGlassCapsuleModifier(enabled: showSearchField, interactive: true))
                        .animation(.spring(response: 0.28, dampingFraction: 0.84), value: showSearchField)
                    }
                }
            }
            .padding(.leading, 82)
            .padding(.trailing, 22)

            // LAYER 2: EXACT HORIZONTAL CENTER PLAYBACK CONTROLS & SCRUBBER
            VStack(spacing: 3) {
                HStack(spacing: 22) {
                    MinimalWhiteIconButton(
                        systemName: "shuffle",
                        hitSize: 30,
                        iconSize: 13.5,
                        isActive: viewModel.isShuffled,
                        showActiveIndicator: true,
                        helpText: "Náhodné poradie (S)"
                    ) {
                        viewModel.isShuffled.toggle()
                    }
                    .opacity(viewModel.isShuffled ? 1.0 : 0.52)

                    MinimalWhiteIconButton(
                        systemName: "backward.fill",
                        hitSize: 38,
                        iconSize: 19,
                        helpText: "Predchádzajúca skladba (⌘←)"
                    ) {
                        viewModel.previousTrack()
                    }

                    MinimalWhiteIconButton(
                        systemName: viewModel.isPlaying ? "pause.fill" : "play.fill",
                        hitSize: 44,
                        iconSize: 27,
                        isPrimary: true,
                        helpText: "Prehrať / Pozastaviť (Medzerník)"
                    ) {
                        viewModel.togglePlayPause()
                    }

                    MinimalWhiteIconButton(
                        systemName: "forward.fill",
                        hitSize: 38,
                        iconSize: 19,
                        helpText: "Ďalšia skladba (⌘→)"
                    ) {
                        viewModel.nextTrack()
                    }

                    MinimalWhiteIconButton(
                        systemName: viewModel.repeatMode.systemImage,
                        hitSize: 30,
                        iconSize: 13.5,
                        isActive: viewModel.repeatMode != .off,
                        showActiveIndicator: true,
                        helpText: "Opakovanie (R)"
                    ) {
                        viewModel.cycleRepeatMode()
                    }
                    .opacity(viewModel.repeatMode != .off ? 1.0 : 0.52)
                }

                Group {
                    if let track = viewModel.currentTrack {
                        HStack(spacing: 6) {
                            Text(track.title)
                                .font(.system(size: 12, weight: .bold))
                                .foregroundStyle(.white)
                                .lineLimit(1)
                            Text("—")
                                .font(.system(size: 11.5))
                                .foregroundStyle(.white.opacity(0.45))
                            Text(track.artist)
                                .font(.system(size: 12, weight: .medium))
                                .foregroundStyle(.white.opacity(0.75))
                                .lineLimit(1)
                            if let quality = track.audioQuality, quality.tier.isLosslessOrBetter {
                                AudioQualityBadgeView(quality: quality, compact: true)
                            }
                        }
                    } else {
                        Text(viewModel.centeredAlbum?.title ?? "CoverFlow")
                            .font(.system(size: 11.5, weight: .medium))
                            .foregroundStyle(.white.opacity(0.42))
                            .lineLimit(1)
                    }
                }
                .frame(height: 18)

                PlaybackTimelineScrubberView(
                    progress: viewModel.progress,
                    hasTrack: viewModel.currentTrack != nil,
                    onSeek: { seconds in
                        viewModel.seek(to: seconds)
                    }
                )
            }
            .frame(width: 390)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 12)
        .padding(.bottom, 6)
    }

    private var volumeIconName: String {
        if viewModel.volume < 0.01 { return "speaker.slash.fill" }
        if viewModel.volume < 0.45 { return "speaker.wave.1.fill" }
        return "speaker.wave.2.fill"
    }
}

/// Rounded minimalist reveal pill when the top HUD is hidden.
struct HiddenHUDRevealPill: View {
    let onShow: () -> Void
    @ViewState private var isHovering = false

    var body: some View {
        Button(action: onShow) {
            HStack(spacing: 5) {
                Image(systemName: "chevron.down")
                    .font(.system(size: 11, weight: .bold))
                Text("Zobraziť")
                    .font(.system(size: 12, weight: .semibold))
            }
            .foregroundStyle(.white.opacity(isHovering ? 1.0 : 0.84))
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .appleLiquidGlass(in: Capsule(), clear: false, interactive: true)
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            isHovering = hovering
        }
        .help("Zobraziť ovládanie (H)")
    }
}

/// Deep true-black rounded Now Playing popover.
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

                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 5) {
                            Text(track.title)
                                .font(.system(size: 13.5, weight: .bold))
                                .foregroundStyle(.white)
                                .lineLimit(1)
                            if track.isExplicit {
                                ExplicitBadgeView()
                            }
                        }
                        Text(track.artist)
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(.white.opacity(0.75))
                            .lineLimit(1)
                        Text(track.albumTitle)
                            .font(.system(size: 11.5))
                            .foregroundStyle(.white.opacity(0.50))
                            .lineLimit(1)
                        if let quality = track.audioQuality {
                            AudioQualityBadgeView(quality: quality, compact: true)
                                .padding(.top, 2)
                        }
                    }
                    Spacer(minLength: 4)
                }

                HStack(spacing: 8) {
                    Button {
                        if let playingAlbum = viewModel.currentPlayingAlbum {
                            viewModel.openAlbumFocus(playingAlbum)
                        } else {
                            viewModel.jumpToNowPlayingAlbum()
                        }
                        viewModel.showNowPlayingSheet = false
                    } label: {
                        Label("Otvoriť album + text", systemImage: "rectangle.split.2x1")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(ClassicGlossyButtonStyle(accent: true, compact: true))

                    Button {
                        viewModel.jumpToNowPlayingAlbum()
                        viewModel.showNowPlayingSheet = false
                    } label: {
                        Label("CoverFlow", systemImage: "square.stack.3d.forward.dottedline")
                    }
                    .buttonStyle(ClassicGlossyButtonStyle(compact: true))
                }

                if let album = viewModel.currentPlayingAlbum, !album.tracks.isEmpty {
                    Rectangle().fill(Color.white.opacity(0.10)).frame(height: 0.6)
                    Text("Skladby v albume")
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.50))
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
                                            .font(.system(size: 11).monospacedDigit())
                                            .foregroundStyle(active ? .white : .white.opacity(0.45))
                                            .frame(width: 20, alignment: .trailing)
                                        Text(item.title)
                                            .font(.system(size: 12.5, weight: active ? .bold : .regular))
                                            .foregroundStyle(active ? .white : .white.opacity(0.86))
                                            .lineLimit(1)
                                        Spacer()
                                        Text(item.formattedDuration)
                                            .font(.system(size: 11).monospacedDigit())
                                            .foregroundStyle(.white.opacity(0.50))
                                    }
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 5.5)
                                    .background(
                                        RoundedRectangle(cornerRadius: 8, style: .continuous)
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
                        .foregroundStyle(.white.opacity(0.50))
                    Text("Momentálne nič nehrá")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(.white)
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
        .frame(width: 325)
        .background(Color.black)
    }
}

/// Sleek rounded capsule pure-white Cover Flow scrollbar along the bottom edge.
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
                        .fill(Color.white.opacity(0.12))
                        .frame(height: 6)
                        .appleLiquidGlass(in: Capsule(), clear: true, interactive: false)

                    Capsule()
                        .fill(Color.white.opacity(isDragging ? 0.45 : 0.78))
                        .frame(width: thumbWidth, height: isDragging ? 9 : 6.5)
                        .appleLiquidGlass(in: Capsule(), clear: true, interactive: true)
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
