import SwiftUI

/// Apple Music-inspired translucent frosted Lyrics panel with live synced line highlighting,
/// smooth auto-scroll, and click-any-line-to-seek interactivity.
struct LyricsOverlayView: View {
    @Bindable var viewModel: CoverFlowViewModel
    let progress: PlaybackProgress

    var body: some View {
        let palette = viewModel.activeAmbientPalette
        let track = viewModel.lyricsTargetTrack

        VStack(spacing: 0) {
            // Header
            HStack(spacing: 10) {
                if let album = viewModel.currentPlayingAlbum ?? viewModel.centeredAlbum,
                   let img = viewModel.artworkImage(for: album) {
                    Image(nsImage: img)
                        .resizable()
                        .aspectRatio(contentMode: .fill)
                        .frame(width: 42, height: 42)
                        .clipShape(RoundedRectangle(cornerRadius: 6))
                        .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(.white.opacity(0.24), lineWidth: 0.6))
                }

                VStack(alignment: .leading, spacing: 2) {
                    Text(track?.title ?? "Text piesne")
                        .font(.system(size: 13.5, weight: .bold))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                    Text(track?.artist ?? "Vyber skladbu")
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundStyle(.white.opacity(0.68))
                        .lineLimit(1)
                    if let source = viewModel.currentLyrics?.sourceLabel {
                        Text(source)
                            .font(.system(size: 9.5, weight: .medium))
                            .foregroundStyle(Color(red: 0.50, green: 0.80, blue: 1.0).opacity(0.85))
                    }
                }

                Spacer(minLength: 4)

                Button {
                    viewModel.loadLyricsForActiveTrack(forceRefresh: true)
                } label: {
                    Image(systemName: "arrow.clockwise")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.76))
                        .frame(width: 28, height: 28)
                        .background(Circle().fill(Color.white.opacity(0.08)))
                }
                .buttonStyle(.plain)
                .help("Znova načítať text piesne")

                Button {
                    viewModel.toggleLyricsPanel()
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(.white.opacity(0.76))
                        .frame(width: 28, height: 28)
                        .background(Circle().fill(Color.white.opacity(0.08)))
                }
                .buttonStyle(.plain)
                .help("Zavrieť text piesne (L / Esc)")
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 13)

            Rectangle()
                .fill(Color.white.opacity(0.10))
                .frame(height: 0.8)

            // Body
            if viewModel.isLoadingLyrics {
                VStack(spacing: 12) {
                    Spacer()
                    ProgressView()
                        .controlSize(.regular)
                        .tint(.white)
                    Text("Hľadám text piesne…")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(.white.opacity(0.70))
                    Spacer()
                }
                .frame(maxWidth: .infinity)
            } else if let lyrics = viewModel.currentLyrics, !lyrics.lines.isEmpty {
                LyricsLinesScrollView(
                    lyrics: lyrics,
                    progress: progress,
                    isTargetCurrentlyPlaying: (viewModel.currentTrack?.id == track?.id),
                    onSeekToLine: { time in
                        if viewModel.currentTrack?.id != track?.id, let album = viewModel.centeredAlbum, let track {
                            viewModel.playAlbum(album, startingAt: track)
                        }
                        viewModel.seek(to: time)
                    }
                )
            } else {
                VStack(spacing: 12) {
                    Spacer()
                    Image(systemName: "quote.bubble")
                        .font(.system(size: 36, weight: .light))
                        .foregroundStyle(.white.opacity(0.36))
                    Text("Text piesne sa nenašiel")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.86))
                    Text("Pre túto skladbu neboli nájdené vložené ani online texty (LRCLIB).")
                        .font(.system(size: 11.5))
                        .foregroundStyle(.white.opacity(0.54))
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 24)
                    Button("Skúsiť znova") {
                        viewModel.loadLyricsForActiveTrack(forceRefresh: true)
                    }
                    .buttonStyle(ClassicGlossyButtonStyle(compact: true))
                    Spacer()
                }
                .frame(maxWidth: .infinity)
            }
        }
        .frame(width: 345)
        .background(
            ZStack {
                LiquidGlassSurface(shape: RoundedRectangle(cornerRadius: 20, style: .continuous), tintOpacity: 0.10, shadowRadius: 24)
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [
                                palette.primaryColor.opacity(0.18),
                                palette.secondaryColor.opacity(0.12),
                                Color.black.opacity(0.32)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .allowsHitTesting(false)
            }
        )
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
    }
}

private struct LyricsLinesScrollView: View {
    let lyrics: SongLyrics
    let progress: PlaybackProgress
    let isTargetCurrentlyPlaying: Bool
    let onSeekToLine: (TimeInterval) -> Void

    @ViewState private var hoveredLineID: Int?

    var body: some View {
        let activeIndex = isTargetCurrentlyPlaying ? lyrics.activeLineIndex(at: progress.currentTime) : nil

        ScrollViewReader { proxy in
            ScrollView(.vertical, showsIndicators: false) {
                LazyVStack(alignment: .leading, spacing: 14) {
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
                                .font(.system(size: isActive ? 19 : 16.5, weight: isActive ? .bold : .semibold))
                                .foregroundStyle(
                                    isActive
                                        ? Color.white
                                        : Color.white.opacity(isHovered ? 0.85 : (isPast ? 0.34 : 0.56))
                                )
                                .shadow(color: isActive ? .white.opacity(0.28) : .clear, radius: 8)
                                .multilineTextAlignment(.leading)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(.vertical, 2)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .disabled(line.time == nil)
                        .onHover { hovering in
                            hoveredLineID = hovering ? line.id : nil
                        }
                        .id(line.id)
                    }
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 28)
            }
            .onChange(of: activeIndex) { _, newIdx in
                guard let newIdx, newIdx < lyrics.lines.count else { return }
                withAnimation(.easeInOut(duration: 0.45)) {
                    proxy.scrollTo(lyrics.lines[newIdx].id, anchor: .center)
                }
            }
        }
    }
}
