import SwiftUI

/// Classic dark glossy beveled button style inspired by iPad Music Flow & iOS 6.
struct ClassicGlossyButtonStyle: ButtonStyle {
    var accent: Bool = false
    var compact: Bool = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: compact ? 11 : 12, weight: .semibold))
            .foregroundStyle(.white.opacity(configuration.isPressed ? 0.78 : 0.96))
            .padding(.horizontal, compact ? 10 : 13)
            .padding(.vertical, compact ? 4.5 : 6)
            .background(
                ZStack {
                    RoundedRectangle(cornerRadius: 5.5)
                        .fill(
                            LinearGradient(
                                colors: accent
                                    ? [Color(red: 0.24, green: 0.56, blue: 0.98), Color(red: 0.11, green: 0.35, blue: 0.78)]
                                    : [Color(white: 0.28), Color(white: 0.14), Color(white: 0.11)],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                    VStack(spacing: 0) {
                        RoundedRectangle(cornerRadius: 4.5)
                            .fill(Color.white.opacity(configuration.isPressed ? 0.04 : 0.14))
                            .frame(height: compact ? 10 : 12)
                        Spacer(minLength: 0)
                    }
                    .clipShape(RoundedRectangle(cornerRadius: 5.5))

                    RoundedRectangle(cornerRadius: 5.5)
                        .strokeBorder(Color.white.opacity(accent ? 0.36 : 0.22), lineWidth: 0.75)
                }
            )
            .shadow(color: .black.opacity(0.55), radius: 2.5, y: 1)
            .scaleEffect(configuration.isPressed ? 0.97 : 1.0)
    }
}

/// Custom classic glossy slider with recessed track, bright active fill, and gleaming metallic circular thumb
/// (matching the iconic volume & timeline scrubbers in iPad Music Flow).
struct ClassicGlossySlider: View {
    @Binding var value: Double
    var range: ClosedRange<Double>
    var fillColors: [Color]
    var knobSize: CGFloat = 13
    var trackHeight: CGFloat = 6
    var disabled: Bool = false
    var onEditingChanged: ((Bool) -> Void)? = nil

    @ViewState private var isDragging = false

    var body: some View {
        GeometryReader { geo in
            let width = max(24, geo.size.width)
            let span = max(0.0001, range.upperBound - range.lowerBound)
            let normalized = max(0, min(1, (value - range.lowerBound) / span))
            let usable = max(1, width - knobSize)
            let knobCenterX = knobSize / 2 + normalized * usable

            ZStack(alignment: .leading) {
                // Recessed dark glossy groove
                Capsule()
                    .fill(
                        LinearGradient(
                            colors: [Color(white: 0.06), Color(white: 0.18)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .overlay(
                        Capsule()
                            .strokeBorder(Color.white.opacity(0.20), lineWidth: 0.7)
                    )
                    .frame(height: trackHeight)

                // Illuminated progress fill
                Capsule()
                    .fill(
                        LinearGradient(
                            colors: fillColors,
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .frame(width: max(trackHeight, knobCenterX), height: trackHeight - 1)

                // Metallic silver glossy thumb knob
                Circle()
                    .fill(
                        RadialGradient(
                            colors: [Color.white, Color(white: 0.80), Color(white: 0.56)],
                            center: UnitPoint(x: 0.35, y: 0.3),
                            startRadius: 1,
                            endRadius: knobSize * 0.7
                        )
                    )
                    .overlay(Circle().strokeBorder(Color.black.opacity(0.45), lineWidth: 0.6))
                    .shadow(color: .black.opacity(0.65), radius: 2, y: 1)
                    .frame(width: isDragging ? knobSize + 2 : knobSize, height: isDragging ? knobSize + 2 : knobSize)
                    .offset(x: max(0, min(usable, knobCenterX - knobSize / 2)))
                    .opacity(disabled ? 0.35 : 1.0)
            }
            .frame(height: max(knobSize + 4, 18))
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { drag in
                        guard !disabled else { return }
                        if !isDragging {
                            isDragging = true
                            onEditingChanged?(true)
                        }
                        let ratio = max(0, min(1, (drag.location.x - knobSize / 2) / usable))
                        value = range.lowerBound + ratio * span
                    }
                    .onEnded { _ in
                        guard !disabled else { return }
                        isDragging = false
                        onEditingChanged?(false)
                    }
            )
        }
        .frame(height: max(knobSize + 4, 18))
    }
}

/// Unified collapsible top HUD bar directly inspired by Music Flow for iPad:
/// [Traffic Lights] [Hide] [Volume] [Source]  |  [Prev Play/Pause Next + Time Scrubber]  |  [Now Playing] [Search]
struct UnifiedTopHUDView: View {
    @Bindable var viewModel: CoverFlowViewModel
    var isSearchFocused: FocusState<Bool>.Binding

    @ViewState private var isScrubbingTime = false
    @ViewState private var scrubPreviewTime: TimeInterval = 0

    var body: some View {
        let displayTime = isScrubbingTime ? scrubPreviewTime : viewModel.currentTime
        let totalDur = max(viewModel.duration, 1)
        let remaining = max(0, totalDur - displayTime)

        HStack(spacing: 12) {
            // Left cluster: Hide + Volume + Library Source menu
            HStack(spacing: 10) {
                Button("Skryť") {
                    viewModel.toggleHUDVisibility()
                }
                .buttonStyle(ClassicGlossyButtonStyle(compact: true))
                .help("Skryť hornú lištu (H)")

                // Classic blue-filled Volume slider
                HStack(spacing: 6) {
                    Button {
                        viewModel.volume = viewModel.volume > 0.01 ? 0 : 0.8
                    } label: {
                        Image(systemName: viewModel.volume < 0.01 ? "speaker.slash.fill" : "speaker.wave.2.fill")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(.white.opacity(0.86))
                            .frame(width: 16)
                    }
                    .buttonStyle(.plain)

                    ClassicGlossySlider(
                        value: $viewModel.volume,
                        range: 0...1,
                        fillColors: [Color(red: 0.42, green: 0.74, blue: 1.0), Color(red: 0.16, green: 0.46, blue: 0.92)],
                        knobSize: 12,
                        trackHeight: 5.5
                    )
                    .frame(width: 82)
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
                            .font(.system(size: 10.5, weight: .semibold))
                        Text(viewModel.selectedSource.rawValue)
                            .font(.system(size: 11, weight: .semibold))
                            .lineLimit(1)
                        Image(systemName: "chevron.down")
                            .font(.system(size: 8.5, weight: .bold))
                            .opacity(0.75)
                    }
                }
                .menuStyle(.borderlessButton)
                .fixedSize()
                .padding(.horizontal, 9)
                .padding(.vertical, 4.5)
                .background(
                    RoundedRectangle(cornerRadius: 5.5)
                        .fill(
                            LinearGradient(
                                colors: [Color(white: 0.25), Color(white: 0.13)],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                        .overlay(RoundedRectangle(cornerRadius: 5.5).strokeBorder(Color.white.opacity(0.20), lineWidth: 0.7))
                )
                .foregroundStyle(.white)
            }

            Spacer(minLength: 8)

            // Center cluster: Iconic 2-row transport buttons + glossy timeline scrubber
            VStack(spacing: 3) {
                HStack(spacing: 18) {
                    Button {
                        viewModel.isShuffled.toggle()
                    } label: {
                        Image(systemName: "shuffle")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(viewModel.isShuffled ? Color(red: 0.42, green: 0.76, blue: 1.0) : Color.white.opacity(0.45))
                    }
                    .buttonStyle(.plain)
                    .help("Náhodné poradie")

                    Button {
                        viewModel.previousTrack()
                    } label: {
                        Image(systemName: "backward.end.fill")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundStyle(.white.opacity(0.92))
                    }
                    .buttonStyle(.plain)
                    .help("Predchádzajúca skladba (⌘←)")

                    Button {
                        viewModel.togglePlayPause()
                    } label: {
                        Image(systemName: viewModel.isPlaying ? "pause.fill" : "play.fill")
                            .font(.system(size: 16, weight: .bold))
                            .foregroundStyle(.white)
                            .frame(width: 22, height: 18)
                    }
                    .buttonStyle(.plain)
                    .help("Prehrať / Pozastaviť (Medzerník)")

                    Button {
                        viewModel.nextTrack()
                    } label: {
                        Image(systemName: "forward.end.fill")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundStyle(.white.opacity(0.92))
                    }
                    .buttonStyle(.plain)
                    .help("Ďalšia skladba (⌘→)")

                    Button {
                        viewModel.cycleRepeatMode()
                    } label: {
                        Image(systemName: viewModel.repeatMode.systemImage)
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(viewModel.repeatMode != .off ? Color(red: 0.42, green: 0.76, blue: 1.0) : Color.white.opacity(0.45))
                    }
                    .buttonStyle(.plain)
                    .help("Opakovanie")
                }

                HStack(spacing: 8) {
                    Text(TimeFormatter.format(displayTime))
                        .font(.system(size: 10, weight: .semibold).monospacedDigit())
                        .foregroundStyle(.white.opacity(0.78))
                        .frame(width: 36, alignment: .trailing)

                    ClassicGlossySlider(
                        value: Binding(
                            get: { isScrubbingTime ? scrubPreviewTime : viewModel.currentTime },
                            set: { newVal in
                                scrubPreviewTime = newVal
                                if !isScrubbingTime {
                                    viewModel.seek(to: newVal)
                                }
                            }
                        ),
                        range: 0...totalDur,
                        fillColors: [Color.white.opacity(0.92), Color(white: 0.68)],
                        knobSize: 12,
                        trackHeight: 5,
                        disabled: viewModel.currentTrack == nil,
                        onEditingChanged: { editing in
                            isScrubbingTime = editing
                            if !editing {
                                viewModel.seek(to: scrubPreviewTime)
                            }
                        }
                    )
                    .frame(minWidth: 160, maxWidth: 270)

                    Text("-\(TimeFormatter.format(remaining))")
                        .font(.system(size: 10, weight: .semibold).monospacedDigit())
                        .foregroundStyle(.white.opacity(0.78))
                        .frame(width: 40, alignment: .leading)
                }
            }
            .frame(maxWidth: 365)

            Spacer(minLength: 8)

            // Right cluster: Now Playing button + Classic rounded Search bar
            HStack(spacing: 9) {
                Button {
                    if viewModel.currentTrack == nil {
                        viewModel.jumpToNowPlayingAlbum()
                    }
                    viewModel.showNowPlayingSheet.toggle()
                } label: {
                    HStack(spacing: 5) {
                        if viewModel.isPlaying {
                            Circle()
                                .fill(Color(red: 0.35, green: 0.75, blue: 1.0))
                                .frame(width: 6, height: 6)
                        }
                        Text("Now Playing")
                            .lineLimit(1)
                    }
                }
                .buttonStyle(ClassicGlossyButtonStyle(accent: viewModel.showNowPlayingSheet, compact: true))
                .help("Zobraziť práve prehrávanú skladbu a frontu")
                .popover(isPresented: $viewModel.showNowPlayingSheet, arrowEdge: .bottom) {
                    NowPlayingPopoverView(viewModel: viewModel)
                }

                // Classic glossy white/silver rounded Search field (as in iPad Music Flow)
                HStack(spacing: 5) {
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(Color(white: 0.42))

                    TextField("Search", text: $viewModel.searchQuery)
                        .textFieldStyle(.plain)
                        .font(.system(size: 12))
                        .foregroundStyle(Color(white: 0.12))
                        .focused(isSearchFocused)
                        .frame(width: 125)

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
                .padding(.horizontal, 9)
                .padding(.vertical, 4)
                .background(
                    Capsule()
                        .fill(
                            LinearGradient(
                                colors: [Color(white: 0.94), Color(white: 0.84)],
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
        .padding(.top, 7)
        .padding(.bottom, 7)
        .background(
            ZStack {
                LinearGradient(
                    colors: [
                        Color(white: 0.17).opacity(0.92),
                        Color(white: 0.08).opacity(0.94),
                        Color(white: 0.04).opacity(0.96)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
                // Glossy top specular line
                VStack(spacing: 0) {
                    Rectangle()
                        .fill(Color.white.opacity(0.14))
                        .frame(height: 0.8)
                    Spacer()
                    Rectangle()
                        .fill(Color.white.opacity(0.12))
                        .frame(height: 0.8)
                }
            }
        )
        .shadow(color: .black.opacity(0.55), radius: 10, y: 4)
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
                    .font(.system(size: 11, weight: .semibold))
            }
            .foregroundStyle(.white.opacity(isHovering ? 0.96 : 0.72))
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(
                Capsule()
                    .fill(Color.black.opacity(isHovering ? 0.74 : 0.42))
                    .overlay(Capsule().strokeBorder(Color.white.opacity(isHovering ? 0.30 : 0.14), lineWidth: 0.8))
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
                        viewModel.jumpToNowPlayingAlbum()
                        viewModel.showNowPlayingSheet = false
                        viewModel.toggleFlipCenteredAlbum()
                    } label: {
                        Label("Zoznam skladieb", systemImage: "list.bullet")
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
        .frame(width: 310)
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
