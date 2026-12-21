import SwiftUI

/// Classic iOS 6 / iTunes dark glossy button style.
struct ClassicGlossyButtonStyle: ButtonStyle {
    var accent: Bool = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 12, weight: .semibold))
            .foregroundStyle(.white.opacity(configuration.isPressed ? 0.78 : 0.96))
            .padding(.horizontal, 13)
            .padding(.vertical, 6)
            .background(
                ZStack {
                    RoundedRectangle(cornerRadius: 6)
                        .fill(
                            LinearGradient(
                                colors: accent
                                    ? [Color(red: 0.24, green: 0.56, blue: 0.98), Color(red: 0.11, green: 0.35, blue: 0.78)]
                                    : [Color(white: 0.26), Color(white: 0.14)],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                    // Upper glossy half highlight
                    VStack(spacing: 0) {
                        RoundedRectangle(cornerRadius: 5)
                            .fill(Color.white.opacity(configuration.isPressed ? 0.05 : 0.14))
                            .frame(height: 12)
                        Spacer(minLength: 0)
                    }
                    .clipShape(RoundedRectangle(cornerRadius: 6))

                    RoundedRectangle(cornerRadius: 6)
                        .strokeBorder(Color.white.opacity(accent ? 0.35 : 0.20), lineWidth: 0.8)
                }
            )
            .shadow(color: .black.opacity(0.45), radius: 3, y: 1)
            .scaleEffect(configuration.isPressed ? 0.97 : 1.0)
    }
}

/// Top translucent glossy dark header with library source selector, search bar, and actions.
struct TopToolbarView: View {
    @Bindable var viewModel: CoverFlowViewModel
    var isSearchFocused: FocusState<Bool>.Binding

    var body: some View {
        HStack(spacing: 14) {
            // Classic segmented library source pill
            HStack(spacing: 2) {
                ForEach(LibrarySource.allCases) { source in
                    let selected = (viewModel.selectedSource == source)
                    Button {
                        viewModel.selectedSource = source
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: source.systemImage)
                                .font(.system(size: 11, weight: .semibold))
                            Text(source.rawValue)
                                .font(.system(size: 11.5, weight: selected ? .semibold : .medium))
                        }
                        .foregroundStyle(selected ? .white : Color(white: 0.65))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(
                            Group {
                                if selected {
                                    RoundedRectangle(cornerRadius: 5)
                                        .fill(
                                            LinearGradient(
                                                colors: [Color(white: 0.34), Color(white: 0.20)],
                                                startPoint: .top,
                                                endPoint: .bottom
                                            )
                                        )
                                        .overlay(
                                            RoundedRectangle(cornerRadius: 5)
                                                .strokeBorder(Color.white.opacity(0.24), lineWidth: 0.7)
                                        )
                                }
                            }
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(2.5)
            .background(
                RoundedRectangle(cornerRadius: 7)
                    .fill(Color.white.opacity(0.06))
                    .overlay(RoundedRectangle(cornerRadius: 7).strokeBorder(Color.white.opacity(0.10), lineWidth: 0.7))
            )

            // Context action button (+ Folder or Refresh Apple Music)
            if viewModel.selectedSource == .local {
                Button {
                    viewModel.openLocalFolderPicker()
                } label: {
                    Label("Pridať priečinok", systemImage: "folder.badge.plus")
                }
                .buttonStyle(ClassicGlossyButtonStyle())

                if !viewModel.savedLocalFolders.isEmpty {
                    Button {
                        Task { await viewModel.rescanLocalLibrary() }
                    } label: {
                        Image(systemName: "arrow.clockwise")
                            .font(.system(size: 11, weight: .semibold))
                    }
                    .buttonStyle(ClassicGlossyButtonStyle())
                    .help("Znova preskenovať lokálne priečinky")
                }
            } else if viewModel.selectedSource == .appleMusic {
                Button {
                    Task { await viewModel.refreshAppleMusicLibrary() }
                } label: {
                    Label("Obnoviť knižnicu", systemImage: "arrow.clockwise")
                }
                .buttonStyle(ClassicGlossyButtonStyle())
            }

            Spacer()

            // Classic glossy rounded search pill
            HStack(spacing: 6) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(Color(white: 0.55))

                TextField("Hľadať album, interpreta…", text: $viewModel.searchQuery)
                    .textFieldStyle(.plain)
                    .font(.system(size: 12))
                    .foregroundStyle(.white)
                    .focused(isSearchFocused)
                    .frame(width: 185)

                if !viewModel.searchQuery.isEmpty {
                    Button {
                        viewModel.searchQuery = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 12))
                            .foregroundStyle(Color(white: 0.52))
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(
                Capsule()
                    .fill(Color.white.opacity(0.08))
                    .overlay(Capsule().strokeBorder(Color.white.opacity(0.16), lineWidth: 0.8))
            )
        }
        .padding(.leading, 82)
        .padding(.trailing, 18)
        .padding(.top, 10)
        .padding(.bottom, 10)
        .background(
            LinearGradient(
                colors: [Color(white: 0.13), Color(white: 0.06)],
                startPoint: .top,
                endPoint: .bottom
            )
        )
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(Color.white.opacity(0.10))
                .frame(height: 0.8)
        }
    }
}

/// Iconic classic Mac OS X / iTunes Cover Flow horizontal scrollbar pill.
struct ClassicCoverFlowScrollbar: View {
    @Bindable var viewModel: CoverFlowViewModel
    @ViewState private var isDragging = false

    var body: some View {
        let count = viewModel.activeAlbums.count
        if count > 1 {
            GeometryReader { geo in
                let trackWidth = max(120, geo.size.width)
                let thumbWidth = max(48, min(140, trackWidth / CGFloat(max(2, count / 2))))
                let available = max(1, trackWidth - thumbWidth)
                let progress = CGFloat(viewModel.scrollPosition) / CGFloat(count - 1)
                let clampedProgress = max(0, min(1, progress))
                let thumbX = clampedProgress * available

                ZStack(alignment: .leading) {
                    // Recessed glossy track groove
                    Capsule()
                        .fill(
                            LinearGradient(
                                colors: [Color(white: 0.04), Color(white: 0.12)],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                        .overlay(
                            Capsule()
                                .strokeBorder(Color.white.opacity(0.14), lineWidth: 0.8)
                        )
                        .frame(height: 11)

                    // Classic brushed-silver / graphite capsule thumb
                    Capsule()
                        .fill(
                            LinearGradient(
                                colors: isDragging
                                    ? [Color(white: 0.72), Color(white: 0.48), Color(white: 0.36)]
                                    : [Color(white: 0.54), Color(white: 0.34), Color(white: 0.25)],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                        .overlay(
                            Capsule()
                                .strokeBorder(Color.white.opacity(0.35), lineWidth: 0.6)
                        )
                        .frame(width: thumbWidth, height: 9)
                        .offset(x: thumbX)
                        .shadow(color: .black.opacity(0.6), radius: 2, y: 1)
                }
                .frame(height: 18)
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
            .frame(maxWidth: 460, maxHeight: 18)
            .padding(.horizontal, 24)
        }
    }
}

/// Classic iTunes / iOS 6 dark glossy bottom playback transport & LCD dock.
struct ClassicPlaybackDockView: View {
    @Bindable var viewModel: CoverFlowViewModel
    @ViewState private var isScrubbingTime = false
    @ViewState private var scrubPreviewTime: TimeInterval = 0

    var body: some View {
        VStack(spacing: 8) {
            ClassicCoverFlowScrollbar(viewModel: viewModel)

            HStack(spacing: 16) {
                // Left: Classic transport controls (Prev / Play-Pause / Next)
                HStack(spacing: 12) {
                    Button {
                        viewModel.previousTrack()
                    } label: {
                        Image(systemName: "backward.fill")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(.white.opacity(0.88))
                            .frame(width: 28, height: 28)
                    }
                    .buttonStyle(.plain)
                    .help("Predchádzajúca skladba")

                    Button {
                        viewModel.togglePlayPause()
                    } label: {
                        ZStack {
                            Circle()
                                .fill(
                                    LinearGradient(
                                        colors: [Color(white: 0.36), Color(white: 0.16)],
                                        startPoint: .top,
                                        endPoint: .bottom
                                    )
                                )
                                .overlay(Circle().strokeBorder(Color.white.opacity(0.30), lineWidth: 0.9))
                                .frame(width: 36, height: 36)
                                .shadow(color: .black.opacity(0.65), radius: 4, y: 2)

                            Image(systemName: viewModel.isPlaying ? "pause.fill" : "play.fill")
                                .font(.system(size: 15, weight: .bold))
                                .foregroundStyle(.white)
                                .offset(x: viewModel.isPlaying ? 0 : 1)
                        }
                    }
                    .buttonStyle(.plain)
                    .help("Prehrať / Pozastaviť (Medzerník)")

                    Button {
                        viewModel.nextTrack()
                    } label: {
                        Image(systemName: "forward.fill")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(.white.opacity(0.88))
                            .frame(width: 28, height: 28)
                    }
                    .buttonStyle(.plain)
                    .help("Ďalšia skladba")
                }

                // Center: Retro glossy LCD Now Playing display with scrubber
                nowPlayingLCD

                // Right: Shuffle, Repeat, Flip Tracklist & Volume
                HStack(spacing: 10) {
                    Button {
                        viewModel.isShuffled.toggle()
                    } label: {
                        Image(systemName: "shuffle")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(viewModel.isShuffled ? Color(red: 0.36, green: 0.72, blue: 1.0) : Color(white: 0.56))
                    }
                    .buttonStyle(.plain)
                    .help("Náhodné poradie")

                    Button {
                        viewModel.cycleRepeatMode()
                    } label: {
                        Image(systemName: viewModel.repeatMode.systemImage)
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(viewModel.repeatMode != .off ? Color(red: 0.36, green: 0.72, blue: 1.0) : Color(white: 0.56))
                    }
                    .buttonStyle(.plain)
                    .help("Opakovanie")

                    Button {
                        viewModel.toggleFlipCenteredAlbum()
                    } label: {
                        Image(systemName: "list.bullet")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(viewModel.flippedAlbumID != nil ? Color(red: 0.36, green: 0.72, blue: 1.0) : Color(white: 0.62))
                    }
                    .buttonStyle(.plain)
                    .help("Zobraziť / skryť zoznam skladieb (Enter)")

                    HStack(spacing: 5) {
                        Image(systemName: viewModel.volume < 0.01 ? "speaker.slash.fill" : "speaker.wave.2.fill")
                            .font(.system(size: 11))
                            .foregroundStyle(Color(white: 0.58))
                        Slider(value: $viewModel.volume, in: 0...1)
                            .controlSize(.mini)
                            .tint(Color(white: 0.78))
                            .frame(width: 78)
                    }
                }
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 12)
        }
        .padding(.top, 6)
        .background(
            LinearGradient(
                colors: [
                    Color(white: 0.14),
                    Color(white: 0.08),
                    Color(white: 0.05)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
        )
        .overlay(alignment: .top) {
            Rectangle()
                .fill(Color.white.opacity(0.13))
                .frame(height: 0.8)
        }
    }

    private var nowPlayingLCD: some View {
        let displayTime = isScrubbingTime ? scrubPreviewTime : viewModel.currentTime
        let totalDur = max(viewModel.duration, 1)
        let remaining = max(0, totalDur - displayTime)

        return HStack(spacing: 10) {
            if let album = viewModel.currentPlayingAlbum, let img = viewModel.artworkImage(for: album) {
                Image(nsImage: img)
                    .resizable()
                    .aspectRatio(contentMode: .fill)
                    .frame(width: 34, height: 34)
                    .clipShape(RoundedRectangle(cornerRadius: 3))
                    .overlay(RoundedRectangle(cornerRadius: 3).strokeBorder(.white.opacity(0.22), lineWidth: 0.5))
            }

            VStack(spacing: 4) {
                if let track = viewModel.currentTrack {
                    HStack(spacing: 6) {
                        Text(track.title)
                            .font(.system(size: 11.5, weight: .semibold))
                            .foregroundStyle(.white)
                            .lineLimit(1)
                        Text("— \(track.artist)")
                            .font(.system(size: 11))
                            .foregroundStyle(Color(white: 0.62))
                            .lineLimit(1)
                    }
                } else {
                    Text("Vyber album a stlač Medzerník alebo dvojklik na obal")
                        .font(.system(size: 11))
                        .foregroundStyle(Color(white: 0.50))
                        .lineLimit(1)
                }

                HStack(spacing: 7) {
                    Text(TimeFormatter.format(displayTime))
                        .font(.system(size: 9.5).monospacedDigit())
                        .foregroundStyle(Color(white: 0.56))
                        .frame(width: 34, alignment: .trailing)

                    Slider(
                        value: Binding(
                            get: { isScrubbingTime ? scrubPreviewTime : viewModel.currentTime },
                            set: { newValue in
                                scrubPreviewTime = newValue
                                if !isScrubbingTime {
                                    viewModel.seek(to: newValue)
                                }
                            }
                        ),
                        in: 0...totalDur,
                        onEditingChanged: { editing in
                            isScrubbingTime = editing
                            if !editing {
                                viewModel.seek(to: scrubPreviewTime)
                            }
                        }
                    )
                    .controlSize(.mini)
                    .tint(Color(red: 0.35, green: 0.70, blue: 1.0))
                    .disabled(viewModel.currentTrack == nil)

                    Text("-\(TimeFormatter.format(remaining))")
                        .font(.system(size: 9.5).monospacedDigit())
                        .foregroundStyle(Color(white: 0.56))
                        .frame(width: 38, alignment: .leading)
                }
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .frame(maxWidth: 460)
        .background(
            RoundedRectangle(cornerRadius: 7)
                .fill(
                    LinearGradient(
                        colors: [Color(white: 0.05), Color(white: 0.11)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 7)
                        .strokeBorder(Color.white.opacity(0.14), lineWidth: 0.8)
                )
        )
    }
}
