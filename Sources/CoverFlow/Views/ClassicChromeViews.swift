import SwiftUI

/// Classic dark glossy beveled button style inspired by iPad Music Flow & modern Apple glass.
struct ClassicGlossyButtonStyle: ButtonStyle {
    var accent: Bool = false
    var compact: Bool = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: compact ? 11.5 : 12.5, weight: .semibold))
            .foregroundStyle(.white.opacity(configuration.isPressed ? 0.78 : 0.96))
            .padding(.horizontal, compact ? 11 : 14)
            .padding(.vertical, compact ? 5.5 : 6.5)
            .background(
                ZStack {
                    RoundedRectangle(cornerRadius: 7)
                        .fill(
                            LinearGradient(
                                colors: accent
                                    ? [Color(red: 0.26, green: 0.58, blue: 1.0), Color(red: 0.12, green: 0.36, blue: 0.80)]
                                    : [Color(white: 0.26), Color(white: 0.14), Color(white: 0.10)],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                    VStack(spacing: 0) {
                        RoundedRectangle(cornerRadius: 6)
                            .fill(Color.white.opacity(configuration.isPressed ? 0.04 : 0.14))
                            .frame(height: compact ? 11 : 13)
                        Spacer(minLength: 0)
                    }
                    .clipShape(RoundedRectangle(cornerRadius: 7))

                    RoundedRectangle(cornerRadius: 7)
                        .strokeBorder(Color.white.opacity(accent ? 0.40 : 0.22), lineWidth: 0.8)
                }
            )
            .shadow(color: .black.opacity(0.55), radius: 3, y: 1.5)
            .scaleEffect(configuration.isPressed ? 0.96 : 1.0)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

/// Sculpted circular glass icon button used for the upgraded transport, vinyl & lyrics controls.
struct TransportCircleButton: View {
    let systemName: String
    var diameter: CGFloat = 34
    var iconSize: CGFloat = 15
    var isPrimary: Bool = false
    var isActive: Bool = false
    var helpText: String
    let action: () -> Void

    @ViewState private var isHovering = false

    var body: some View {
        Button(action: action) {
            ZStack {
                Circle()
                    .fill(backgroundGradient)
                    .overlay(
                        Circle()
                            .strokeBorder(borderColor, lineWidth: isPrimary ? 1.1 : 0.8)
                    )
                    .shadow(color: shadowColor, radius: isPrimary ? 8 : 3, y: isPrimary ? 3 : 1)

                Image(systemName: systemName)
                    .font(.system(size: iconSize, weight: isPrimary ? .bold : .semibold))
                    .foregroundStyle(foregroundColor)
                    .offset(x: (isPrimary && systemName == "play.fill") ? 1.5 : 0)
            }
            .frame(width: diameter, height: diameter)
            .scaleEffect(isHovering ? 1.06 : 1.0)
            .animation(.easeOut(duration: 0.14), value: isHovering)
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            isHovering = hovering
        }
        .help(helpText)
    }

    private var backgroundGradient: LinearGradient {
        if isPrimary {
            return LinearGradient(
                colors: isHovering
                    ? [Color.white, Color(white: 0.86)]
                    : [Color(white: 0.96), Color(white: 0.78)],
                startPoint: .top,
                endPoint: .bottom
            )
        }
        if isActive {
            return LinearGradient(
                colors: [Color(red: 0.28, green: 0.62, blue: 1.0).opacity(0.45), Color(red: 0.14, green: 0.36, blue: 0.78).opacity(0.45)],
                startPoint: .top,
                endPoint: .bottom
            )
        }
        return LinearGradient(
            colors: isHovering
                ? [Color.white.opacity(0.20), Color.white.opacity(0.10)]
                : [Color.white.opacity(0.10), Color.white.opacity(0.04)],
            startPoint: .top,
            endPoint: .bottom
        )
    }

    private var borderColor: Color {
        if isPrimary { return Color.white.opacity(0.75) }
        if isActive { return Color(red: 0.45, green: 0.78, blue: 1.0).opacity(0.65) }
        return Color.white.opacity(isHovering ? 0.32 : 0.14)
    }

    private var foregroundColor: Color {
        if isPrimary { return Color.black.opacity(0.90) }
        if isActive { return Color(red: 0.56, green: 0.84, blue: 1.0) }
        return Color.white.opacity(isHovering ? 1.0 : 0.88)
    }

    private var shadowColor: Color {
        isPrimary ? Color.white.opacity(0.18) : Color.black.opacity(0.40)
    }
}

/// Tactile interactive glossy slider with instant click-to-seek, smooth drag-to-seek,
/// hover expansion, glowing fill, and metallic thumb knob.
struct InteractiveGlassSlider: View {
    var value: Double
    var range: ClosedRange<Double>
    var fillColors: [Color]
    var trackHeight: CGFloat = 7
    var activeTrackHeight: CGFloat = 9
    var knobSize: CGFloat = 14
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
            let currentTrackHeight = (isDragging || isHovering) && !disabled ? activeTrackHeight : trackHeight
            let currentKnobSize = isDragging ? knobSize + 3 : (isHovering ? knobSize + 1 : knobSize)
            let usable = max(1, width - knobSize)
            let knobCenterX = knobSize / 2 + normalized * usable

            ZStack(alignment: .leading) {
                // Recessed frosted track groove
                Capsule()
                    .fill(
                        LinearGradient(
                            colors: [Color.black.opacity(0.55), Color.white.opacity(0.14)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .overlay(
                        Capsule()
                            .strokeBorder(Color.white.opacity(isHovering ? 0.28 : 0.16), lineWidth: 0.8)
                    )
                    .frame(height: currentTrackHeight)

                // Luminous progress fill
                Capsule()
                    .fill(
                        LinearGradient(
                            colors: fillColors,
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                    .shadow(color: (fillColors.last ?? .white).opacity(isDragging ? 0.55 : 0.25), radius: 6)
                    .frame(width: max(currentTrackHeight, knobCenterX), height: currentTrackHeight)
                    .opacity(disabled ? 0.35 : 1.0)

                // Gleaming metallic silver thumb knob
                Circle()
                    .fill(
                        RadialGradient(
                            colors: [Color.white, Color(white: 0.86), Color(white: 0.64)],
                            center: UnitPoint(x: 0.35, y: 0.30),
                            startRadius: 1,
                            endRadius: currentKnobSize * 0.72
                        )
                    )
                    .overlay(Circle().strokeBorder(Color.black.opacity(0.35), lineWidth: 0.6))
                    .shadow(color: .black.opacity(0.65), radius: 3, y: 1)
                    .frame(width: currentKnobSize, height: currentKnobSize)
                    .offset(x: max(0, min(width - currentKnobSize, knobCenterX - currentKnobSize / 2)))
                    .opacity(disabled ? 0.30 : 1.0)
            }
            .frame(height: max(knobSize + 8, 22))
            .contentShape(Rectangle())
            .animation(.easeOut(duration: 0.14), value: isHovering)
            .animation(.easeOut(duration: 0.10), value: isDragging)
            .onHover { hovering in
                isHovering = hovering
            }
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { drag in
                        guard !disabled else { return }
                        isDragging = true
                        let ratio = max(0, min(1, (drag.location.x - knobSize / 2) / usable))
                        let target = range.lowerBound + ratio * span
                        onDragChanged(target)
                    }
                    .onEnded { drag in
                        guard !disabled else { return }
                        let ratio = max(0, min(1, (drag.location.x - knobSize / 2) / usable))
                        let target = range.lowerBound + ratio * span
                        isDragging = false
                        onDragEnded(target)
                    }
            )
        }
        .frame(height: max(knobSize + 8, 22))
    }
}

/// Isolated playback timeline scrubber that observes ONLY `PlaybackProgress`.
/// Guarantees smooth scrubbing & live time updates while keeping the 3D Cover Flow at 120fps.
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
                .font(.system(size: 11, weight: .semibold).monospacedDigit())
                .foregroundStyle(.white.opacity(hasTrack ? 0.84 : 0.40))
                .frame(width: 40, alignment: .trailing)

            InteractiveGlassSlider(
                value: shownTime,
                range: 0...totalDur,
                fillColors: [
                    Color.white.opacity(0.95),
                    Color(red: 0.52, green: 0.82, blue: 1.0)
                ],
                trackHeight: 7,
                activeTrackHeight: 9.5,
                knobSize: 15,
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
                .foregroundStyle(.white.opacity(hasTrack ? 0.84 : 0.40))
                .frame(width: 44, alignment: .leading)
        }
    }
}

/// Redesigned unified collapsible top HUD bar:
/// Larger sculpted transport buttons, gorgeous glowing timeline scrubber, vinyl & lyrics buttons,
/// fixed widths so pausing/stopping NEVER shifts layout or stutters animations.
struct UnifiedTopHUDView: View {
    @Bindable var viewModel: CoverFlowViewModel
    var isSearchFocused: FocusState<Bool>.Binding

    var body: some View {
        HStack(spacing: 14) {
            // Left cluster: Hide + Volume + Library Source menu
            HStack(spacing: 10) {
                Button("Skryť") {
                    viewModel.toggleHUDVisibility()
                }
                .buttonStyle(ClassicGlossyButtonStyle(compact: true))
                .help("Skryť hornú lištu (H)")

                // Upgraded blue-illuminated Volume control
                HStack(spacing: 6) {
                    Button {
                        viewModel.volume = viewModel.volume > 0.01 ? 0 : 0.8
                    } label: {
                        Image(systemName: viewModel.volume < 0.01 ? "speaker.slash.fill" : "speaker.wave.2.fill")
                            .font(.system(size: 12.5, weight: .semibold))
                            .foregroundStyle(.white.opacity(0.88))
                            .frame(width: 18)
                    }
                    .buttonStyle(.plain)
                    .help("Stlmiť / Zapnúť zvuk (M)")

                    InteractiveGlassSlider(
                        value: viewModel.volume,
                        range: 0...1,
                        fillColors: [Color(red: 0.25, green: 0.56, blue: 0.98), Color(red: 0.48, green: 0.80, blue: 1.0)],
                        trackHeight: 6.5,
                        activeTrackHeight: 8,
                        knobSize: 13.5,
                        onDragChanged: { val in viewModel.volume = val },
                        onDragEnded: { val in viewModel.volume = val }
                    )
                    .frame(width: 86)
                }

                // Compact Library Source & Settings menu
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
                            .font(.system(size: 11, weight: .semibold))
                        Text(viewModel.selectedSource.rawValue)
                            .font(.system(size: 11.5, weight: .semibold))
                            .lineLimit(1)
                        Image(systemName: "chevron.down")
                            .font(.system(size: 8.5, weight: .bold))
                            .opacity(0.75)
                    }
                }
                .menuStyle(.borderlessButton)
                .fixedSize()
                .padding(.horizontal, 10)
                .padding(.vertical, 5.5)
                .background(
                    RoundedRectangle(cornerRadius: 7)
                        .fill(
                            LinearGradient(
                                colors: [Color(white: 0.25), Color(white: 0.13)],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                        .overlay(RoundedRectangle(cornerRadius: 7).strokeBorder(Color.white.opacity(0.20), lineWidth: 0.75))
                )
                .foregroundStyle(.white)
            }

            Spacer(minLength: 6)

            // Center cluster: Upgraded frosted-glass Playback Control Capsule with larger buttons & wide scrubber
            VStack(spacing: 4) {
                HStack(spacing: 14) {
                    TransportCircleButton(
                        systemName: "shuffle",
                        diameter: 30,
                        iconSize: 12,
                        isActive: viewModel.isShuffled,
                        helpText: "Náhodné poradie (S)"
                    ) {
                        viewModel.isShuffled.toggle()
                    }

                    TransportCircleButton(
                        systemName: "backward.end.fill",
                        diameter: 36,
                        iconSize: 15,
                        helpText: "Predchádzajúca skladba (⌘←)"
                    ) {
                        viewModel.previousTrack()
                    }

                    TransportCircleButton(
                        systemName: viewModel.isPlaying ? "pause.fill" : "play.fill",
                        diameter: 42,
                        iconSize: 18,
                        isPrimary: true,
                        helpText: "Prehrať / Pozastaviť (Medzerník)"
                    ) {
                        viewModel.togglePlayPause()
                    }

                    TransportCircleButton(
                        systemName: "forward.end.fill",
                        diameter: 36,
                        iconSize: 15,
                        helpText: "Ďalšia skladba (⌘→)"
                    ) {
                        viewModel.nextTrack()
                    }

                    TransportCircleButton(
                        systemName: viewModel.repeatMode.systemImage,
                        diameter: 30,
                        iconSize: 12,
                        isActive: viewModel.repeatMode != .off,
                        helpText: "Opakovanie (R)"
                    ) {
                        viewModel.cycleRepeatMode()
                    }
                }

                // Compact now-playing track strip + wide interactive timeline scrubber
                VStack(spacing: 1) {
                    Group {
                        if let track = viewModel.currentTrack {
                            HStack(spacing: 5) {
                                Text(track.title)
                                    .font(.system(size: 11, weight: .semibold))
                                    .foregroundStyle(.white.opacity(0.92))
                                    .lineLimit(1)
                                Text("— \(track.artist)")
                                    .font(.system(size: 11))
                                    .foregroundStyle(.white.opacity(0.56))
                                    .lineLimit(1)
                            }
                        } else {
                            Text("Vyber album a stlač Medzerník alebo klikni na vrch obalu pre vinyl")
                                .font(.system(size: 10.5))
                                .foregroundStyle(.white.opacity(0.42))
                                .lineLimit(1)
                        }
                    }
                    .frame(height: 14)

                    PlaybackTimelineScrubberView(
                        progress: viewModel.progress,
                        hasTrack: viewModel.currentTrack != nil,
                        onSeek: { seconds in
                            viewModel.seek(to: seconds)
                        }
                    )
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 6)
            .frame(minWidth: 340, maxWidth: 460)
            .background(
                RoundedRectangle(cornerRadius: 13)
                    .fill(
                        LinearGradient(
                            colors: [Color.white.opacity(0.08), Color.black.opacity(0.32)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 13)
                            .strokeBorder(Color.white.opacity(0.14), lineWidth: 0.8)
                    )
            )

            Spacer(minLength: 6)

            // Right cluster: Vinyl + Lyrics + Now Playing (fixed width) + Search
            HStack(spacing: 8) {
                TransportCircleButton(
                    systemName: "opticaldisc",
                    diameter: 34,
                    iconSize: 15,
                    isActive: viewModel.vinylAlbumID != nil,
                    helpText: "Vytiahnuť / zasunúť vinyl (V)"
                ) {
                    viewModel.toggleVinylCenteredAlbum()
                }

                TransportCircleButton(
                    systemName: "quote.bubble.fill",
                    diameter: 34,
                    iconSize: 14,
                    isActive: viewModel.showLyricsPanel,
                    helpText: "Text piesne (L)"
                ) {
                    viewModel.toggleLyricsPanel()
                }

                Button {
                    if viewModel.currentTrack == nil {
                        viewModel.jumpToNowPlayingAlbum()
                    }
                    viewModel.showNowPlayingSheet.toggle()
                } label: {
                    HStack(spacing: 5) {
                        // Fixed indicator dot (opacity only -> zero layout shift on pause!)
                        Circle()
                            .fill(Color(red: 0.36, green: 0.76, blue: 1.0))
                            .frame(width: 6, height: 6)
                            .opacity(viewModel.isPlaying ? 1.0 : 0.22)
                            .animation(.easeInOut(duration: 0.2), value: viewModel.isPlaying)
                        Text("Now Playing")
                            .lineLimit(1)
                    }
                }
                .buttonStyle(ClassicGlossyButtonStyle(accent: viewModel.showNowPlayingSheet, compact: true))
                .help("Zobraziť práve prehrávanú skladbu a frontu (N)")
                .popover(isPresented: $viewModel.showNowPlayingSheet, arrowEdge: .bottom) {
                    NowPlayingPopoverView(viewModel: viewModel)
                }

                // Classic rounded Search field
                HStack(spacing: 5) {
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundStyle(Color(white: 0.42))

                    TextField("Search", text: $viewModel.searchQuery)
                        .textFieldStyle(.plain)
                        .font(.system(size: 12))
                        .foregroundStyle(Color(white: 0.12))
                        .focused(isSearchFocused)
                        .frame(width: 112)

                    if !viewModel.searchQuery.isEmpty {
                        Button {
                            viewModel.searchQuery = ""
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .font(.system(size: 12))
                                .foregroundStyle(Color(white: 0.46))
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 5.5)
                .background(
                    Capsule()
                        .fill(
                            LinearGradient(
                                colors: [Color(white: 0.95), Color(white: 0.84)],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                        .overlay(Capsule().strokeBorder(Color.black.opacity(0.45), lineWidth: 0.8))
                )
            }
        }
        .padding(.leading, 80)
        .padding(.trailing, 14)
        .padding(.vertical, 7)
        .background(
            ZStack {
                LinearGradient(
                    colors: [
                        Color(white: 0.15).opacity(0.92),
                        Color(white: 0.08).opacity(0.94),
                        Color(white: 0.04).opacity(0.96)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
                VStack(spacing: 0) {
                    Rectangle().fill(Color.white.opacity(0.14)).frame(height: 0.8)
                    Spacer()
                    Rectangle().fill(Color.white.opacity(0.12)).frame(height: 0.8)
                }
            }
        )
        .shadow(color: .black.opacity(0.55), radius: 12, y: 4)
    }
}

/// Floating "Show" pill displayed cleanly in the corner when the top HUD bar is hidden.
struct HiddenHUDRevealPill: View {
    let onShow: () -> Void
    @ViewState private var isHovering = false

    var body: some View {
        Button {
            onShow()
        } label: {
            HStack(spacing: 5) {
                Image(systemName: "chevron.down")
                    .font(.system(size: 9.5, weight: .bold))
                Text("Zobraziť")
                    .font(.system(size: 11.5, weight: .semibold))
            }
            .foregroundStyle(.white.opacity(isHovering ? 0.96 : 0.74))
            .padding(.horizontal, 11)
            .padding(.vertical, 5.5)
            .background(
                Capsule()
                    .fill(Color.black.opacity(isHovering ? 0.76 : 0.44))
                    .overlay(Capsule().strokeBorder(Color.white.opacity(isHovering ? 0.30 : 0.15), lineWidth: 0.8))
            )
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            isHovering = hovering
        }
        .help("Zobraziť hornú ovládaciu lištu (H)")
    }
}

/// Sleek frosted Now Playing popover opened by the top-right "Now Playing" button.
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
                    .frame(width: 64, height: 64)
                    .clipShape(RoundedRectangle(cornerRadius: 7))
                    .overlay(RoundedRectangle(cornerRadius: 7).strokeBorder(.white.opacity(0.22), lineWidth: 0.7))

                    VStack(alignment: .leading, spacing: 3) {
                        HStack(spacing: 5) {
                            Text(track.title)
                                .font(.system(size: 14, weight: .bold))
                                .foregroundStyle(.white)
                                .lineLimit(1)
                            if track.isExplicit {
                                ExplicitBadgeView()
                            }
                        }
                        Text(track.artist)
                            .font(.system(size: 12.5, weight: .medium))
                            .foregroundStyle(Color(white: 0.74))
                            .lineLimit(1)
                        Text(track.albumTitle)
                            .font(.system(size: 11.5))
                            .foregroundStyle(Color(white: 0.52))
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
                    Divider().background(Color.white.opacity(0.14))
                    Text("Skladby v albume")
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundStyle(Color(white: 0.56))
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
                                            .foregroundStyle(active ? Color(red: 0.45, green: 0.78, blue: 1.0) : Color(white: 0.48))
                                            .frame(width: 18, alignment: .trailing)
                                        Text(item.title)
                                            .font(.system(size: 12, weight: active ? .semibold : .regular))
                                            .foregroundStyle(active ? Color(red: 0.48, green: 0.80, blue: 1.0) : .white.opacity(0.88))
                                            .lineLimit(1)
                                        Spacer()
                                        Text(item.formattedDuration)
                                            .font(.system(size: 10.5).monospacedDigit())
                                            .foregroundStyle(Color(white: 0.50))
                                    }
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 5)
                                    .background(
                                        RoundedRectangle(cornerRadius: 5)
                                            .fill(active ? Color(red: 0.16, green: 0.38, blue: 0.72).opacity(0.35) : Color.clear)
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
                        .font(.system(size: 28, weight: .light))
                        .foregroundStyle(Color(white: 0.50))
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
        .frame(width: 315)
        .background(Color(white: 0.09))
    }
}

/// Minimal classic Cover Flow horizontal scrubber pill along the very bottom edge.
struct ClassicCoverFlowScrollbar: View {
    @Bindable var viewModel: CoverFlowViewModel
    @ViewState private var isDragging = false

    var body: some View {
        let count = viewModel.activeAlbums.count
        if count > 1 {
            GeometryReader { geo in
                let trackWidth = max(120, geo.size.width)
                let thumbWidth = max(46, min(130, trackWidth / CGFloat(max(2, count / 2))))
                let available = max(1, trackWidth - thumbWidth)
                let progress = CGFloat(viewModel.scrollPosition) / CGFloat(count - 1)
                let clampedProgress = max(0, min(1, progress))
                let thumbX = clampedProgress * available

                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(Color.white.opacity(0.10))
                        .overlay(Capsule().strokeBorder(Color.white.opacity(0.16), lineWidth: 0.6))
                        .frame(height: 8)

                    Capsule()
                        .fill(
                            LinearGradient(
                                colors: isDragging
                                    ? [Color.white.opacity(0.85), Color.white.opacity(0.55)]
                                    : [Color.white.opacity(0.62), Color.white.opacity(0.36)],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                        .frame(width: thumbWidth, height: 6)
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
            .frame(maxWidth: 420, maxHeight: 16)
            .padding(.horizontal, 24)
        }
    }
}
