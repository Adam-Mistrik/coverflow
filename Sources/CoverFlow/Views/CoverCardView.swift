import AppKit
import SwiftUI

/// Renders a single album cover in 3D space with modern-glossy rounded corners,
/// realistic floor mirror reflection, and 180-degree Y-axis flip to the tracklist card.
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

    private let cornerRadius: CGFloat = 8

    private var flipAngle: Double {
        isFlipped && isCentered ? 180.0 : 0.0
    }

    var body: some View {
        VStack(spacing: 3) {
            // Main 3D Flippable Hero Cover
            ZStack {
                frontFace
                    .opacity(flipAngle < 90 ? 1 : 0)

                AlbumTracklistBackView(
                    album: album,
                    artworkImage: artworkImage,
                    size: size,
                    cornerRadius: cornerRadius,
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
            .shadow(
                color: .black.opacity(isCentered ? 0.78 : 0.58),
                radius: isCentered ? 32 : 14,
                x: 0,
                y: isCentered ? 18 : 10
            )

            // Seamless Glossy Mirror Floor Reflection
            reflectionFace
                .frame(width: size, height: size * 0.46, alignment: .top)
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

            // Subtle Apple glossy top reflection sheen
            LinearGradient(
                colors: [
                    Color.white.opacity(0.15),
                    Color.white.opacity(0.02),
                    Color.clear
                ],
                startPoint: .top,
                endPoint: .center
            )
            .allowsHitTesting(false)

            // Side-angle overhead spotlight depth shading
            if dimming > 0.001 {
                Color.black.opacity(dimming)
                    .allowsHitTesting(false)
            }

            // Crisp luminous glass rim
            RoundedRectangle(cornerRadius: cornerRadius)
                .strokeBorder(
                    LinearGradient(
                        colors: [
                            Color.white.opacity(isCentered ? 0.38 : 0.18),
                            Color.white.opacity(0.06)
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    ),
                    lineWidth: 1
                )
                .allowsHitTesting(false)

            // Subtle Playing badge & (i) flip button on centered cover
            if isCentered {
                VStack {
                    HStack {
                        if isAlbumPlaying {
                            HStack(spacing: 5) {
                                Image(systemName: "waveform")
                                    .font(.system(size: 10, weight: .bold))
                                Text("Hrá")
                                    .font(.system(size: 10, weight: .semibold))
                            }
                            .foregroundStyle(.white)
                            .padding(.horizontal, 9)
                            .padding(.vertical, 4)
                            .background(
                                Capsule()
                                    .fill(Color.black.opacity(0.55))
                                    .overlay(Capsule().strokeBorder(.white.opacity(0.25), lineWidth: 0.7))
                            )
                        }
                        Spacer()
                    }
                    Spacer()
                    HStack {
                        Spacer()
                        Button(action: onFlipToggle) {
                            Image(systemName: "info.circle.fill")
                                .font(.system(size: 20, weight: .medium))
                                .foregroundStyle(.white.opacity(isHovering ? 0.94 : 0.48))
                                .shadow(color: .black.opacity(0.75), radius: 4, y: 1)
                        }
                        .buttonStyle(.plain)
                        .help("Otočiť album a zobraziť zoznam skladieb (Enter)")
                    }
                }
                .padding(12)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: cornerRadius))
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
                RoundedRectangle(cornerRadius: cornerRadius)
                    .fill(
                        LinearGradient(
                            colors: [Color(white: 0.16), Color(white: 0.04)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .frame(width: size, height: size)
            } else {
                coverArtworkContent
                    .frame(width: size, height: size)
                    .clipped()
                    .clipShape(RoundedRectangle(cornerRadius: cornerRadius))
            }
        }
        .scaleEffect(x: 1, y: -1, anchor: .center)
        .overlay(Color.black.opacity(min(0.68, dimming + 0.10)))
        .mask(
            LinearGradient(
                stops: [
                    .init(color: .white.opacity(isCentered ? 0.36 : 0.28), location: 0.0),
                    .init(color: .white.opacity(0.12), location: 0.22),
                    .init(color: .clear, location: 0.45)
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

/// Classic iOS / iPad glossy dark flipped album tracklist card.
struct AlbumTracklistBackView: View {
    let album: Album
    let artworkImage: NSImage?
    let size: CGFloat
    let cornerRadius: CGFloat
    let playingTrackID: String?
    let isPlaying: Bool
    let onSelectTrack: (Track) -> Void
    let onFlipBack: () -> Void

    @ViewState private var hoveredTrackID: String?

    var body: some View {
        VStack(spacing: 0) {
            // Glossy dark translucent header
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
                .clipShape(RoundedRectangle(cornerRadius: 5))
                .overlay(RoundedRectangle(cornerRadius: 5).strokeBorder(.white.opacity(0.24), lineWidth: 0.6))

                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 5) {
                        Text(album.title)
                            .font(.system(size: 13.5, weight: .bold))
                            .foregroundStyle(.white)
                            .lineLimit(1)
                        if album.isExplicit {
                            ExplicitBadgeView()
                        }
                    }
                    Text(album.artist)
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundStyle(Color(white: 0.74))
                        .lineLimit(1)
                    Text(album.subtitleSummary)
                        .font(.system(size: 10))
                        .foregroundStyle(Color(white: 0.50))
                        .lineLimit(1)
                }

                Spacer(minLength: 4)

                Button(action: onFlipBack) {
                    Image(systemName: "arrow.uturn.backward.circle.fill")
                        .font(.system(size: 19))
                        .foregroundStyle(Color(white: 0.76))
                }
                .buttonStyle(.plain)
                .help("Otočiť späť na obal")
            }
            .padding(.horizontal, 13)
            .padding(.vertical, 11)
            .background(
                LinearGradient(
                    colors: [
                        Color(white: 0.22).opacity(0.95),
                        Color(white: 0.12).opacity(0.96),
                        Color(white: 0.08).opacity(0.98)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
            )

            Divider()
                .background(Color.white.opacity(0.18))

            // Scrollable zebra-striped tracklist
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
                                            .foregroundStyle(Color(red: 0.36, green: 0.72, blue: 1.0))
                                    } else {
                                        Text("\(track.trackNumber)")
                                            .font(.system(size: 11, weight: .medium).monospacedDigit())
                                            .foregroundStyle(Color(white: 0.48))
                                    }
                                }
                                .frame(width: 22, alignment: .trailing)

                                Text(track.title)
                                    .font(.system(size: 12.5, weight: isActive ? .semibold : .regular))
                                    .foregroundStyle(isActive ? Color(red: 0.48, green: 0.80, blue: 1.0) : .white.opacity(0.93))
                                    .lineLimit(1)

                                if track.isExplicit {
                                    ExplicitBadgeView()
                                }

                                Spacer(minLength: 6)

                                Text(track.formattedDuration)
                                    .font(.system(size: 11).monospacedDigit())
                                    .foregroundStyle(Color(white: 0.56))
                            }
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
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
        .background(Color(white: 0.06).opacity(0.94))
        .clipShape(RoundedRectangle(cornerRadius: cornerRadius))
        .overlay(
            RoundedRectangle(cornerRadius: cornerRadius)
                .strokeBorder(
                    LinearGradient(
                        colors: [Color.white.opacity(0.35), Color.white.opacity(0.10)],
                        startPoint: .top,
                        endPoint: .bottom
                    ),
                    lineWidth: 1
                )
        )
    }

    private func rowBackground(index: Int, isActive: Bool, isHovered: Bool) -> Color {
        if isActive {
            return Color(red: 0.16, green: 0.38, blue: 0.72).opacity(0.45)
        }
        if isHovered {
            return Color.white.opacity(0.11)
        }
        return index.isMultiple(of: 2) ? Color(white: 0.085) : Color(white: 0.115)
    }
}

/// Authentic Apple Music Explicit [E] badge seen in the iOS 17 Cover Flow reference.
struct ExplicitBadgeView: View {
    var body: some View {
        Text("E")
            .font(.system(size: 8.5, weight: .bold))
            .foregroundStyle(Color.black.opacity(0.85))
            .padding(.horizontal, 4)
            .padding(.vertical, 1)
            .background(
                RoundedRectangle(cornerRadius: 2.5)
                    .fill(Color.white.opacity(0.68))
            )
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
                    Color(white: 0.22),
                    Color(white: 0.10),
                    Color(white: 0.05)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            VStack(spacing: 12) {
                Image(systemName: "music.note")
                    .font(.system(size: 58, weight: .ultraLight))
                    .foregroundStyle(
                        LinearGradient(
                            colors: [Color.white.opacity(0.58), Color.white.opacity(0.18)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                VStack(spacing: 3) {
                    Text(title)
                        .font(.system(size: 13.5, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.84))
                        .lineLimit(2)
                        .multilineTextAlignment(.center)
                    Text(artist)
                        .font(.system(size: 11.5))
                        .foregroundStyle(.white.opacity(0.52))
                        .lineLimit(1)
                }
                .padding(.horizontal, 16)
            }
        }
    }
}
