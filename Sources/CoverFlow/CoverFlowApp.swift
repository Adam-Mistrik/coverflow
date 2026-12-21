import AppKit
import SwiftUI

final class CoverFlowAppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
        DispatchQueue.main.async {
            for window in NSApp.windows {
                window.backgroundColor = .black
                window.titlebarAppearsTransparent = true
                window.isMovableByWindowBackground = true
            }
        }
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        true
    }
}

@main
struct CoverFlowApp: App {
    @NSApplicationDelegateAdaptor(CoverFlowAppDelegate.self) var appDelegate
    @ViewState private var viewModel = CoverFlowViewModel()

    var body: some Scene {
        WindowGroup("CoverFlow") {
            ContentView(viewModel: viewModel)
                .frame(minWidth: 820, minHeight: 540)
        }
        .windowStyle(.hiddenTitleBar)
        .defaultSize(width: 1160, height: 700)
        .commands {
            CommandGroup(after: .newItem) {
                Button("Pridať priečinok s hudbou…") {
                    viewModel.openLocalFolderPicker()
                }
                .keyboardShortcut("o", modifiers: [.command])

                Button("Obnoviť knižnicu Apple Music") {
                    viewModel.selectedSource = .appleMusic
                    Task { await viewModel.refreshAppleMusicLibrary() }
                }
                .keyboardShortcut("r", modifiers: [.command])

                if !viewModel.savedLocalFolders.isEmpty {
                    Divider()
                    Button("Odstrániť uložené lokálne priečinky") {
                        viewModel.clearLocalFolders()
                    }
                }
            }

            CommandMenu("Prehrávanie") {
                Button(viewModel.isPlaying ? "Pozastaviť" : "Prehrať") {
                    viewModel.togglePlayPause()
                }
                Button("Ďalšia skladba") {
                    viewModel.nextTrack()
                }
                .keyboardShortcut(.rightArrow, modifiers: [.command])

                Button("Predchádzajúca skladba") {
                    viewModel.previousTrack()
                }
                .keyboardShortcut(.leftArrow, modifiers: [.command])

                Divider()

                Button("Otočiť obal (Zoznam skladieb)") {
                    viewModel.toggleFlipCenteredAlbum()
                }
                .keyboardShortcut("i", modifiers: [.command])
            }
        }
    }
}
