import SwiftUI

/// The pitch-black glossy 3D Cover Flow stage with overhead spotlight,
/// virtualized visible covers (renders ±9 covers around scrollPosition for 120fps performance),
/// click-to-center, click-center-to-flip, and smooth horizontal drag physics.
struct CoverFlowStageView: View {
    @Bindable var viewModel: CoverFlowViewModel
    @ViewState private var dragStartPosition: CGFloat?

    var body: some View {
        GeometryReader { geometry in
            let stageWidth = geometry.size.width
            let stageHeight = geometry.size.height
            let coverSize = min(max(185, stageHeight * 0.50), min(340, stageWidth * 0.34))
            let albums = viewModel.activeAlbums

            ZStack {
                // Authentic pitch-black iOS 6 / iTunes glossy floor stage
                stageBackdrop(coverSize: coverSize, stageHeight: stageHeight)

                if albums.isEmpty {
                    emptyStateView
                } else {
                    let centerApprox = Int(viewModel.scrollPosition.rounded())
                    let lower = max(0, centerApprox - 9)
                    let upper = min(albums.count - 1, centerApprox + 9)

                    ZStack {
                        ForEach(lower...upper, id: \.self) { index in
                            let album = albums[index]
                            let delta = CGFloat(index) - viewModel.scrollPosition
                            let transform = CoverFlowLayoutMath.transform(for: delta, coverSize: coverSize)
                            let isCentered = (index == viewModel.currentIndex && abs(delta) < 0.35)
                            let isAlbumPlaying = viewModel.isPlaying && viewModel.currentPlayingAlbum?.id == album.id

                            CoverCardView(
                                album: album,
                                artworkImage: viewModel.artworkImage(for: album),
                                size: coverSize,
                                isCentered: isCentered,
                                isFlipped: viewModel.isAlbumFlipped(album),
                                dimming: transform.dimming,
                                isAlbumPlaying: isAlbumPlaying,
                                playingTrackID: viewModel.currentTrack?.id,
                                onTapCover: {
                                    if isCentered {
                                        viewModel.toggleFlipCenteredAlbum()
                                    } else {
                                        viewModel.selectAlbum(at: index, animated: true)
                                    }
                                },
                                onDoubleTapCover: {
                                    viewModel.selectAlbum(at: index, animated: true)
                                    viewModel.playAlbum(album)
                                },
                                onFlipToggle: {
                                    viewModel.toggleFlipCenteredAlbum()
                                },
                                onSelectTrack: { track in
                                    viewModel.playAlbum(album, startingAt: track)
                                }
                            )
                            .scaleEffect(transform.scale)
                            .rotation3DEffect(
                                .degrees(transform.angleDegrees),
                                axis: (x: 0, y: 1, z: 0),
                                anchor: .center,
                                anchorZ: 0,
                                perspective: 0.42
                            )
                            .offset(x: transform.xOffset, y: coverSize * 0.14)
                            .opacity(transform.opacity)
                            .zIndex(transform.zIndex)
                        }
                    }
                    .frame(width: stageWidth, height: stageHeight)
                    .contentShape(Rectangle())
                    .gesture(
                        DragGesture(minimumDistance: 10)
                            .onChanged { value in
                                if dragStartPosition == nil {
                                    dragStartPosition = viewModel.scrollPosition
                                    viewModel.flippedAlbumID = nil
                                }
                                guard let start = dragStartPosition else { return }
                                let sensitivity = max(coverSize * 0.55, 110)
                                let rawTarget = start - (value.translation.width / sensitivity)
                                let clamped = max(0, min(CGFloat(albums.count - 1), rawTarget))
                                viewModel.scrollPosition = clamped
                                let nearest = Int(clamped.rounded())
                                if nearest != viewModel.currentIndex {
                                    viewModel.currentIndex = nearest
                                    viewModel.prefetchVisibleAppleMusicArtwork()
                                }
                            }
                            .onEnded { value in
                                let sensitivity = max(coverSize * 0.55, 110)
                                let predictedDelta = -(value.predictedEndTranslation.width - value.translation.width) / (sensitivity * 1.45)
                                let projected = viewModel.scrollPosition + predictedDelta
                                let targetIdx = max(0, min(albums.count - 1, Int(projected.rounded())))
                                dragStartPosition = nil
                                viewModel.selectAlbum(at: targetIdx, animated: true)
                            }
                    )

                    // Classic centered Album Title & Artist caption below reflection
                    if let centered = viewModel.centeredAlbum {
                        VStack(spacing: 4) {
                            Spacer()
                            albumMetadataCaption(album: centered)
                                .padding(.bottom, 16)
                        }
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .allowsHitTesting(true)
                    }
                }
            }
        }
    }

    private func stageBackdrop(coverSize: CGFloat, stageHeight: CGFloat) -> some View {
        ZStack {
            Color.black

            // Classic subtle overhead radial glow behind the focused album
            RadialGradient(
                colors: [
                    Color.white.opacity(0.085),
                    Color.white.opacity(0.02),
                    Color.clear
                ],
                center: UnitPoint(x: 0.5, y: 0.44),
                startRadius: 20,
                endRadius: max(260, coverSize * 1.45)
            )

            // Subtle glossy floor horizon sheen
            VStack(spacing: 0) {
                Spacer()
                LinearGradient(
                    colors: [
                        Color.white.opacity(0.045),
                        Color.white.opacity(0.01),
                        Color.black
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .frame(height: stageHeight * 0.34)
            }
        }
        .ignoresSafeArea()
    }

    private func albumMetadataCaption(album: Album) -> some View {
        VStack(spacing: 3) {
            Text(album.title)
                .font(.system(size: 16, weight: .bold))
                .foregroundStyle(.white)
                .shadow(color: .black, radius: 4, y: 1)
                .lineLimit(1)

            Text(album.artist)
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(Color(white: 0.68))
                .shadow(color: .black, radius: 3, y: 1)
                .lineLimit(1)

            HStack(spacing: 10) {
                Text(album.subtitleSummary)
                    .font(.system(size: 11))
                    .foregroundStyle(Color(white: 0.46))

                if !viewModel.activeAlbums.isEmpty {
                    Text("\(viewModel.currentIndex + 1) / \(viewModel.activeAlbums.count)")
                        .font(.system(size: 10, weight: .medium).monospacedDigit())
                        .foregroundStyle(Color(white: 0.42))
                        .padding(.horizontal, 6)
                        .padding(.vertical, 1.5)
                        .background(Capsule().fill(Color.white.opacity(0.07)))
                }
            }
            .padding(.top, 1)
        }
        .padding(.horizontal, 24)
    }

    private var emptyStateView: some View {
        VStack(spacing: 16) {
            if viewModel.isScanningLocal || viewModel.isLoadingAppleMusic {
                ProgressView()
                    .controlSize(.large)
                    .tint(.white)
                Text(viewModel.statusMessage ?? "Načítavam…")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(Color(white: 0.72))
            } else if !viewModel.searchQuery.isEmpty {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 40, weight: .light))
                    .foregroundStyle(Color(white: 0.42))
                Text("Nenašli sa žiadne albumy pre „\(viewModel.searchQuery)“")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.85))
                Button("Vymazať hľadanie") {
                    viewModel.searchQuery = ""
                }
                .buttonStyle(ClassicGlossyButtonStyle())
            } else if viewModel.selectedSource == .local {
                Image(systemName: "music.note.house.fill")
                    .font(.system(size: 48, weight: .light))
                    .foregroundStyle(Color(white: 0.45))
                Text("Pridaj priečinok s tvojou hudbou")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(.white)
                Text("Podporuje MP3, M4A, FLAC, WAV a AIFF — alebo priečinok jednoducho potiahni do okna.")
                    .font(.system(size: 12))
                    .foregroundStyle(Color(white: 0.58))
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: 380)
                HStack(spacing: 12) {
                    Button {
                        viewModel.openLocalFolderPicker()
                    } label: {
                        Label("Vybrať priečinok", systemImage: "folder.badge.plus")
                    }
                    .buttonStyle(ClassicGlossyButtonStyle(accent: true))

                    Button("Zobraziť ukážku") {
                        viewModel.selectedSource = .demo
                    }
                    .buttonStyle(ClassicGlossyButtonStyle())
                }
            } else if viewModel.selectedSource == .appleMusic {
                Image(systemName: "music.note.list")
                    .font(.system(size: 48, weight: .light))
                    .foregroundStyle(Color(white: 0.45))
                Text("Pripojenie na Apple Music")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(.white)
                if let err = viewModel.appleMusicErrorMessage {
                    Text(err)
                        .font(.system(size: 12))
                        .foregroundStyle(Color(red: 1.0, green: 0.62, blue: 0.56))
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: 420)
                } else {
                    Text("Načítaj albumy zo svojej knižnice v macOS apke Hudba.")
                        .font(.system(size: 12))
                        .foregroundStyle(Color(white: 0.58))
                }
                HStack(spacing: 12) {
                    Button {
                        Task { await viewModel.refreshAppleMusicLibrary() }
                    } label: {
                        Label("Načítať Apple Music", systemImage: "arrow.clockwise")
                    }
                    .buttonStyle(ClassicGlossyButtonStyle(accent: true))

                    Button("Zobraziť ukážku") {
                        viewModel.selectedSource = .demo
                    }
                    .buttonStyle(ClassicGlossyButtonStyle())
                }
            }
        }
        .padding(32)
    }
}
