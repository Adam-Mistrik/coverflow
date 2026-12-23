import AppKit
import Foundation
import Observation
import SwiftUI

/// Isolated observable model strictly for high-frequency playback timeline ticks.
/// Keeping `currentTime` out of `CoverFlowViewModel` guarantees the 3D Cover Flow stage
/// never re-layouts when the scrubber ticks or pauses.
@MainActor
@Observable
public final class PlaybackProgress {
    public var currentTime: TimeInterval = 0
    public var duration: TimeInterval = 0

    public init() {}
}

@MainActor
@Observable
public final class CoverFlowViewModel {
    // Isolated timeline progress
    public let progress = PlaybackProgress()

    // Library sources
    public var selectedSource: LibrarySource = .demo {
        didSet {
            guard oldValue != selectedSource else { return }
            flippedAlbumID = nil
            vinylAlbumID = nil
            searchQuery = ""
            if selectedSource == .appleMusic && appleMusicAlbums.isEmpty && !isLoadingAppleMusic {
                Task { await refreshAppleMusicLibrary() }
            }
            clampSelection()
            prefetchVisibleAppleMusicArtwork()
        }
    }

    public private(set) var demoAlbums: [Album] = []
    public private(set) var localAlbums: [Album] = []
    public private(set) var appleMusicAlbums: [Album] = []
    public private(set) var savedLocalFolders: [URL] = []

    public var searchQuery: String = "" {
        didSet {
            if oldValue != searchQuery {
                flippedAlbumID = nil
                vinylAlbumID = nil
                clampSelection()
                prefetchVisibleAppleMusicArtwork()
            }
        }
    }

    // Navigation & Cover Flow animation state
    public var scrollPosition: CGFloat = 0
    public var currentIndex: Int = 0
    public var flippedAlbumID: String? = nil
    public var vinylAlbumID: String? = nil

    // UI chrome state
    public var isHUDHidden: Bool = false
    public var isAmbientGlowEnabled: Bool = true
    public var showNowPlayingSheet: Bool = false
    public var focusedAlbum: Album? = nil
    public var showLyricsPanel: Bool = false {
        didSet {
            if showLyricsPanel {
                loadLyricsForActiveTrack()
            }
        }
    }

    // Lyrics state
    public private(set) var currentLyrics: SongLyrics? = nil
    public private(set) var isLoadingLyrics: Bool = false
    public private(set) var lyricsTrackTitle: String? = nil
    private var lyricsTask: Task<Void, Never>?

    // Loading & status banners
    public var isScanningLocal: Bool = false
    public var isLoadingAppleMusic: Bool = false
    public var statusMessage: String? = nil
    public var appleMusicErrorMessage: String? = nil
    public var playbackToastMessage: String? = nil

    // Playback state (low-frequency properties only)
    public var currentTrack: Track? = nil {
        didSet {
            if oldValue?.id != currentTrack?.id {
                if showLyricsPanel || focusedAlbum != nil {
                    loadLyricsForActiveTrack()
                } else {
                    currentLyrics = nil
                    lyricsTrackTitle = nil
                }
            }
        }
    }
    public var currentPlayingAlbum: Album? = nil
    public var isPlaying: Bool = false
    public var volume: Double = 0.8 {
        didSet {
            playerEngine.volume = volume
        }
    }
    public var isShuffled: Bool = false
    public var repeatMode: RepeatMode = .off

    // Caches for silky 120fps scrolling
    public private(set) var artworkImages: [String: NSImage] = [:]
    public private(set) var ambientThumbnails: [String: NSImage] = [:]
    public private(set) var ambientPalettes: [String: AmbientPalette] = [:]

    private let scanner = LocalLibraryScanner()
    private let appleMusicBridge = AppleMusicBridge()
    private let lyricsService: LyricsService
    private let playerEngine: AudioPlayerEngine
    private let foldersDefaultsKey = "CoverFlow.SavedLocalFolders"
    private var artworkFetchInFlight: Set<String> = []
    private var scrollSnapTask: Task<Void, Never>?
    private var libraryChangeObserver: NSObjectProtocol?

    public init() {
        self.lyricsService = LyricsService(appleMusicBridge: appleMusicBridge)
        self.playerEngine = AudioPlayerEngine(appleMusicBridge: appleMusicBridge)
        self.demoAlbums = DemoLibraryProvider.makeDemoAlbums()

        for album in demoAlbums {
            cacheArtworkAndPalette(for: album)
        }

        let initialIdx = min(2, max(0, demoAlbums.count - 1))
        self.currentIndex = initialIdx
        self.scrollPosition = CGFloat(initialIdx)

        setupPlayerCallbacks()
        observeAppleMusicLibraryChanges()
        loadSavedLocalFolders()

        if savedLocalFolders.isEmpty {
            Task { await silentStartupAppleMusicLoad() }
        }
    }

    private func cacheArtworkAndPalette(for album: Album) {
        if let data = album.artworkData, let img = NSImage(data: data) {
            artworkImages[album.id] = img
            ambientThumbnails[album.id] = ArtworkColorExtractor.makeAmbientThumbnail(from: img)
            ambientPalettes[album.id] = ArtworkColorExtractor.extractPalette(from: img)
        }
    }

    private func setupPlayerCallbacks() {
        playerEngine.onStateChanged = { [weak self] in
            guard let self else { return }
            self.currentTrack = self.playerEngine.currentTrack
            self.currentPlayingAlbum = self.playerEngine.currentAlbum
            self.isPlaying = self.playerEngine.isPlaying
        }

        playerEngine.onTimeTick = { [weak self] time, dur in
            guard let self else { return }
            self.progress.currentTime = time
            if dur > 0 {
                self.progress.duration = dur
            }
        }

        playerEngine.onTrackFinished = { [weak self] in
            self?.handleTrackFinished()
        }

        playerEngine.onPlaybackError = { [weak self] msg in
            self?.playbackToastMessage = msg
            self?.appleMusicErrorMessage = msg
        }

        playerEngine.onRemoteTogglePlayPause = { [weak self] in
            self?.togglePlayPause()
        }

        playerEngine.onRemoteNext = { [weak self] in
            self?.nextTrack()
        }

        playerEngine.onRemotePrevious = { [weak self] in
            self?.previousTrack()
        }

        playerEngine.onAppleMusicSync = { [weak self] info in
            guard let self else { return }
            guard !info.isStopped else { return }

            var matchedAlbum: Album?
            var matchedTrack: Track?

            if let pid = info.persistentID,
               let album = self.appleMusicAlbums.first(where: { $0.tracks.contains(where: { $0.id == "am-\(pid)" }) }),
               let track = album.tracks.first(where: { $0.id == "am-\(pid)" }) {
                matchedAlbum = album
                matchedTrack = track
            } else if let albumName = info.album, let trackTitle = info.title,
                      let album = self.appleMusicAlbums.first(where: { $0.title.caseInsensitiveCompare(albumName) == .orderedSame }),
                      let track = album.tracks.first(where: { $0.title.caseInsensitiveCompare(trackTitle) == .orderedSame }) {
                matchedAlbum = album
                matchedTrack = track
            } else if let trackTitle = info.title, !trackTitle.isEmpty {
                matchedTrack = Track(
                    id: "am-\(info.persistentID ?? trackTitle)",
                    title: trackTitle,
                    artist: info.artist ?? "Apple Music",
                    albumTitle: info.album ?? trackTitle,
                    trackNumber: 1,
                    duration: info.duration,
                    source: .appleMusic(persistentID: info.persistentID ?? "", fallbackURL: nil)
                )
            }

            if let track = matchedTrack {
                let isDifferent = (self.playerEngine.currentTrack?.id != track.id)
                if isDifferent || self.playerEngine.currentTrack == nil {
                    self.playerEngine.adoptExternalAppleMusicTrack(
                        track,
                        album: matchedAlbum,
                        position: info.position,
                        duration: info.duration,
                        isPlaying: info.isPlaying
                    )
                }
                if self.currentTrack?.id != track.id {
                    self.currentTrack = track
                }
                if let matchedAlbum, self.currentPlayingAlbum?.id != matchedAlbum.id {
                    self.currentPlayingAlbum = matchedAlbum
                }
            }
        }
    }

    private func observeAppleMusicLibraryChanges() {
        libraryChangeObserver = DistributedNotificationCenter.default().addObserver(
            forName: Notification.Name("com.apple.iTunesLibrary.libraryDidChange"),
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self, self.selectedSource == .appleMusic else { return }
                await self.refreshAppleMusicLibrary()
            }
        }
    }

    private func silentStartupAppleMusicLoad() async {
        do {
            let albums = try await appleMusicBridge.fetchLibraryAlbums()
            if !albums.isEmpty {
                appleMusicAlbums = albums
                for album in albums {
                    cacheArtworkAndPalette(for: album)
                }
                if selectedSource == .demo && savedLocalFolders.isEmpty {
                    selectedSource = .appleMusic
                    let mid = min(2, max(0, albums.count - 1))
                    selectAlbum(at: mid, animated: false)
                }
            }
        } catch {
            // Keep Demo ready; user can switch to Apple Music tab to grant permission
        }
    }

    // MARK: - Filtered Albums & Ambient Palette

    public var activeAlbums: [Album] {
        let base: [Album]
        switch selectedSource {
        case .appleMusic: base = appleMusicAlbums
        case .local: base = localAlbums
        case .demo: base = demoAlbums
        }

        let trimmed = searchQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return base }
        let q = trimmed.lowercased()
        return base.filter { album in
            album.title.lowercased().contains(q)
                || album.artist.lowercased().contains(q)
                || album.tracks.contains { $0.title.lowercased().contains(q) }
        }
    }

    public var centeredAlbum: Album? {
        let albums = activeAlbums
        guard !albums.isEmpty else { return nil }
        let idx = max(0, min(albums.count - 1, currentIndex))
        return albums[idx]
    }

    public var activeAmbientPalette: AmbientPalette {
        guard isAmbientGlowEnabled, let album = focusedAlbum ?? centeredAlbum else {
            return .classicDark
        }
        return ambientPalette(for: album)
    }

    public func ambientPalette(for album: Album) -> AmbientPalette {
        if let cached = ambientPalettes[album.id] {
            return cached
        }
        if let img = artworkImage(for: album) {
            return ArtworkColorExtractor.extractPalette(from: img)
        }
        return .classicDark
    }

    public func ambientThumbnail(for album: Album) -> NSImage? {
        if let cached = ambientThumbnails[album.id] {
            return cached
        }
        if let img = artworkImages[album.id] {
            return ArtworkColorExtractor.makeAmbientThumbnail(from: img)
        }
        return nil
    }

    public func artworkImage(for album: Album) -> NSImage? {
        if let cached = artworkImages[album.id] {
            return cached
        }
        if let data = album.artworkData, let img = NSImage(data: data) {
            return img
        }
        return nil
    }

    // MARK: - Cover Flow Navigation, Flip & Pull-Out Vinyl

    public func selectAlbum(at index: Int, animated: Bool = true) {
        let count = activeAlbums.count
        guard count > 0 else { return }
        let clamped = max(0, min(count - 1, index))
        if clamped != currentIndex {
            flippedAlbumID = nil
            vinylAlbumID = nil
        }
        currentIndex = clamped
        if animated {
            withAnimation(.spring(response: 0.42, dampingFraction: 0.84)) {
                scrollPosition = CGFloat(clamped)
            }
        } else {
            scrollPosition = CGFloat(clamped)
        }
        prefetchVisibleAppleMusicArtwork()
    }

    public func stepAlbum(by delta: Int) {
        selectAlbum(at: currentIndex + delta, animated: true)
    }

    /// Phase-aware trackpad / mouse-wheel scrolling:
    /// Never fights macOS native trackpad inertia; snaps cleanly only when fingers lift and momentum ends.
    public func applyScrollDelta(
        _ delta: CGFloat,
        isPrecise: Bool = true,
        shouldSnapImmediately: Bool = false,
        isGestureOrMomentumActive: Bool = false
    ) {
        let count = activeAlbums.count
        guard count > 1 else { return }

        if flippedAlbumID != nil { flippedAlbumID = nil }
        if vinylAlbumID != nil { vinylAlbumID = nil }

        let maxPos = CGFloat(count - 1)
        let nextPos = max(0, min(maxPos, scrollPosition + delta))
        if abs(nextPos - scrollPosition) > 0.0001 {
            var transaction = Transaction()
            transaction.disablesAnimations = true
            withTransaction(transaction) {
                scrollPosition = nextPos
            }
        }

        let nearest = Int(nextPos.rounded())
        if nearest != currentIndex {
            currentIndex = nearest
            prefetchVisibleAppleMusicArtwork()
        }

        scrollSnapTask?.cancel()

        if shouldSnapImmediately {
            snapToNearestAlbum()
            return
        }

        // While user fingers are on trackpad or macOS momentum is actively gliding, wait cleanly!
        let delayMs = isGestureOrMomentumActive ? 220 : (isPrecise ? 120 : 180)
        scrollSnapTask = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(delayMs))
            guard !Task.isCancelled, let self else { return }
            self.snapToNearestAlbum()
        }
    }

    public func scrub(to normalizedValue: Double) {
        let count = activeAlbums.count
        guard count > 1 else { return }
        flippedAlbumID = nil
        vinylAlbumID = nil
        let target = CGFloat(max(0, min(1, normalizedValue))) * CGFloat(count - 1)
        var transaction = Transaction()
        transaction.disablesAnimations = true
        withTransaction(transaction) {
            scrollPosition = target
        }
        let nearest = Int(target.rounded())
        if nearest != currentIndex {
            currentIndex = nearest
            prefetchVisibleAppleMusicArtwork()
        }
    }

    public func snapToNearestAlbum() {
        let count = activeAlbums.count
        guard count > 0 else { return }
        let nearest = max(0, min(count - 1, Int(scrollPosition.rounded())))
        selectAlbum(at: nearest, animated: true)
    }

    public func toggleFlipCenteredAlbum() {
        guard let album = centeredAlbum else { return }
        withAnimation(.spring(response: 0.52, dampingFraction: 0.84)) {
            if flippedAlbumID == album.id {
                flippedAlbumID = nil
            } else {
                vinylAlbumID = nil
                flippedAlbumID = album.id
            }
        }
    }

    public func toggleVinylCenteredAlbum() {
        guard let album = centeredAlbum else { return }
        withAnimation(.spring(response: 0.56, dampingFraction: 0.78)) {
            if vinylAlbumID == album.id {
                vinylAlbumID = nil
            } else {
                flippedAlbumID = nil
                vinylAlbumID = album.id
            }
        }
    }

    public func isAlbumFlipped(_ album: Album) -> Bool {
        flippedAlbumID == album.id
    }

    public func isVinylPulledOut(_ album: Album) -> Bool {
        vinylAlbumID == album.id
    }

    public func toggleHUDVisibility() {
        withAnimation(.spring(response: 0.36, dampingFraction: 0.86)) {
            isHUDHidden.toggle()
            if isHUDHidden {
                showNowPlayingSheet = false
            }
        }
    }

    public func toggleLyricsPanel() {
        withAnimation(.spring(response: 0.38, dampingFraction: 0.86)) {
            showLyricsPanel.toggle()
        }
    }

    /// Opens Apple Music-style full-screen Album + Live Lyrics split view (triggered by double-clicking an album).
    public func openAlbumFocus(_ album: Album) {
        flippedAlbumID = nil
        vinylAlbumID = nil
        showLyricsPanel = false
        showNowPlayingSheet = false

        if currentPlayingAlbum?.id != album.id || currentTrack == nil {
            playAlbum(album)
        }

        withAnimation(.easeInOut(duration: 0.30)) {
            focusedAlbum = album
        }
        loadLyricsForActiveTrack()
    }

    public func closeAlbumFocus() {
        withAnimation(.easeInOut(duration: 0.26)) {
            focusedAlbum = nil
        }
    }

    public func jumpToNowPlayingAlbum() {
        guard let playingAlbum = currentPlayingAlbum else {
            if let centered = centeredAlbum {
                playAlbum(centered)
            }
            return
        }
        if selectedSource != playingAlbum.source {
            selectedSource = playingAlbum.source
        }
        searchQuery = ""
        if let idx = activeAlbums.firstIndex(where: { $0.id == playingAlbum.id }) {
            selectAlbum(at: idx, animated: true)
        }
    }

    // MARK: - Lyrics Loading

    public var lyricsTargetTrack: Track? {
        if let focused = focusedAlbum {
            if currentPlayingAlbum?.id == focused.id, let currentTrack {
                return currentTrack
            }
            return focused.tracks.first
        }
        return currentTrack ?? centeredAlbum?.tracks.first
    }

    public func loadLyricsForActiveTrack(forceRefresh: Bool = false) {
        lyricsTask?.cancel()
        guard let track = lyricsTargetTrack else {
            currentLyrics = nil
            lyricsTrackTitle = nil
            isLoadingLyrics = false
            return
        }
        if !forceRefresh, lyricsTrackTitle == track.id, currentLyrics != nil {
            return
        }
        isLoadingLyrics = true
        lyricsTrackTitle = track.id
        currentLyrics = nil

        lyricsTask = Task { [weak self] in
            guard let self else { return }
            let fetched = await self.lyricsService.fetchLyrics(for: track)
            guard !Task.isCancelled else { return }
            self.currentLyrics = fetched
            self.isLoadingLyrics = false
        }
    }

    // MARK: - Playback Controls

    public func playAlbum(_ album: Album, startingAt track: Track? = nil) {
        guard let target = track ?? album.tracks.first else { return }
        playbackToastMessage = nil
        playerEngine.play(track: target, in: album)
    }

    public func togglePlayPause() {
        if currentTrack != nil {
            playerEngine.togglePlayPause()
        } else if let album = centeredAlbum {
            playAlbum(album)
        }
    }

    public func togglePlayOrPlayAlbum(_ album: Album) {
        if currentPlayingAlbum?.id == album.id, currentTrack != nil {
            playerEngine.togglePlayPause()
        } else {
            playAlbum(album)
        }
    }

    public func nextTrack() {
        guard let album = currentPlayingAlbum ?? centeredAlbum, !album.tracks.isEmpty else { return }
        if case .appleMusic = currentTrack?.source {
            Task { await appleMusicBridge.nextTrack() }
            return
        }
        guard let track = currentTrack, let idx = album.tracks.firstIndex(of: track) else {
            playAlbum(album)
            return
        }

        if isShuffled, album.tracks.count > 1 {
            let candidates = album.tracks.filter { $0.id != track.id }
            if let randomTrack = candidates.randomElement() {
                playAlbum(album, startingAt: randomTrack)
            }
            return
        }

        let nextIdx = idx + 1
        if nextIdx < album.tracks.count {
            playAlbum(album, startingAt: album.tracks[nextIdx])
        } else if repeatMode == .all {
            playAlbum(album, startingAt: album.tracks[0])
        } else {
            let albums = activeAlbums
            if let albumIdx = albums.firstIndex(where: { $0.id == album.id }), albumIdx + 1 < albums.count {
                let nextAlbum = albums[albumIdx + 1]
                selectAlbum(at: albumIdx + 1)
                playAlbum(nextAlbum)
            } else {
                playerEngine.stop()
            }
        }
    }

    public func previousTrack() {
        guard let album = currentPlayingAlbum ?? centeredAlbum, !album.tracks.isEmpty else { return }
        if case .appleMusic = currentTrack?.source {
            Task { await appleMusicBridge.previousTrack() }
            return
        }
        if progress.currentTime > 3.0 {
            seek(to: 0)
            return
        }
        guard let track = currentTrack, let idx = album.tracks.firstIndex(of: track) else {
            playAlbum(album)
            return
        }
        let prevIdx = idx - 1
        if prevIdx >= 0 {
            playAlbum(album, startingAt: album.tracks[prevIdx])
        } else if repeatMode == .all, let last = album.tracks.last {
            playAlbum(album, startingAt: last)
        } else {
            seek(to: 0)
        }
    }

    public func seek(to seconds: TimeInterval) {
        let clamped = max(0, min(max(progress.duration, 1), seconds))
        progress.currentTime = clamped
        playerEngine.seek(to: clamped)
    }

    public func seekBy(delta: TimeInterval) {
        guard currentTrack != nil else { return }
        seek(to: progress.currentTime + delta)
    }

    public func cycleRepeatMode() {
        repeatMode = repeatMode.next
    }

    private func handleTrackFinished() {
        guard let track = currentTrack, let album = currentPlayingAlbum else { return }
        if repeatMode == .one {
            playAlbum(album, startingAt: track)
        } else {
            nextTrack()
        }
    }

    // MARK: - Local Library Management

    public func openLocalFolderPicker() {
        let panel = NSOpenPanel()
        panel.title = "Vyber priečinok s hudbou (MP3, M4A, FLAC, WAV)"
        panel.canChooseDirectories = true
        panel.canChooseFiles = true
        panel.allowsMultipleSelection = true
        panel.allowedContentTypes = [.audio, .folder]

        if panel.runModal() == .OK, !panel.urls.isEmpty {
            addLocalURLs(panel.urls)
        }
    }

    public func addLocalURLs(_ urls: [URL]) {
        var updated = savedLocalFolders
        for url in urls {
            if !updated.contains(url) {
                updated.append(url)
            }
        }
        savedLocalFolders = updated
        saveLocalFolders()
        selectedSource = .local
        Task { await rescanLocalLibrary() }
    }

    public func clearLocalFolders() {
        savedLocalFolders = []
        localAlbums = []
        saveLocalFolders()
        clampSelection()
    }

    public func rescanLocalLibrary() async {
        guard !savedLocalFolders.isEmpty else {
            localAlbums = []
            clampSelection()
            return
        }
        isScanningLocal = true
        statusMessage = "Skenujem lokálnu hudbu…"
        let urls = savedLocalFolders
        let albums = await scanner.scan(urls: urls)
        localAlbums = albums
        for album in albums {
            cacheArtworkAndPalette(for: album)
        }
        isScanningLocal = false
        statusMessage = nil
        clampSelection()
    }

    private func loadSavedLocalFolders() {
        if let paths = UserDefaults.standard.stringArray(forKey: foldersDefaultsKey) {
            let urls = paths.map { URL(fileURLWithPath: $0) }
                .filter { FileManager.default.fileExists(atPath: $0.path) }
            savedLocalFolders = urls
            if !urls.isEmpty {
                selectedSource = .local
                Task { await rescanLocalLibrary() }
            }
        }
    }

    private func saveLocalFolders() {
        let paths = savedLocalFolders.map(\.path)
        UserDefaults.standard.set(paths, forKey: foldersDefaultsKey)
    }

    // MARK: - Apple Music Integration

    public func refreshAppleMusicLibrary() async {
        isLoadingAppleMusic = true
        appleMusicErrorMessage = nil
        statusMessage = "Načítavam knižnicu Apple Music…"
        do {
            let albums = try await appleMusicBridge.fetchLibraryAlbums()
            appleMusicAlbums = albums
            for album in albums {
                cacheArtworkAndPalette(for: album)
            }
            if albums.isEmpty {
                appleMusicErrorMessage = "V knižnici apky Hudba (Apple Music) sa nenašli žiadne albumy. Pridaj albumy do knižnice v apke Hudba alebo skontroluj povolenia v Systémových nastaveniach."
            }
            clampSelection()
            prefetchVisibleAppleMusicArtwork()
        } catch {
            appleMusicErrorMessage = error.localizedDescription
        }
        isLoadingAppleMusic = false
        statusMessage = nil
    }

    public func openPrivacyAutomationSettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Automation") {
            NSWorkspace.shared.open(url)
        }
    }

    public func openAppleMusicApp() {
        if let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.apple.Music") {
            NSWorkspace.shared.openApplication(at: url, configuration: NSWorkspace.OpenConfiguration())
        }
    }

    public func prefetchVisibleAppleMusicArtwork() {
        guard selectedSource == .appleMusic else { return }
        let albums = activeAlbums
        guard !albums.isEmpty else { return }

        let low = max(0, currentIndex - 6)
        let high = min(albums.count - 1, currentIndex + 6)
        for idx in low...high {
            let album = albums[idx]
            guard artworkImages[album.id] == nil,
                  let pid = album.appleMusicSampleTrackID,
                  !artworkFetchInFlight.contains(album.id) else {
                continue
            }
            artworkFetchInFlight.insert(album.id)
            Task { [weak self] in
                guard let self else { return }
                if let data = await self.appleMusicBridge.fetchArtwork(forTrackPersistentID: pid),
                   let img = NSImage(data: data) {
                    self.artworkImages[album.id] = img
                    self.ambientThumbnails[album.id] = ArtworkColorExtractor.makeAmbientThumbnail(from: img)
                    self.ambientPalettes[album.id] = ArtworkColorExtractor.extractPalette(from: img)
                }
                self.artworkFetchInFlight.remove(album.id)
            }
        }
    }

    private func clampSelection() {
        let count = activeAlbums.count
        if count == 0 {
            currentIndex = 0
            scrollPosition = 0
        } else {
            let clamped = max(0, min(count - 1, currentIndex))
            currentIndex = clamped
            scrollPosition = CGFloat(clamped)
        }
    }
}
