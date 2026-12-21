import AppKit
import SwiftUI

/// Full-screen Apple Music-style Split View opened by double-clicking any album in Cover Flow:
/// - Animated GPU visualizer backdrop (Waves + Aurora / Architectural Spectrum / Pure Black)
/// - Left: Commanding large sharp album artwork (with pull-out vinyl on top click) + track info + Lossless badge
/// - Right: Large live karaoke-synced lyrics (click any line to seek!) + 1-click toggle to Tracklist & Visualizer style
struct AlbumFocusView: View {
    @Bindable var viewModel: CoverFlowViewModel
    let album: Album
    let progress: PlaybackProgress

    enum RightTab: String, CaseIterable {
        case lyrics = "Text piesne"
        case tracks = "Skladby"
    }

    @ViewState private var selectedTab: RightTab = .lyrics
    @ViewState private var visualizerStyle: FocusVisualizerStyle = .wavesAurora
    @ViewState private var isVinylOut = false
    @ViewState private var isHoveringTopEdge = false
    @ViewState private var hoveredTrackID: String?

    var body: some View {
        let palette = viewModel.ambientPalette(for: album)
        let artwork = viewModel.artworkImage(for: album)
        let activeTrack = (viewModel.currentPlayingAlbum?.id == album.id ? viewModel.currentTrack : nil) ?? album.tracks.first
        let isAlbumPlaying = viewModel.isPlaying && viewModel.currentPlayingAlbum?.id == album.id

        GeometryReader { geo in
            let topPad: CGFloat = viewModel.isHUDHidden ? 44 : 110
            let usableH = max(320, geo.size.height - topPad - 40)
            let artSize = min(max(240, usableH * 0.66), min(450, geo.size.width * 0.38))

            ZStack {
                // Animated fluid aurora & audio-wave visualizer on deep pure black
                FocusVisualizerBackgroundView(
                    palette: palette,
                    isPlaying: viewModel.isPlaying,
                    style: visualizerStyle,
                    isAmbientEnabled: viewModel.isAmbientGlowEnabled
                )

                HStack(alignment: .center, spacing: 52) {
                    // LEFT COLUMN: Large sharp Hero Artwork + pull-out vinyl + song/album info + Lossless badge
                    VStack(alignment: .leading, spacing: 18) {
                        ZStack {
                            if isVinylOut || isHoveringTopEdge {
                                VinylDiscView(
                                    album: album,
                                    artworkImage: artwork,
                                    diameter: artSize * 0.92,
                                    isSpinning: isAlbumPlaying && isVinylOut
                                )
                                .offset(y: isVinylOut ? -artSize * 0.34 : -artSize * 0.07)
                                .transition(.opacity)
                                .animation(.spring(response: 0.50, dampingFraction: 0.80), value: isVinylOut)
                                .animation(.easeOut(duration: 0.18), value: isHoveringTopEdge)
                                .onTapGesture {
                                    if isVinylOut {
                                        viewModel.togglePlayOrPlayAlbum(album)
                                    } else {
                                        isVinylOut = true
                                    }
                                }
                            }

                            ZStack(alignment: .top) {
                                Group {
                                    if let artwork {
                                        Image(nsImage: artwork)
                                            .resizable()
                                            .aspectRatio(contentMode: .fill)
                                    } else {
                                        PlaceholderArtworkView(title: album.title, artist: album.artist)
                                    }
                                }
                                .frame(width: artSize, height: artSize)
                                .clipped()

                                // Top interactive strip for vinyl pull-out
                                Color.clear
                                    .frame(height: artSize * 0.22)
                                    .contentShape(Rectangle())
                                    .onHover { hovering in
                                        isHoveringTopEdge = hovering
                                    }
                                    .onTapGesture {
                                        withAnimation(.spring(response: 0.50, dampingFraction: 0.80)) {
                                            isVinylOut.toggle()
                                        }
                                    }
                            }
                            .frame(width: artSize, height: artSize)
                            .shadow(color: .black.opacity(0.85), radius: 28, y: 16)
                        }
                        .frame(width: artSize, height: artSize)
                        .padding(.top, isVinylOut ? artSize * 0.16 : 0)
                        .animation(.spring(response: 0.45, dampingFraction: 0.82), value: isVinylOut)

                        // Metadata + Lossless / Hi-Res audio quality badge beneath artwork
                        VStack(alignment: .leading, spacing: 6) {
                            HStack(spacing: 8) {
                                Text(activeTrack?.title ?? album.title)
                                    .font(.system(size: 22, weight: .bold))
                                    .foregroundStyle(.white)
                                    .lineLimit(1)
                                if activeTrack?.isExplicit == true || album.isExplicit {
                                    ExplicitBadgeView()
                                }
                            }

                            Text("\(album.artist) — \(album.title)")
                                .font(.system(size: 15, weight: .medium))
                                .foregroundStyle(.white.opacity(0.70))
                                .lineLimit(1)

                            HStack(spacing: 10) {
                                if let quality = activeTrack?.audioQuality {
                                    AudioQualityBadgeView(quality: quality, compact: false)
                                }
                                Text(album.subtitleSummary)
                                    .font(.system(size: 12))
                                    .foregroundStyle(.white.opacity(0.44))
                                    .lineLimit(1)
                            }
                            .padding(.top, 3)
                        }
                        .frame(width: artSize, alignment: .leading)
                    }
                    .frame(maxWidth: .infinity, alignment: .trailing)

                    // RIGHT COLUMN: Large Apple Music Live Synced Lyrics / Tracklist + Visualizer switcher
                    VStack(alignment: .leading, spacing: 14) {
                        HStack(spacing: 22) {
                            ForEach(RightTab.allCases, id: \.self) { tab in
                                let active = (selectedTab == tab)
                                Button {
                                    withAnimation(.easeOut(duration: 0.18)) {
                                        selectedTab = tab
                                    }
                                } label: {
                                    VStack(spacing: 6) {
                                        Text(tab.rawValue)
                                            .font(.system(size: 13.5, weight: active ? .bold : .medium))
                                            .foregroundStyle(.white.opacity(active ? 1.0 : 0.48))
                                        Rectangle()
                                            .fill(Color.white)
                                            .frame(height: 1.5)
                                            .opacity(active ? 1.0 : 0.0)
                                    }
                                    .fixedSize()
                                }
                                .buttonStyle(.plain)
                            }

                            Spacer()

                            // Visualizer style switcher button (Vlny / Spektrum / Čierna)
                            Button {
                                withAnimation(.easeInOut(duration: 0.35)) {
                                    visualizerStyle = visualizerStyle.next
                                }
                            } label: {
                                HStack(spacing: 5) {
                                    Image(systemName: visualizerStyle.systemImage)
                                        .font(.system(size: 11.5, weight: .semibold))
                                    Text(visualizerStyle.rawValue)
                                        .font(.system(size: 11, weight: .semibold))
                                }
                                .foregroundStyle(.white.opacity(0.78))
                                .padding(.horizontal, 8)
                                .padding(.vertical, 4)
                                .background(Rectangle().fill(Color.white.opacity(0.09)))
                            }
                            .buttonStyle(.plain)
                            .help("Prepnúť štýl vizualizéra na pozadí (Vlny / Spektrum / Čierna)")

                            if selectedTab == .lyrics {
                                Button {
                                    viewModel.loadLyricsForActiveTrack(forceRefresh: true)
                                } label: {
                                    Image(systemName: "arrow.clockwise")
                                        .font(.system(size: 12, weight: .semibold))
                                        .foregroundStyle(.white.opacity(0.72))
                                        .frame(width: 26, height: 26)
                                }
                                .buttonStyle(.plain)
                                .help("Znova načítať text piesne")
                            }
                        }

                        if selectedTab == .lyrics {
                            focusLyricsBody(activeTrack: activeTrack)
                        } else {
                            focusTracklistBody
                        }
                    }
                    .frame(maxWidth: 560, maxHeight: max(360, usableH + 10), alignment: .topLeading)
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .padding(.top, topPad)
                .padding(.bottom, 32)
                .padding(.horizontal, 52)
            }
        }
        .onAppear {
            viewModel.loadLyricsForActiveTrack()
        }
    }

    @ViewBuilder
    private func focusLyricsBody(activeTrack: Track?) -> some View {
        if viewModel.isLoadingLyrics {
            VStack(spacing: 14) {
                Spacer()
                ProgressView()
                    .controlSize(.regular)
                    .tint(.white)
                Text("Hľadám text piesne…")
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(.white.opacity(0.62))
                Spacer()
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else if let lyrics = viewModel.currentLyrics, !lyrics.lines.isEmpty {
            FocusLyricsScrollView(
                lyrics: lyrics,
                progress: progress,
                isTargetCurrentlyPlaying: (viewModel.currentTrack?.id == activeTrack?.id),
                onSeekToLine: { time in
                    if viewModel.currentTrack?.id != activeTrack?.id, let track = activeTrack {
                        viewModel.playAlbum(album, startingAt: track)
                    }
                    viewModel.seek(to: time)
                }
            )
        } else {
            VStack(alignment: .leading, spacing: 14) {
                Spacer()
                Image(systemName: "quote.bubble")
                    .font(.system(size: 38, weight: .light))
                    .foregroundStyle(.white.opacity(0.32))
                Text("Text piesne nie je k dispozícii")
                    .font(.system(size: 18, weight: .bold))
                    .foregroundStyle(.white.opacity(0.90))
                Text("Pre skladbu „\(activeTrack?.title ?? album.title)“ sa nenašiel vložený ani online text.")
                    .font(.system(size: 13))
                    .foregroundStyle(.white.opacity(0.52))
                HStack(spacing: 10) {
                    Button("Skúsiť znova") {
                        viewModel.loadLyricsForActiveTrack(forceRefresh: true)
                    }
                    .buttonStyle(ClassicGlossyButtonStyle(compact: true))

                    Button("Zobraziť skladby albumu") {
                        selectedTab = .tracks
                    }
                    .buttonStyle(ClassicGlossyButtonStyle(accent: true, compact: true))
                }
                Spacer()
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        }
    }

    private var focusTracklistBody: some View {
        ScrollView(.vertical, showsIndicators: true) {
            LazyVStack(spacing: 1) {
                ForEach(Array(album.tracks.enumerated()), id: \.element.id) { index, track in
                    let isActive = (viewModel.currentTrack?.id == track.id)
                    let isHovered = (hoveredTrackID == track.id)

                    Button {
                        viewModel.playAlbum(album, startingAt: track)
                        selectedTab = .lyrics
                    } label: {
                        HStack(spacing: 12) {
                            Group {
                                if isActive {
                                    Image(systemName: viewModel.isPlaying ? "speaker.wave.2.fill" : "pause.fill")
                                        .font(.system(size: 11, weight: .bold))
                                        .foregroundStyle(.white)
                                } else {
                                    Text("\(track.trackNumber)")
                                        .font(.system(size: 12.5, weight: .medium).monospacedDigit())
                                        .foregroundStyle(.white.opacity(0.42))
                                }
                            }
                            .frame(width: 24, alignment: .trailing)

                            Text(track.title)
                                .font(.system(size: 14.5, weight: isActive ? .bold : .medium))
                                .foregroundStyle(.white.opacity(isActive ? 1.0 : 0.86))
                                .lineLimit(1)

                            if track.isExplicit {
                                ExplicitBadgeView()
                            }

                            Spacer(minLength: 10)

                            Text(track.formattedDuration)
                                .font(.system(size: 12.5).monospacedDigit())
                                .foregroundStyle(.white.opacity(0.50))
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 10)
                        .background(
                            Rectangle()
                                .fill(
                                    isActive
                                        ? Color.white.opacity(0.15)
                                        : (isHovered ? Color.white.opacity(0.08) : (index.isMultiple(of: 2) ? Color.clear : Color.white.opacity(0.025)))
                                )
                        )
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .onHover { hovering in
                        hoveredTrackID = hovering ? track.id : nil
                    }
                }
            }
            .padding(.vertical, 6)
        }
    }
}

/// Large, bold Apple Music-style auto-scrolling live synced lyrics column.
private struct FocusLyricsScrollView: View {
    let lyrics: SongLyrics
    let progress: PlaybackProgress
    let isTargetCurrentlyPlaying: Bool
    let onSeekToLine: (TimeInterval) -> Void

    @ViewState private var hoveredLineID: Int?

    var body: some View {
        let activeIndex = isTargetCurrentlyPlaying ? lyrics.activeLineIndex(at: progress.currentTime) : nil

        ScrollViewReader { proxy in
            ScrollView(.vertical, showsIndicators: false) {
                LazyVStack(alignment: .leading, spacing: 22) {
                    ForEach(Array(lyrics.lines.enumerated()), id: \.element.id) { idx, line in
                        let isActive = (activeIndex == idx)
                        let isPast = (activeIndex != nil && idx < (activeIndex ?? 0))
                        let isHovered = (hoveredLineID == line.id)

                        Button {
                            if let time = line.time {
                                onSeekToLine(time)
                            }
                        } label: {
                            Text(line.text)
                                .font(.system(size: isActive ? 30 : 25, weight: .bold))
                                .foregroundStyle(
                                    isActive
                                        ? Color.white
                                        : Color.white.opacity(isHovered ? 0.86 : (isPast ? 0.26 : 0.42))
                                )
                                .shadow(color: isActive ? .white.opacity(0.22) : .clear, radius: 12)
                                .multilineTextAlignment(.leading)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(.vertical, 3)
                                .contentShape(Rectangle())
                                .animation(.easeOut(duration: 0.25), value: isActive)
                        }
                        .buttonStyle(.plain)
                        .disabled(line.time == nil)
                        .onHover { hovering in
                            hoveredLineID = hovering ? line.id : nil
                        }
                        .id(line.id)
                    }
                }
                .padding(.top, 36)
                .padding(.bottom, 96)
                .padding(.trailing, 12)
            }
            .mask(
                LinearGradient(
                    stops: [
                        .init(color: .clear, location: 0.0),
                        .init(color: .white, location: 0.08),
                        .init(color: .white, location: 0.86),
                        .init(color: .clear, location: 1.0)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
            )
            .onChange(of: activeIndex) { _, newIdx in
                guard let newIdx, newIdx < lyrics.lines.count else { return }
                withAnimation(.easeInOut(duration: 0.45)) {
                    proxy.scrollTo(lyrics.lines[newIdx].id, anchor: .center)
                }
            }
        }
    }
}
