import SwiftUI

/// Full-bleed 3D Cover Flow stage fusing:
/// - Dynamic ambient artwork-extracted blurred color aura (iOS 17 Apple Music concept)
/// - Large commanding hero covers, dramatic 3D side wings & crisp mirror floor reflections (iPad Music Flow)
struct CoverFlowStageView: View {
    @Bindable var viewModel: CoverFlowViewModel
    @ViewState private var dragStartPosition: CGFloat?
    @ViewState private var isHoveringBottomEdge = false

    var body: some View {
        GeometryReader { geometry in
            let stageWidth = geometry.size.width
            let stageHeight = geometry.size.height
            let hudAllowance: CGFloat = viewModel.isHUDHidden ? 16 : 62
            let usableHeight = max(280, stageHeight - hudAllowance)
            let coverSize = min(max(220, usableHeight * 0.56), min(430, stageWidth * 0.38))
            let albums = viewModel.activeAlbums
            let palette = viewModel.activeAmbientPalette

            ZStack {
                // Dynamic blurred ambient artwork glow blended into a classic dark glossy stage
                stageBackdrop(palette: palette, coverSize: coverSize, stageHeight: stageHeight)

                if albums.isEmpty {
                    emptyStateView
                        .padding(.top, hudAllowance * 0.5)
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
                            .offset(x: transform.xOffset, y: coverSize * 0.16 + (viewModel.isHUDHidden ? 0 : 18))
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
                                let sensitivity = max(coverSize * 0.52, 115)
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
                                let sensitivity = max(coverSize * 0.52, 115)
                                let predictedDelta = -(value.predictedEndTranslation.width - value.translation.width) / (sensitivity * 1.45)
                                let projected = viewModel.scrollPosition + predictedDelta
                                let targetIdx = max(0, min(albums.count - 1, Int(projected.rounded())))
                                dragStartPosition = nil
                                viewModel.selectAlbum(at: targetIdx, animated: true)
                            }
                    )

                    // Centered Album / Artist caption layered cleanly over the bottom reflection + subtle edge scrubber
                    if let centered = viewModel.centeredAlbum {
                        VStack(spacing: 12) {
                            Spacer()
                            albumMetadataCaption(album: centered)
                            ClassicCoverFlowScrollbar(viewModel: viewModel)
                                .opacity(isHoveringBottomEdge ? 0.95 : 0.30)
                                .animation(.easeInOut(duration: 0.22), value: isHoveringBottomEdge)
                                .onHover { hovering in
                                    isHoveringBottomEdge = hovering
                                }
                        }
                        .padding(.bottom, 16)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                    }
                }
            }
        }
    }

    private func stageBackdrop(palette: AmbientPalette, coverSize: CGFloat, stageHeight: CGFloat) -> some View {
        ZStack {
            // Deep obsidian base
            Color(red: 0.02, green: 0.025, blue: 0.035)

            if viewModel.isAmbientGlowEnabled {
                // Lush iOS 17 Apple Music dynamic blurred album color aura
                RadialGradient(
                    colors: [
                        palette.primaryColor.opacity(0.62),
                        palette.secondaryColor.opacity(0.38),
                        Color.black.opacity(0.92)
                    ],
                    center: UnitPoint(x: 0.5, y: 0.48),
                    startRadius: 30,
                    endRadius: max(460, coverSize * 2.15)
                )

                // Soft atmospheric secondary bloom on left/right edges for cinematic depth
                LinearGradient(
                    colors: [
                        palette.secondaryColor.opacity(0.42),
                        Color.clear,
                        palette.primaryColor.opacity(0.28)
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            } else {
                // Classic pure pitch-black stage with subtle overhead spotlight
                Color.black
                RadialGradient(
                    colors: [
                        Color.white.opacity(0.08),
                        Color.white.opacity(0.02),
                        Color.clear
                    ],
                    center: UnitPoint(x: 0.5, y: 0.45),
                    startRadius: 20,
                    endRadius: max(280, coverSize * 1.55)
                )
            }

            // Dark glossy vignette framing the edges & grounding the reflection floor
            VStack(spacing: 0) {
                LinearGradient(
                    colors: [Color.black.opacity(0.50), Color.clear],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .frame(height: stageHeight * 0.20)

                Spacer()

                LinearGradient(
                    colors: [
                        Color.clear,
                        Color.black.opacity(0.55),
                        Color.black.opacity(0.92)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .frame(height: stageHeight * 0.36)
            }
        }
        .animation(.easeInOut(duration: 0.65), value: palette)
        .ignoresSafeArea()
    }

    private func albumMetadataCaption(album: Album) -> some View {
        let isCenteredPlaying = (viewModel.currentPlayingAlbum?.id == album.id)
        let activeTrack = isCenteredPlaying ? viewModel.currentTrack : nil

        return VStack(spacing: 3) {
            HStack(spacing: 6) {
                Text(album.title)
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(.white)
                    .shadow(color: .black.opacity(0.9), radius: 5, y: 1)
                    .lineLimit(1)

                if album.isExplicit {
                    ExplicitBadgeView()
                }
            }

            Text(album.artist)
                .font(.system(size: 13.5, weight: .medium))
                .foregroundStyle(Color.white.opacity(0.76))
                .shadow(color: .black.opacity(0.85), radius: 4, y: 1)
                .lineLimit(1)

            HStack(spacing: 8) {
                if let activeTrack {
                    HStack(spacing: 4) {
                        Image(systemName: viewModel.isPlaying ? "waveform" : "pause.fill")
                            .font(.system(size: 9.5, weight: .bold))
                            .foregroundStyle(Color(red: 0.45, green: 0.78, blue: 1.0))
                        Text(activeTrack.title)
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(Color.white.opacity(0.82))
                            .lineLimit(1)
                    }
                } else {
                    Text(album.subtitleSummary)
                        .font(.system(size: 11))
                        .foregroundStyle(Color.white.opacity(0.48))
                }

                if !viewModel.activeAlbums.isEmpty {
                    Text("\(viewModel.currentIndex + 1) / \(viewModel.activeAlbums.count)")
                        .font(.system(size: 10, weight: .medium).monospacedDigit())
                        .foregroundStyle(Color.white.opacity(0.46))
                        .padding(.horizontal, 6)
                        .padding(.vertical, 1.5)
                        .background(Capsule().fill(Color.white.opacity(0.08)))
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
                    .foregroundStyle(Color(white: 0.76))
            } else if !viewModel.searchQuery.isEmpty {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 40, weight: .light))
                    .foregroundStyle(Color(white: 0.48))
                Text("Nenašli sa žiadne albumy pre „\(viewModel.searchQuery)“")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.90))
                Button("Vymazať hľadanie") {
                    viewModel.searchQuery = ""
                }
                .buttonStyle(ClassicGlossyButtonStyle())
            } else if viewModel.selectedSource == .local {
                Image(systemName: "music.note.house.fill")
                    .font(.system(size: 48, weight: .light))
                    .foregroundStyle(Color(white: 0.50))
                Text("Pridaj priečinok s tvojou hudbou")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(.white)
                Text("Podporuje MP3, M4A, FLAC, WAV a AIFF — alebo priečinok jednoducho potiahni do okna.")
                    .font(.system(size: 12.5))
                    .foregroundStyle(Color(white: 0.64))
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: 400)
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
                    .foregroundStyle(Color(white: 0.52))
                Text("Prepojenie s Apple Music")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(.white)
                if let err = viewModel.appleMusicErrorMessage {
                    Text(err)
                        .font(.system(size: 12.5))
                        .foregroundStyle(Color(red: 1.0, green: 0.68, blue: 0.60))
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: 460)
                } else {
                    Text("Načítaj albumy a obaly priamo z tvojej knižnice v macOS apke Hudba.")
                        .font(.system(size: 12.5))
                        .foregroundStyle(Color(white: 0.64))
                }
                HStack(spacing: 10) {
                    Button {
                        Task { await viewModel.refreshAppleMusicLibrary() }
                    } label: {
                        Label("Načítať Apple Music", systemImage: "arrow.clockwise")
                    }
                    .buttonStyle(ClassicGlossyButtonStyle(accent: true))

                    Button {
                        viewModel.openAppleMusicApp()
                    } label: {
                        Label("Otvoriť Hudbu", systemImage: "music.note")
                    }
                    .buttonStyle(ClassicGlossyButtonStyle())

                    Button {
                        viewModel.openPrivacyAutomationSettings()
                    } label: {
                        Label("Nastavenia súkromia", systemImage: "lock.shield")
                    }
                    .buttonStyle(ClassicGlossyButtonStyle())

                    Button("Ukážka") {
                        viewModel.selectedSource = .demo
                    }
                    .buttonStyle(ClassicGlossyButtonStyle())
                }
            }
        }
        .padding(32)
    }
}
