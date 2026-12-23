import AppKit
import SwiftUI
import UniformTypeIdentifiers

struct ContentView: View {
    @Bindable var viewModel: CoverFlowViewModel
    @FocusState private var isSearchFocused: Bool
    @ViewState private var isDropTargeted = false
    @ViewState private var eventMonitor: Any?

    var body: some View {
        ZStack(alignment: .top) {
            // Full-bleed edge-to-edge 3D Cover Flow stage with deep true black
            CoverFlowStageView(viewModel: viewModel)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .opacity(viewModel.focusedAlbum == nil ? 1.0 : 0.0)
                .allowsHitTesting(viewModel.focusedAlbum == nil)

            // Full-screen Apple Music-style Album + Live Lyrics Focus View (double-click on album)
            if let focused = viewModel.focusedAlbum {
                AlbumFocusView(viewModel: viewModel, album: focused, progress: viewModel.progress)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .transition(.opacity.combined(with: .scale(scale: 0.98)))
            }

            // Sliding Apple Music-style Synced Lyrics side panel (when in Cover Flow mode)
            if viewModel.showLyricsPanel && viewModel.focusedAlbum == nil {
                HStack {
                    Spacer()
                    LyricsOverlayView(viewModel: viewModel, progress: viewModel.progress)
                        .padding(.top, viewModel.isHUDHidden ? 18 : 114)
                        .padding(.bottom, 22)
                        .padding(.trailing, 18)
                }
                .transition(.move(edge: .trailing).combined(with: .opacity))
            }

            // Collapsible unified top HUD bar
            if !viewModel.isHUDHidden {
                UnifiedTopHUDView(viewModel: viewModel, isSearchFocused: $isSearchFocused)
                    .transition(.move(edge: .top).combined(with: .opacity))
            } else {
                HStack(spacing: 10) {
                    HiddenHUDRevealPill {
                        viewModel.toggleHUDVisibility()
                    }
                    if viewModel.focusedAlbum != nil {
                        Button {
                            viewModel.closeAlbumFocus()
                        } label: {
                            HStack(spacing: 4) {
                                Image(systemName: "chevron.left")
                                    .font(.system(size: 10.5, weight: .bold))
                                Text("CoverFlow")
                                    .font(.system(size: 12, weight: .semibold))
                            }
                            .foregroundStyle(.white.opacity(0.88))
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                            .appleLiquidGlass(in: Capsule(), clear: false, interactive: true)
                        }
                        .buttonStyle(.plain)
                        .help("Späť do Cover Flow (Esc)")
                    }
                    Spacer()
                }
                .padding(.leading, 80)
                .padding(.top, 10)
                .transition(.opacity)
            }

            // Transient playback error toast
            if let toast = viewModel.playbackToastMessage {
                VStack {
                    Spacer()
                    HStack(spacing: 10) {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .foregroundStyle(.yellow)
                        Text(toast)
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(.white)
                            .lineLimit(2)
                        Button("Nastavenia") {
                            viewModel.openPrivacyAutomationSettings()
                        }
                        .buttonStyle(ClassicGlossyButtonStyle(compact: true))
                        Button {
                            viewModel.playbackToastMessage = nil
                        } label: {
                            Image(systemName: "xmark")
                                .font(.system(size: 11, weight: .bold))
                                .foregroundStyle(.white.opacity(0.75))
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                    .background(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .fill(Color.black.opacity(0.92))
                    )
                    .shadow(color: .black.opacity(0.6), radius: 12, y: 6)
                    .padding(.bottom, 54)
                    .padding(.horizontal, 24)
                }
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }

            if isDropTargeted {
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .strokeBorder(Color.white.opacity(0.65), style: StrokeStyle(lineWidth: 2, dash: [8, 6]))
                    .background(Color.black.opacity(0.76))
                    .overlay {
                        VStack(spacing: 10) {
                            Image(systemName: "music.note.house.fill")
                                .font(.system(size: 46))
                                .foregroundStyle(.white)
                            Text("Pusti priečinok alebo audio súbory pre pridanie do CoverFlow")
                                .font(.system(size: 16, weight: .semibold))
                                .foregroundStyle(.white)
                        }
                    }
                    .padding(16)
                    .allowsHitTesting(false)
            }
        }
        .background(Color.black)
        .preferredColorScheme(.dark)
        .onDrop(of: [.fileURL], isTargeted: $isDropTargeted) { providers in
            handleDroppedProviders(providers)
        }
        .onAppear {
            installInputMonitors()
        }
        .onDisappear {
            if let monitor = eventMonitor {
                NSEvent.removeMonitor(monitor)
                eventMonitor = nil
            }
        }
    }

    private func installInputMonitors() {
        guard eventMonitor == nil else { return }
        eventMonitor = NSEvent.addLocalMonitorForEvents(matching: [.keyDown, .scrollWheel]) { event in
            if event.type == .scrollWheel {
                // Never hijack scroll wheel/trackpad when reading/scrolling tracklist, Lyrics, Focus View, or Now Playing!
                if viewModel.flippedAlbumID != nil
                    || viewModel.showNowPlayingSheet
                    || viewModel.showLyricsPanel
                    || viewModel.focusedAlbum != nil {
                    return event
                }

                let momentumEnded = (event.momentumPhase == .ended || event.momentumPhase == .cancelled)
                let touchActive = (event.phase == .began || event.phase == .changed)
                let momentumActive = (event.momentumPhase == .began || event.momentumPhase == .changed)

                let primaryDelta: CGFloat
                if abs(event.scrollingDeltaX) >= abs(event.scrollingDeltaY) {
                    primaryDelta = -event.scrollingDeltaX
                } else {
                    primaryDelta = -event.scrollingDeltaY
                }

                if momentumEnded {
                    viewModel.snapToNearestAlbum()
                    return nil
                }

                if abs(primaryDelta) > 0.05 {
                    let factor: CGFloat = event.hasPreciseScrollingDeltas ? 0.010 : 0.25
                    viewModel.applyScrollDelta(
                        primaryDelta * factor,
                        isPrecise: event.hasPreciseScrollingDeltas,
                        shouldSnapImmediately: false,
                        isGestureOrMomentumActive: touchActive || momentumActive
                    )
                }
                return nil
            }

            if event.type == .keyDown {
                let mods = event.modifierFlags.intersection([.command, .option, .control, .shift])

                // Command+F reveals HUD and focuses search bar
                if mods == .command, event.charactersIgnoringModifiers?.lowercased() == "f" {
                    if viewModel.isHUDHidden {
                        viewModel.toggleHUDVisibility()
                    }
                    isSearchFocused = true
                    return nil
                }

                // Let text input work normally inside Search field (except Escape to exit)
                if isSearchFocused {
                    if event.keyCode == 53 {
                        isSearchFocused = false
                        return nil
                    }
                    return event
                }

                // Option + Left/Right -> Seek -10s / +10s
                if mods == .option {
                    if event.keyCode == 123 {
                        viewModel.seekBy(delta: -10)
                        return nil
                    }
                    if event.keyCode == 124 {
                        viewModel.seekBy(delta: 10)
                        return nil
                    }
                }

                // Command + Left/Right -> Previous / Next track
                if mods == .command {
                    if event.keyCode == 123 {
                        viewModel.previousTrack()
                        return nil
                    }
                    if event.keyCode == 124 {
                        viewModel.nextTrack()
                        return nil
                    }
                }

                let noModifiers = mods.isEmpty

                switch event.keyCode {
                case 123 where noModifiers: // Left arrow -> previous album (only in CoverFlow)
                    if viewModel.focusedAlbum == nil {
                        viewModel.stepAlbum(by: -1)
                        return nil
                    }
                case 124 where noModifiers: // Right arrow -> next album (only in CoverFlow)
                    if viewModel.focusedAlbum == nil {
                        viewModel.stepAlbum(by: 1)
                        return nil
                    }
                case 49 where noModifiers: // Space -> Play / Pause
                    viewModel.togglePlayPause()
                    return nil
                case 36, 76: // Return / Enter -> Flip cover to tracklist
                    if noModifiers && viewModel.focusedAlbum == nil {
                        viewModel.toggleFlipCenteredAlbum()
                        return nil
                    }
                case 126 where noModifiers: // Up arrow -> Volume up
                    viewModel.volume = min(1.0, viewModel.volume + 0.08)
                    return nil
                case 125 where noModifiers: // Down arrow -> Volume down
                    viewModel.volume = max(0.0, viewModel.volume - 0.08)
                    return nil
                case 53: // Escape -> exit Focus View / close overlays / unflip / tuck vinyl
                    if viewModel.showNowPlayingSheet {
                        viewModel.showNowPlayingSheet = false
                        return nil
                    }
                    if viewModel.focusedAlbum != nil {
                        viewModel.closeAlbumFocus()
                        return nil
                    }
                    if viewModel.showLyricsPanel {
                        viewModel.toggleLyricsPanel()
                        return nil
                    }
                    if viewModel.flippedAlbumID != nil {
                        viewModel.toggleFlipCenteredAlbum()
                        return nil
                    }
                    if viewModel.vinylAlbumID != nil {
                        viewModel.toggleVinylCenteredAlbum()
                        return nil
                    }
                default:
                    break
                }

                if noModifiers, let key = event.charactersIgnoringModifiers?.lowercased() {
                    switch key {
                    case "i":
                        viewModel.toggleFlipCenteredAlbum()
                        return nil
                    case "v":
                        viewModel.toggleVinylCenteredAlbum()
                        return nil
                    case "l":
                        viewModel.toggleLyricsPanel()
                        return nil
                    case "h":
                        viewModel.toggleHUDVisibility()
                        return nil
                    case "n":
                        viewModel.showNowPlayingSheet.toggle()
                        return nil
                    case "s":
                        viewModel.isShuffled.toggle()
                        return nil
                    case "r":
                        viewModel.cycleRepeatMode()
                        return nil
                    case "m":
                        viewModel.volume = viewModel.volume > 0.01 ? 0 : 0.8
                        return nil
                    default:
                        break
                    }
                }
            }
            return event
        }
    }

    private func handleDroppedProviders(_ providers: [NSItemProvider]) -> Bool {
        let group = DispatchGroup()
        let collector = URLCollector()

        for provider in providers {
            guard provider.hasItemConformingToTypeIdentifier(UTType.fileURL.identifier) else { continue }
            group.enter()
            provider.loadItem(forTypeIdentifier: UTType.fileURL.identifier, options: nil) { item, _ in
                defer { group.leave() }
                if let data = item as? Data, let url = URL(dataRepresentation: data, relativeTo: nil) {
                    collector.append(url)
                } else if let url = item as? URL {
                    collector.append(url)
                }
            }
        }

        group.notify(queue: .main) {
            let urls = collector.all()
            if !urls.isEmpty {
                viewModel.addLocalURLs(urls)
            }
        }
        return true
    }
}

private final class URLCollector: @unchecked Sendable {
    private let lock = NSLock()
    private var urls: [URL] = []

    func append(_ url: URL) {
        lock.lock()
        urls.append(url)
        lock.unlock()
    }

    func all() -> [URL] {
        lock.lock()
        defer { lock.unlock() }
        return urls
    }
}
