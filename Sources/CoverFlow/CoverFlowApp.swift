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
                .frame(minWidth: 960, minHeight: 560)
        }
        .windowStyle(.hiddenTitleBar)
        .defaultSize(width: 1240, height: 740)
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

            CommandMenu("Zobrazenie") {
                Button(viewModel.isHUDHidden ? "Zobraziť ovládaciu lištu" : "Skryť ovládaciu lištu") {
                    viewModel.toggleHUDVisibility()
                }
                .keyboardShortcut("h", modifiers: [.command, .shift])

                Button(viewModel.showLyricsPanel ? "Skryť text piesne" : "Zobraziť text piesne") {
                    viewModel.toggleLyricsPanel()
                }
                .keyboardShortcut("l", modifiers: [.command])

                Button(viewModel.vinylAlbumID != nil ? "Zasunúť vinyl" : "Vytiahnuť vinyl z obalu") {
                    viewModel.toggleVinylCenteredAlbum()
                }
                .keyboardShortcut("v", modifiers: [.command, .shift])

                Button(viewModel.isAmbientGlowEnabled ? "Prepnúť na klasické čierne pozadie" : "Zapnúť ambientné pozadie podľa obalu") {
                    withAnimation(.easeInOut(duration: 0.45)) {
                        viewModel.isAmbientGlowEnabled.toggle()
                    }
                }
                .keyboardShortcut("g", modifiers: [.command])

                Button("Now Playing") {
                    viewModel.showNowPlayingSheet.toggle()
                }
                .keyboardShortcut("p", modifiers: [.command, .shift])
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

                Button("Posunúť dopredu o 10 s") {
                    viewModel.seekBy(delta: 10)
                }
                .keyboardShortcut(.rightArrow, modifiers: [.option])

                Button("Posunúť dozadu o 10 s") {
                    viewModel.seekBy(delta: -10)
                }
                .keyboardShortcut(.leftArrow, modifiers: [.option])

                Divider()

                Button("Otočiť obal (Zoznam skladieb)") {
                    viewModel.toggleFlipCenteredAlbum()
                }
                .keyboardShortcut("i", modifiers: [.command])
            }
        }
    }
}
