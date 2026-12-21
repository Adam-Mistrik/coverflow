import AppKit
import SwiftUI

/// Renders a single album cover in 3D space with its classic glossy iOS 6 / iTunes
/// mirror floor reflection and 180-degree Y-axis flip to the tracklist back view.
struct CoverCardView: View {
    let album: Album
    let artworkImage: NSImage?
    let size: CGFloat
    let isCentered: Bool
    let isFlipped: Bool
    let dimming: Double
    let isAlbumPlaying: Bool
    let playingTrackID: String?
    let onTapCover: () -> Void
    let onDoubleTapCover: () -> Void
    let onFlipToggle: () -> Void
    let onSelectTrack: (Track) -> Void

    @ViewState private var isHovering = false

    private var flipAngle: Double {
        isFlipped && isCentered ? 180.0 : 0.0
    }

    var body: some View {
        VStack(spacing: 4) {
            // Main 3D Flippable Card
            ZStack {
                frontFace
                    .opacity(flipAngle < 90 ? 1 : 0)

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
            .frame(width: size, height: size)
            .rotation3DEffect(
                .degrees(flipAngle),
                axis: (x: 0, y: 1, z: 0),
                perspective: 0.48
            )
            .shadow(color: .black.opacity(isCentered ? 0.85 : 0.65), radius: isCentered ? 26 : 12, x: 0, y: 14)

            // Authentic Glossy Floor Mirror Reflection
            reflectionFace
                .frame(width: size, height: size * 0.44, alignment: .top)
                .clipped()
                .allowsHitTesting(false)
        }
        .onHover { hovering in
            isHovering = hovering
        }
    }

    private var frontFace: some View {
        ZStack {
            coverArtworkContent
                .frame(width: size, height: size)
                .clipped()

            // Classic subtle glossy top highlight (iOS 6 album jewel sheen)
            LinearGradient(
                colors: [
                    Color.white.opacity(0.16),
                    Color.white.opacity(0.03),
                    Color.clear
                ],
                startPoint: .top,
                endPoint: .center
            )
            .allowsHitTesting(false)

            // Side-angle overhead spotlight shading
            if dimming > 0.001 {
                Color.black.opacity(dimming)
                    .allowsHitTesting(false)
            }

            // Crisp specular edge border
            RoundedRectangle(cornerRadius: 3)
                .strokeBorder(
                    LinearGradient(
                        colors: [
                            Color.white.opacity(isCentered ? 0.34 : 0.16),
                            Color.white.opacity(0.05)
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    ),
                    lineWidth: 1
                )
                .allowsHitTesting(false)

            // Playing badge & iOS 6 (i) info flip button on centered cover
            if isCentered {
                VStack {
                    HStack {
                        if isAlbumPlaying {
                            HStack(spacing: 4) {
                                Image(systemName: "waveform")
                                    .font(.system(size: 10, weight: .bold))
                                Text("Hrá")
                                    .font(.system(size: 10, weight: .semibold))
                            }
                            .foregroundStyle(.white)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(
                                Capsule()
                                    .fill(Color(red: 0.16, green: 0.48, blue: 0.96).opacity(0.92))
                                    .shadow(color: .black.opacity(0.5), radius: 4, y: 2)
                            )
                        }
                        Spacer()
                    }
                    Spacer()
                    HStack {
                        Spacer()
                        Button(action: onFlipToggle) {
                            Image(systemName: "info.circle.fill")
                                .font(.system(size: 18, weight: .medium))
                                .foregroundStyle(.white.opacity(isHovering ? 0.95 : 0.58))
                                .shadow(color: .black.opacity(0.8), radius: 3, y: 1)
                        }
                        .buttonStyle(.plain)
                        .help("Otočiť album a zobraziť zoznam skladieb (Enter)")
                    }
                }
                .padding(10)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 3))
        .contentShape(Rectangle())
        .onTapGesture(count: 2) {
            onDoubleTapCover()
        }
        .onTapGesture(count: 1) {
            onTapCover()
        }
    }

    private var reflectionFace: some View {
        Group {
            if isFlipped && isCentered {
                RoundedRectangle(cornerRadius: 3)
                    .fill(
                        LinearGradient(
                            colors: [Color(white: 0.14), Color(white: 0.05)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .frame(width: size, height: size)
            } else {
                coverArtworkContent
                    .frame(width: size, height: size)
                    .clipped()
            }
        }
        .scaleEffect(x: 1, y: -1, anchor: .center)
        .overlay(Color.black.opacity(min(0.72, dimming + 0.12)))
        .mask(
            LinearGradient(
                stops: [
                    .init(color: .white.opacity(isCentered ? 0.36 : 0.25), location: 0.0),
                    .init(color: .white.opacity(0.11), location: 0.22),
                    .init(color: .clear, location: 0.44)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
        )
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

/// Classic iOS 6 / iPod dark glossy flipped album tracklist card.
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
            // Classic iOS 6 glossy dark header bar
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
                .frame(width: 40, height: 40)
                .clipShape(RoundedRectangle(cornerRadius: 3))
                .overlay(RoundedRectangle(cornerRadius: 3).strokeBorder(.white.opacity(0.22), lineWidth: 0.5))

                VStack(alignment: .leading, spacing: 2) {
                    Text(album.title)
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                    Text(album.artist)
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(Color(white: 0.72))
                        .lineLimit(1)
                    Text(album.subtitleSummary)
                        .font(.system(size: 10))
                        .foregroundStyle(Color(white: 0.50))
                        .lineLimit(1)
                }

                Spacer(minLength: 4)

                Button(action: onFlipBack) {
                    Image(systemName: "arrow.uturn.backward.circle.fill")
                        .font(.system(size: 18))
                        .foregroundStyle(Color(white: 0.76))
                }
                .buttonStyle(.plain)
                .help("Otočiť späť na obal")
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .background(
                LinearGradient(
                    colors: [
                        Color(white: 0.22),
                        Color(white: 0.13),
                        Color(white: 0.09)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
            )

            Divider()
                .background(Color.white.opacity(0.18))

            // Scrollable classic zebra-striped iOS tracklist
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
                                            .foregroundStyle(Color(red: 0.32, green: 0.68, blue: 1.0))
                                    } else {
                                        Text("\(track.trackNumber)")
                                            .font(.system(size: 11, weight: .medium).monospacedDigit())
                                            .foregroundStyle(Color(white: 0.50))
                                    }
                                }
                                .frame(width: 22, alignment: .trailing)

                                Text(track.title)
                                    .font(.system(size: 12, weight: isActive ? .semibold : .regular))
                                    .foregroundStyle(isActive ? Color(red: 0.45, green: 0.78, blue: 1.0) : .white.opacity(0.92))
                                    .lineLimit(1)

                                Spacer(minLength: 6)

                                Text(track.formattedDuration)
                                    .font(.system(size: 11).monospacedDigit())
                                    .foregroundStyle(Color(white: 0.56))
                            }
                            .padding(.horizontal, 12)
                            .padding(.vertical, 7)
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
        .background(Color(white: 0.07))
        .clipShape(RoundedRectangle(cornerRadius: 4))
        .overlay(
            RoundedRectangle(cornerRadius: 4)
                .strokeBorder(
                    LinearGradient(
                        colors: [Color.white.opacity(0.32), Color.white.opacity(0.08)],
                        startPoint: .top,
                        endPoint: .bottom
                    ),
                    lineWidth: 1
                )
        )
    }

    private func rowBackground(index: Int, isActive: Bool, isHovered: Bool) -> Color {
        if isActive {
            return Color(red: 0.14, green: 0.34, blue: 0.64).opacity(0.45)
        }
        if isHovered {
            return Color.white.opacity(0.11)
        }
        return index.isMultiple(of: 2) ? Color(white: 0.085) : Color(white: 0.115)
    }
}

/// Fallback glossy dark album sleeve when a local track or Apple Music album lacks artwork.
struct PlaceholderArtworkView: View {
    let title: String
    let artist: String

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [
                    Color(white: 0.20),
                    Color(white: 0.09),
                    Color(white: 0.05)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            VStack(spacing: 12) {
                Image(systemName: "music.note")
                    .font(.system(size: 56, weight: .ultraLight))
                    .foregroundStyle(
                        LinearGradient(
                            colors: [Color.white.opacity(0.55), Color.white.opacity(0.18)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                VStack(spacing: 3) {
                    Text(title)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.82))
                        .lineLimit(2)
                        .multilineTextAlignment(.center)
                    Text(artist)
                        .font(.system(size: 11))
                        .foregroundStyle(.white.opacity(0.50))
                        .lineLimit(1)
                }
                .padding(.horizontal, 16)
            }
        }
    }
}
