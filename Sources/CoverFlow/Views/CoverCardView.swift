import AppKit
import SwiftUI

/// Renders a single sharp square album cover in 3D space with:
/// - Metal-rasterized (`.drawingGroup()`) artwork + mirror reflection for locked 120fps scrolling
/// - Pull-out spinning 12-inch vinyl LP when clicking the top edge of the centered cover
/// - 180-degree Y-axis flip to the sharp deep-black Apple Garamond tracklist card
struct CoverCardView: View {
    let album: Album
    let artworkImage: NSImage?
    let size: CGFloat
    let isCentered: Bool
    let isFlipped: Bool
    let isVinylOut: Bool
    let dimming: Double
    let isAlbumPlaying: Bool
    let playingTrackID: String?
    let onTapCover: () -> Void
    let onDoubleTapCover: () -> Void
    let onTapTopForVinyl: () -> Void
    let onTapVinylDisc: () -> Void
    let onFlipToggle: () -> Void
    let onSelectTrack: (Track) -> Void

    @ViewState private var isHovering = false
    @ViewState private var isHoveringTopEdge = false

    private var flipAngle: Double {
        isFlipped && isCentered ? 180.0 : 0.0
    }

    private var vinylVerticalOffset: CGFloat {
        if !isCentered || isFlipped {
            return 0
        }
        if isVinylOut {
            return -size * 0.46
        }
        if isHoveringTopEdge {
            return -size * 0.085
        }
        return 0
    }

    var body: some View {
        VStack(spacing: 3) {
            ZStack {
                // Mount VinylDiscView ONLY when actually peeking or pulled out -> zero TimelineView cost during scrolling!
                if isCentered && !isFlipped && (isVinylOut || isHoveringTopEdge) {
                    VinylDiscView(
                        album: album,
                        artworkImage: artworkImage,
                        diameter: size * 0.92,
                        isSpinning: isAlbumPlaying && isVinylOut
                    )
                    .offset(y: vinylVerticalOffset)
                    .transition(.opacity)
                    .animation(.spring(response: 0.50, dampingFraction: 0.80), value: isVinylOut)
                    .animation(.easeOut(duration: 0.18), value: isHoveringTopEdge)
                    .onTapGesture {
                        if isVinylOut {
                            onTapVinylDisc()
                        } else {
                            onTapTopForVinyl()
                        }
                    }
                    .help(isVinylOut ? "Klikni na vinyl pre Prehrať / Pozastaviť" : "Klikni na vrch albumu pre vytiahnutie vinylu (V)")
                }

                // Sharp square Album Sleeve Front + Flipped Tracklist Back
                ZStack {
                    frontFace
                        .opacity(flipAngle < 90 ? 1 : 0)

                    if isCentered && isFlipped {
                        AlbumTracklistBackView(
                            album: album,
                            artworkImage: artworkImage,
                            size: size,
                            playingTrackID: playingTrackID,
                            isPlaying: isAlbumPlaying,
                            onSelectTrack: onSelectTrack,
                            onFlipBack: onFlipToggle
                        )
                        .rotation3DEffect(.degrees(180), axis: (x: 0, y: 1, z: 0))
                        .opacity(flipAngle >= 90 ? 1 : 0)
                    }
                }
                .frame(width: size, height: size)
                .rotation3DEffect(
                    .degrees(flipAngle),
                    axis: (x: 0, y: 1, z: 0),
                    perspective: 0.48
                )
                .shadow(
                    color: .black.opacity(isCentered ? 0.82 : 0.55),
                    radius: isCentered ? 20 : 8,
                    x: 0,
                    y: isCentered ? 14 : 6
                )
            }
            .frame(width: size, height: size)

            // Metal-cached crisp sharp mirror reflection underneath
            reflectionFace
                .frame(width: size, height: size * 0.44, alignment: .top)
                .clipped()
                .allowsHitTesting(false)
        }
        .onHover { hovering in
            isHovering = hovering
            if !hovering {
                isHoveringTopEdge = false
            }
        }
    }

    private var frontFace: some View {
        ZStack {
            // Static artwork + shading rasterized as a single Metal quad for silky 120fps scrolling
            ZStack {
                coverArtworkContent
                    .frame(width: size, height: size)
                    .clipped()

                if dimming > 0.001 {
                    Color.black.opacity(dimming)
                }
            }
            .drawingGroup(opaque: true)
            .allowsHitTesting(false)

            // Centered cover interactive zones (top 24% -> vinyl, bottom 76% -> flip / play)
            if isCentered {
                VStack(spacing: 0) {
                    ZStack(alignment: .top) {
                        Color.clear
                            .contentShape(Rectangle())
                            .onHover { hovering in
                                isHoveringTopEdge = hovering
                            }
                            .onTapGesture {
                                onTapTopForVinyl()
                            }

                        HStack {
                            // Sharp square Playing indicator (opacity only -> zero layout jump!)
                            HStack(spacing: 5) {
                                Image(systemName: "waveform")
                                    .font(.system(size: 10, weight: .bold))
                                Text("Hrá")
                                    .font(AppTypography.font(12, bold: true))
                            }
                            .foregroundStyle(.white)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3.5)
                            .background(Rectangle().fill(Color.black.opacity(0.72)))
                            .opacity(isAlbumPlaying ? 1.0 : 0.0)
                            .animation(.easeInOut(duration: 0.20), value: isAlbumPlaying)

                            Spacer()

                            // Sharp Vinyl hint tag on top-edge hover
                            HStack(spacing: 4) {
                                Image(systemName: "opticaldisc")
                                    .font(.system(size: 10, weight: .semibold))
                                Text(isVinylOut ? "Zasunúť" : "Vinyl")
                                    .font(AppTypography.font(12, bold: true))
                            }
                            .foregroundStyle(.white)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3.5)
                            .background(Rectangle().fill(Color.black.opacity(0.76)))
                            .opacity(isHoveringTopEdge ? 1.0 : 0.0)
                            .animation(.easeInOut(duration: 0.16), value: isHoveringTopEdge)
                        }
                        .padding(.horizontal, 10)
                        .padding(.top, 10)
                        .allowsHitTesting(false)
                    }
                    .frame(height: size * 0.24)

                    ZStack(alignment: .bottomTrailing) {
                        Color.clear
                            .contentShape(Rectangle())
                            .onTapGesture(count: 2) {
                                onDoubleTapCover()
                            }
                            .onTapGesture(count: 1) {
                                onTapCover()
                            }

                        Button(action: onFlipToggle) {
                            Image(systemName: "info.square.fill")
                                .font(.system(size: 19, weight: .medium))
                                .foregroundStyle(.white.opacity(isHovering ? 0.96 : 0.42))
                                .shadow(color: .black.opacity(0.85), radius: 3, y: 1)
                        }
                        .buttonStyle(.plain)
                        .padding(11)
                        .help("Otočiť album a zobraziť zoznam skladieb (Enter)")
                    }
                    .frame(maxHeight: .infinity)
                }
            } else {
                Color.clear
                    .contentShape(Rectangle())
                    .onTapGesture(count: 2) {
                        onDoubleTapCover()
                    }
                    .onTapGesture(count: 1) {
                        onTapCover()
                    }
            }
        }
    }

    private var reflectionFace: some View {
        Group {
            if isFlipped && isCentered {
                Rectangle()
                    .fill(Color(white: 0.08))
                    .frame(width: size, height: size)
            } else {
                coverArtworkContent
                    .frame(width: size, height: size)
                    .clipped()
            }
        }
        .scaleEffect(x: 1, y: -1, anchor: .center)
        .overlay(Color.black.opacity(min(0.72, dimming + 0.14)))
        .mask(
            LinearGradient(
                stops: [
                    .init(color: .white.opacity(isCentered ? 0.34 : 0.24), location: 0.0),
                    .init(color: .white.opacity(0.10), location: 0.22),
                    .init(color: .clear, location: 0.44)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
        )
        .drawingGroup()
    }

    @ViewBuilder
    private var coverArtworkContent: some View {
        if let artworkImage {
            Image(nsImage: artworkImage)
                .resizable()
                .aspectRatio(contentMode: .fill)
        } else {
            PlaceholderArtworkView(title: album.title, artist: album.artist)
        }
    }
}

/// Razor-sharp pure black flipped album tracklist card set in Apple Garamond style.
struct AlbumTracklistBackView: View {
    let album: Album
    let artworkImage: NSImage?
    let size: CGFloat
    let playingTrackID: String?
    let isPlaying: Bool
    let onSelectTrack: (Track) -> Void
    let onFlipBack: () -> Void

    @ViewState private var hoveredTrackID: String?

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 10) {
                Group {
                    if let artworkImage {
                        Image(nsImage: artworkImage)
                            .resizable()
                            .aspectRatio(contentMode: .fill)
                    } else {
                        PlaceholderArtworkView(title: album.title, artist: album.artist)
                    }
                }
                .frame(width: 44, height: 44)
                .clipped()

                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 6) {
                        Text(album.title)
                            .font(AppTypography.font(16, bold: true))
                            .foregroundStyle(.white)
                            .lineLimit(1)
                        if album.isExplicit {
                            ExplicitBadgeView()
                        }
                    }
                    Text(album.artist)
                        .font(AppTypography.font(13.5, italic: true))
                        .foregroundStyle(Color(white: 0.78))
                        .lineLimit(1)
                    Text(album.subtitleSummary)
                        .font(AppTypography.font(11.5))
                        .foregroundStyle(Color(white: 0.50))
                        .lineLimit(1)
                }

                Spacer(minLength: 4)

                Button(action: onFlipBack) {
                    Image(systemName: "arrow.uturn.backward")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.82))
                        .frame(width: 28, height: 28)
                        .background(Rectangle().fill(Color.white.opacity(0.08)))
                }
                .buttonStyle(.plain)
                .help("Otočiť späť na obal")
            }
            .padding(.horizontal, 13)
            .padding(.vertical, 11)
            .background(Color.black)

            Rectangle()
                .fill(Color.white.opacity(0.12))
                .frame(height: 0.6)

            ScrollView(.vertical, showsIndicators: true) {
                LazyVStack(spacing: 0) {
                    ForEach(Array(album.tracks.enumerated()), id: \.element.id) { index, track in
                        let isActive = (playingTrackID == track.id)
                        let isHovered = (hoveredTrackID == track.id)

                        Button {
                            onSelectTrack(track)
                        } label: {
                            HStack(spacing: 8) {
                                Group {
                                    if isActive {
                                        Image(systemName: isPlaying ? "speaker.wave.2.fill" : "pause.fill")
                                            .font(.system(size: 10, weight: .bold))
                                            .foregroundStyle(.white)
                                    } else {
                                        Text("\(track.trackNumber)")
                                            .font(AppTypography.monoDigits(12.5))
                                            .foregroundStyle(Color(white: 0.48))
                                    }
                                }
                                .frame(width: 22, alignment: .trailing)

                                Text(track.title)
                                    .font(AppTypography.font(14.5, bold: isActive))
                                    .foregroundStyle(isActive ? .white : .white.opacity(0.88))
                                    .lineLimit(1)

                                if track.isExplicit {
                                    ExplicitBadgeView()
                                }

                                Spacer(minLength: 6)

                                Text(track.formattedDuration)
                                    .font(AppTypography.monoDigits(12.5))
                                    .foregroundStyle(Color(white: 0.56))
                            }
                            .padding(.horizontal, 12)
                            .padding(.vertical, 7.5)
                            .background(rowBackground(index: index, isActive: isActive, isHovered: isHovered))
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .onHover { hovering in
                            hoveredTrackID = hovering ? track.id : nil
                        }

                        Rectangle()
                            .fill(Color.white.opacity(0.05))
                            .frame(height: 0.5)
                    }
                }
            }
        }
        .frame(width: size, height: size)
        .background(Color.black)
    }

    private func rowBackground(index: Int, isActive: Bool, isHovered: Bool) -> Color {
        if isActive {
            return Color.white.opacity(0.15)
        }
        if isHovered {
            return Color.white.opacity(0.08)
        }
        return index.isMultiple(of: 2) ? Color.black : Color(white: 0.04)
    }
}

/// Sharp square Explicit [E] badge.
struct ExplicitBadgeView: View {
    var body: some View {
        Text("E")
            .font(AppTypography.font(10, bold: true))
            .foregroundStyle(Color.black)
            .padding(.horizontal, 4)
            .padding(.vertical, 1)
            .background(Rectangle().fill(Color.white.opacity(0.94)))
    }
}

/// Deep pure-black fallback album sleeve set in Apple Garamond style.
struct PlaceholderArtworkView: View {
    let title: String
    let artist: String

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [
                    Color(white: 0.10),
                    Color(white: 0.04),
                    Color.black
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            VStack(spacing: 12) {
                Image(systemName: "music.note")
                    .font(.system(size: 56, weight: .ultraLight))
                    .foregroundStyle(Color.white.opacity(0.42))
                VStack(spacing: 4) {
                    Text(title)
                        .font(AppTypography.font(16, bold: true))
                        .foregroundStyle(.white.opacity(0.88))
                        .lineLimit(2)
                        .multilineTextAlignment(.center)
                    Text(artist)
                        .font(AppTypography.font(13.5, italic: true))
                        .foregroundStyle(.white.opacity(0.55))
                        .lineLimit(1)
                }
                .padding(.horizontal, 16)
            }
        }
    }
}
