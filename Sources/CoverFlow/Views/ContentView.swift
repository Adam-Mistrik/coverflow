import AppKit
import SwiftUI
import UniformTypeIdentifiers

struct ContentView: View {
    @Bindable var viewModel: CoverFlowViewModel
    @FocusState private var isSearchFocused: Bool
    @ViewState private var isDropTargeted = false
    @ViewState private var eventMonitor: Any?

    var body: some View {
        ZStack {
            VStack(spacing: 0) {
                TopToolbarView(viewModel: viewModel, isSearchFocused: $isSearchFocused)

                CoverFlowStageView(viewModel: viewModel)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)

                ClassicPlaybackDockView(viewModel: viewModel)
            }
            .background(Color.black)

            if isDropTargeted {
                RoundedRectangle(cornerRadius: 12)
                    .strokeBorder(Color(red: 0.35, green: 0.72, blue: 1.0), style: StrokeStyle(lineWidth: 3, dash: [10, 6]))
                    .background(Color.black.opacity(0.62))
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
                // Don't hijack vertical scrolling inside a flipped album's tracklist
                if viewModel.flippedAlbumID != nil && abs(event.scrollingDeltaY) > abs(event.scrollingDeltaX) {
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
                // Command+F focuses search bar
                if event.modifierFlags.contains(.command), event.charactersIgnoringModifiers?.lowercased() == "f" {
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
                case 34: // 'i' key -> Flip cover to tracklist (classic iOS info)
                    if event.modifierFlags.intersection([.command, .option, .control]).isEmpty {
                        viewModel.toggleFlipCenteredAlbum()
                        return nil
                    }
                case 53: // Escape -> unflip album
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
