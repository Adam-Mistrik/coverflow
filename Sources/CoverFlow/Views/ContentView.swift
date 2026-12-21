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
            // Full-bleed edge-to-edge 3D Cover Flow stage with dynamic ambient glow
            CoverFlowStageView(viewModel: viewModel)
                .frame(maxWidth: .infinity, maxHeight: .infinity)

            // Collapsible unified top glossy HUD bar (iPad Music Flow layout)
            if !viewModel.isHUDHidden {
                UnifiedTopHUDView(viewModel: viewModel, isSearchFocused: $isSearchFocused)
                    .transition(.move(edge: .top).combined(with: .opacity))
            } else {
                HStack {
                    HiddenHUDRevealPill {
                        viewModel.toggleHUDVisibility()
                    }
                    .padding(.leading, 80)
                    .padding(.top, 10)
                    Spacer()
                }
                .transition(.opacity)
            }

            // Transient playback error toast (e.g. if Apple Music permission needs approval)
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
                                .foregroundStyle(.white.opacity(0.7))
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                    .background(
                        RoundedRectangle(cornerRadius: 10)
                            .fill(Color.black.opacity(0.86))
                            .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(.white.opacity(0.22), lineWidth: 0.8))
                    )
                    .shadow(color: .black.opacity(0.6), radius: 12, y: 6)
                    .padding(.bottom, 54)
                    .padding(.horizontal, 24)
                }
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }

            if isDropTargeted {
                RoundedRectangle(cornerRadius: 14)
                    .strokeBorder(Color(red: 0.35, green: 0.72, blue: 1.0), style: StrokeStyle(lineWidth: 3, dash: [10, 6]))
                    .background(Color.black.opacity(0.64))
                    .overlay {
                        VStack(spacing: 10) {
                            Image(systemName: "music.note.house.fill")
                                .font(.system(size: 46))
                                .foregroundStyle(Color(red: 0.40, green: 0.76, blue: 1.0))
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
                // Don't hijack vertical scrolling inside a flipped album's tracklist or popover
                if (viewModel.flippedAlbumID != nil || viewModel.showNowPlayingSheet)
                    && abs(event.scrollingDeltaY) > abs(event.scrollingDeltaX) {
                    return event
                }
                let primaryDelta: CGFloat
                if abs(event.scrollingDeltaX) >= abs(event.scrollingDeltaY) {
                    primaryDelta = -event.scrollingDeltaX
                } else {
                    primaryDelta = -event.scrollingDeltaY
                }
                if abs(primaryDelta) > 0.1 {
                    let factor: CGFloat = event.hasPreciseScrollingDeltas ? 0.011 : 0.25
                    viewModel.applyScrollDelta(primaryDelta * factor)
                }
                return nil
            }

            if event.type == .keyDown {
                // Command+F reveals HUD and focuses search bar
                if event.modifierFlags.contains(.command), event.charactersIgnoringModifiers?.lowercased() == "f" {
                    if viewModel.isHUDHidden {
                        viewModel.toggleHUDVisibility()
                    }
                    isSearchFocused = true
                    return nil
                }

                // Allow typing when search field is focused (except Escape to exit search)
                if isSearchFocused {
                    if event.keyCode == 53 { // Escape
                        isSearchFocused = false
                        return nil
                    }
                    return event
                }

                let noModifiers = event.modifierFlags.intersection([.command, .option, .control]).isEmpty

                switch event.keyCode {
                case 123: // Left arrow
                    viewModel.stepAlbum(by: -1)
                    return nil
                case 124: // Right arrow
                    viewModel.stepAlbum(by: 1)
                    return nil
                case 49: // Space
                    viewModel.togglePlayPause()
                    return nil
                case 36, 76: // Return / Enter -> Flip cover to tracklist
                    viewModel.toggleFlipCenteredAlbum()
                    return nil
                case 34: // 'i' key -> Flip cover to tracklist
                    if noModifiers {
                        viewModel.toggleFlipCenteredAlbum()
                        return nil
                    }
                case 4: // 'h' key -> Hide/Show HUD bar
                    if noModifiers {
                        viewModel.toggleHUDVisibility()
                        return nil
                    }
                case 53: // Escape -> close Now Playing or unflip album
                    if viewModel.showNowPlayingSheet {
                        viewModel.showNowPlayingSheet = false
                        return nil
                    }
                    if viewModel.flippedAlbumID != nil {
                        viewModel.toggleFlipCenteredAlbum()
                        return nil
                    }
                case 126: // Up arrow -> volume up
                    viewModel.volume = min(1.0, viewModel.volume + 0.08)
                    return nil
                case 125: // Down arrow -> volume down
                    viewModel.volume = max(0.0, viewModel.volume - 0.08)
                    return nil
                default:
                    break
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
