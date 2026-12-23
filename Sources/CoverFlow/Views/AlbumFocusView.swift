import AppKit
import SwiftUI

/// Full-screen Apple Music-style Split View opened by double-clicking any album in Cover Flow:
/// - Subtle full-screen fluid ambient atmosphere tinted from the currently playing album's exact accent colors
/// - Left: Generously spaced large rounded hero album artwork (pull-out vinyl on top click) + metadata + Lossless badge
/// - Right: Larger cinematic live karaoke-synced lyrics + right-aligned native Apple Liquid Glass tab switcher & refresh button
struct AlbumFocusView: View {
    @Bindable var viewModel: CoverFlowViewModel
    let album: Album
    let progress: PlaybackProgress

    enum RightTab: String, CaseIterable {
        case lyrics = "Text piesne"
        case tracks = "Skladby"
    }

    @ViewState private var selectedTab: RightTab = .lyrics
    @ViewState private var isVinylOut = false
    @ViewState private var isHoveringTopEdge = false
    @ViewState private var hoveredTrackID: String?

    var body: some View {
        let visualAlbum = (viewModel.currentPlayingAlbum?.id == album.id ? viewModel.currentPlayingAlbum : nil) ?? album
        let palette = viewModel.ambientPalette(for: visualAlbum)
        let artwork = viewModel.artworkImage(for: visualAlbum)
        let ambientThumb = viewModel.ambientThumbnail(for: visualAlbum) ?? artwork
        let activeTrack = (viewModel.currentPlayingAlbum?.id == album.id ? viewModel.currentTrack : nil) ?? album.tracks.first
        let isAlbumPlaying = viewModel.isPlaying && viewModel.currentPlayingAlbum?.id == album.id

        GeometryReader { geo in
            let topPad: CGFloat = viewModel.isHUDHidden ? 46 : 112
            let bottomPad: CGFloat = 32
            let usableH = max(280, geo.size.height - topPad - bottomPad)
            let metadataReserve: CGFloat = isVinylOut ? 156 : 112
            let artSize = min(max(190, usableH - metadataReserve), min(420, geo.size.width * 0.34))
            // Generous spacing pushing left artwork and right lyrics comfortably apart
            let columnSpacing = max(84, min(124, geo.size.width * 0.08))

            ZStack {
                FocusVisualizerBackgroundView(
                    artworkImage: ambientThumb,
                    palette: palette,
                    isPlaying: viewModel.isPlaying,
                    isAmbientEnabled: viewModel.isAmbientGlowEnabled,
                    bottomDarkness: 0.64
                )
                .frame(width: geo.size.width, height: geo.size.height)

                HStack(alignment: .center, spacing: columnSpacing) {
                    // LEFT COLUMN: Large rounded Hero Artwork + pull-out vinyl + song/album info + Lossless badge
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
                                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))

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
                            .shadow(color: .black.opacity(0.82), radius: 30, y: 16)
                        }
                        .frame(width: artSize, height: artSize)
                        .padding(.top, isVinylOut ? artSize * 0.16 : 0)
                        .animation(.spring(response: 0.45, dampingFraction: 0.82), value: isVinylOut)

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
                                .foregroundStyle(.white.opacity(0.74))
                                .lineLimit(1)

                            HStack(spacing: 10) {
                                if let quality = activeTrack?.audioQuality {
                                    AudioQualityBadgeView(quality: quality, compact: false)
                                }
                                Text(album.subtitleSummary)
                                    .font(.system(size: 12))
                                    .foregroundStyle(.white.opacity(0.48))
                                    .lineLimit(1)
                            }
                            .padding(.top, 3)
                        }
                        .frame(width: artSize, alignment: .leading)
                    }
                    .frame(width: artSize, alignment: .leading)

                    // RIGHT COLUMN: Right-aligned Liquid Glass controls + larger cinematic Apple Music lyrics
                    VStack(alignment: .leading, spacing: 14) {
                        HStack(spacing: 8) {
                            Spacer()

                            AppleLiquidGlassContainer(spacing: 8) {
                                HStack(spacing: 8) {
                                    // Unified Liquid Glass segmented pill aligned cleanly to the right
                                    HStack(spacing: 2) {
                                        ForEach(RightTab.allCases, id: \.self) { tab in
                                            let active = (selectedTab == tab)
                                            Button {
                                                withAnimation(.spring(response: 0.28, dampingFraction: 0.82)) {
                                                    selectedTab = tab
                                                }
                                            } label: {
                                                Text(tab.rawValue)
                                                    .font(.system(size: 12.5, weight: active ? .semibold : .medium))
                                                    .foregroundStyle(.white.opacity(active ? 1.0 : 0.62))
                                                    .padding(.horizontal, 14)
                                                    .padding(.vertical, 6.5)
                                                    .background(
                                                        Capsule()
                                                            .fill(Color.white.opacity(active ? 0.18 : 0.0))
                                                    )
                                            }
                                            .buttonStyle(.plain)
                                        }
                                    }
                                    .padding(3)
                                    .appleLiquidGlass(in: Capsule(), clear: false, interactive: true)

                                    if selectedTab == .lyrics {
                                        Button {
                                            viewModel.loadLyricsForActiveTrack(forceRefresh: true)
                                        } label: {
                                            Image(systemName: "arrow.clockwise")
                                                .font(.system(size: 12.5, weight: .semibold))
                                                .foregroundStyle(.white.opacity(0.88))
                                                .frame(width: 32, height: 32)
                                        }
                                        .buttonStyle(.plain)
                                        .appleLiquidGlass(in: Circle(), clear: false, interactive: true)
                                        .help("Znova načítať text piesne")
                                    }
                                }
                            }
                        }

                        if selectedTab == .lyrics {
                            focusLyricsBody(activeTrack: activeTrack)
                        } else {
                            focusTracklistBody
                        }
                    }
                    .frame(maxWidth: 640, maxHeight: max(300, usableH), alignment: .topLeading)
                }
                .padding(.top, topPad)
                .padding(.bottom, bottomPad)
                .padding(.horizontal, max(54, geo.size.width * 0.055))
                .frame(width: geo.size.width, height: geo.size.height)
            }
            .frame(width: geo.size.width, height: geo.size.height)
            .clipped()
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
                    .font(.system(size: 16, weight: .medium))
                    .foregroundStyle(.white.opacity(0.65))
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
                    .font(.system(size: 40, weight: .light))
                    .foregroundStyle(.white.opacity(0.32))
                Text("Text piesne nie je k dispozícii")
                    .font(.system(size: 20, weight: .bold))
                    .foregroundStyle(.white.opacity(0.92))
                Text("Pre skladbu „\(activeTrack?.title ?? album.title)“ sa nenašiel vložený ani online text.")
                    .font(.system(size: 14))
                    .foregroundStyle(.white.opacity(0.54))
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
            LazyVStack(spacing: 3) {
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
                                        .font(.system(size: 13, weight: .medium).monospacedDigit())
                                        .foregroundStyle(.white.opacity(0.42))
                                }
                            }
                            .frame(width: 24, alignment: .trailing)

                            Text(track.title)
                                .font(.system(size: 15, weight: isActive ? .bold : .medium))
                                .foregroundStyle(.white.opacity(isActive ? 1.0 : 0.88))
                                .lineLimit(1)

                            if track.isExplicit {
                                ExplicitBadgeView()
                            }

                            Spacer(minLength: 10)

                            Text(track.formattedDuration)
                                .font(.system(size: 13).monospacedDigit())
                                .foregroundStyle(.white.opacity(0.52))
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 11)
                        .background(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .fill(
                                    isActive
                                        ? Color.white.opacity(0.16)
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

/// Large, bold Apple Music-style auto-scrolling live synced lyrics column (36pt active / 29pt inactive).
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
                LazyVStack(alignment: .leading, spacing: 26) {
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
                                .font(.system(size: isActive ? 36 : 29, weight: .bold))
                                .foregroundStyle(
                                    isActive
                                        ? Color.white
                                        : Color.white.opacity(isHovered ? 0.88 : (isPast ? 0.28 : 0.44))
                                )
                                .shadow(color: isActive ? .white.opacity(0.24) : .clear, radius: 14)
                                .multilineTextAlignment(.leading)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(.vertical, 4)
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
                .padding(.top, 38)
                .padding(.bottom, 108)
                .padding(.trailing, 14)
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
