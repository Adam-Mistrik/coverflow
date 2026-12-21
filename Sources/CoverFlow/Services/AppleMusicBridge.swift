import AppKit
import ApplicationServices
import Foundation
import iTunesLibrary

public struct AppleMusicNowPlaying: Sendable, Equatable {
    public let isPlaying: Bool
    public let isStopped: Bool
    public let persistentID: String?
    public let title: String?
    public let artist: String?
    public let album: String?
    public let position: TimeInterval
    public let duration: TimeInterval
    public let volume: Double
}

public enum AppleMusicError: LocalizedError, Sendable {
    case permissionDenied(String)
    case mediaLibraryDenied(String)
    case scriptFailed(String)

    public var errorDescription: String? {
        switch self {
        case .permissionDenied:
            return "CoverFlow potrebuje povolenie ovládať apku Hudba. Povoľ ho v Systémové nastavenia → Súkromie a bezpečnosť → Automatizácia → CoverFlow → Hudba."
        case .mediaLibraryDenied:
            return "CoverFlow potrebuje prístup k knižnici Média a Apple Music (Systémové nastavenia → Súkromie a bezpečnosť → Médiá a Apple Music)."
        case .scriptFailed(let msg):
            return "Nepodarilo sa spojiť s Apple Music: \(msg)"
        }
    }
}

/// Hybrid Apple Music integration:
/// 1. Native `iTunesLibrary.framework` (`ITLibrary`) for instant library, artwork & explicit metadata.
/// 2. Locale-safe in-process `NSAppleScript` targeting `application id "com.apple.Music"` (never fails on
///    Slovak `"Hudba"` or `«constant»` player state coercion or comma decimal separators!).
public actor AppleMusicBridge {
    private static let musicBundleID = "com.apple.Music"
    private var artworkCache: [String: Data] = [:]
    private var artworkAttempted: Set<String> = []

    public init() {}

    public func fetchLibraryAlbums(limit: Int = 2500) async throws -> [Album] {
        var itLibraryError: Error?
        do {
            let nativeAlbums = try await loadViaITLibrary(limit: limit)
            if !nativeAlbums.isEmpty {
                return nativeAlbums
            }
        } catch {
            itLibraryError = error
        }

        let permissionStatus = requestAutomationPermission(promptUser: true)
        if permissionStatus == OSStatus(errAEEventNotPermitted) {
            throw AppleMusicError.permissionDenied("Automatizácia pre Hudbu bola zamietnutá.")
        }

        do {
            let scriptAlbums = try await loadViaAppleScript(limit: limit)
            if !scriptAlbums.isEmpty {
                return scriptAlbums
            }
        } catch let err as AppleMusicError {
            if case .permissionDenied = err {
                throw err
            }
            if let itLibraryError {
                throw AppleMusicError.scriptFailed(itLibraryError.localizedDescription)
            }
            throw err
        }

        if let nowPlaying = await pollNowPlaying(),
           let title = nowPlaying.title, !title.isEmpty {
            let pid = nowPlaying.persistentID ?? "streaming-now"
            let artist = nowPlaying.artist ?? "Apple Music"
            let albumTitle = nowPlaying.album ?? title
            let track = Track(
                id: "am-\(pid)",
                title: title,
                artist: artist,
                albumTitle: albumTitle,
                trackNumber: 1,
                duration: nowPlaying.duration,
                source: .appleMusic(persistentID: pid, fallbackURL: nil)
            )
            let art = await fetchCurrentTrackArtwork()
            return [
                Album(
                    id: "am-now-\(albumTitle.lowercased())",
                    title: albumTitle,
                    artist: artist,
                    tracks: [track],
                    source: .appleMusic,
                    artworkData: art,
                    appleMusicSampleTrackID: pid
                )
            ]
        }

        return []
    }

    private func loadViaITLibrary(limit: Int) async throws -> [Album] {
        try await withCheckedThrowingContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async {
                do {
                    let library = try ITLibrary(apiVersion: "1.0")
                    let allItems = library.allMediaItems

                    struct AlbumBuilder {
                        var id: String
                        var title: String
                        var artist: String
                        var year: String?
                        var genre: String?
                        var tracks: [Track] = []
                        var artworkData: Data?
                        var samplePID: String?
                    }

                    var groups: [String: AlbumBuilder] = [:]
                    var count = 0

                    for item in allItems {
                        guard count < limit else { break }
                        guard item.mediaKind == .kindSong || item.mediaKind == .kindUnknown else { continue }

                        let title = item.title.trimmingCharacters(in: .whitespacesAndNewlines)
                        guard !title.isEmpty else { continue }

                        let artistName = item.artist?.name?.trimmingCharacters(in: .whitespacesAndNewlines)
                        let albumArtist = item.album.albumArtist?.trimmingCharacters(in: .whitespacesAndNewlines)
                        let displayArtist = (albumArtist?.isEmpty == false ? albumArtist! : nil)
                            ?? (artistName?.isEmpty == false ? artistName! : nil)
                            ?? "Neznámy interpret"
                        let trackArtist = (artistName?.isEmpty == false ? artistName! : nil) ?? displayArtist

                        let albumTitleRaw = item.album.title?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
                        let albumTitle = albumTitleRaw.isEmpty ? "Single" : albumTitleRaw

                        let pidHex = String(format: "%016llX", item.persistentID.uint64Value)
                        let durationSecs = Double(item.totalTime) / 1000.0
                        let trackNum = item.trackNumber > 0 ? Int(item.trackNumber) : 1
                        let isExplicit = (item.lyricsContentRating == .explicit)
                        let localURL = item.location
                        let quality = Self.classifyITLibraryQuality(item: item)

                        let track = Track(
                            id: "am-\(pidHex)",
                            title: title,
                            artist: trackArtist,
                            albumTitle: albumTitle,
                            trackNumber: trackNum,
                            duration: durationSecs,
                            isExplicit: isExplicit,
                            audioQuality: quality,
                            source: .appleMusic(persistentID: pidHex, fallbackURL: localURL)
                        )

                        let albumKey = "\(displayArtist.lowercased())|\(albumTitle.lowercased())"
                        if groups[albumKey] == nil {
                            var artData: Data?
                            if item.hasArtworkAvailable, let artwork = item.artwork {
                                artData = artwork.imageData
                                if artData == nil, let nsImg = artwork.image,
                                   let tiff = nsImg.tiffRepresentation,
                                   let rep = NSBitmapImageRep(data: tiff) {
                                    artData = rep.representation(using: .jpeg, properties: [.compressionFactor: 0.85])
                                }
                            }
                            let yearStr = item.year > 0 ? String(item.year) : nil
                            let genreStr = item.genre.trimmingCharacters(in: .whitespacesAndNewlines)

                            groups[albumKey] = AlbumBuilder(
                                id: "am-\(albumKey)",
                                title: albumTitle,
                                artist: displayArtist,
                                year: yearStr,
                                genre: genreStr.isEmpty ? nil : genreStr,
                                tracks: [track],
                                artworkData: artData,
                                samplePID: pidHex
                            )
                        } else {
                            groups[albumKey]?.tracks.append(track)
                            if groups[albumKey]?.artworkData == nil, item.hasArtworkAvailable, let artwork = item.artwork {
                                groups[albumKey]?.artworkData = artwork.imageData
                            }
                            if groups[albumKey]?.year == nil, item.year > 0 {
                                groups[albumKey]?.year = String(item.year)
                            }
                        }
                        count += 1
                    }

                    let albums = groups.values.map { builder -> Album in
                        let sorted = builder.tracks.sorted {
                            if $0.trackNumber != $1.trackNumber { return $0.trackNumber < $1.trackNumber }
                            return $0.title.localizedStandardCompare($1.title) == .orderedAscending
                        }
                        return Album(
                            id: builder.id,
                            title: builder.title,
                            artist: builder.artist,
                            year: builder.year,
                            genre: builder.genre,
                            tracks: sorted,
                            source: .appleMusic,
                            artworkData: builder.artworkData,
                            appleMusicSampleTrackID: builder.samplePID
                        )
                    }.sorted {
                        let a = $0.artist.localizedStandardCompare($1.artist)
                        if a != .orderedSame { return a == .orderedAscending }
                        return $0.title.localizedStandardCompare($1.title) == .orderedAscending
                    }

                    continuation.resume(returning: albums)
                } catch {
                    continuation.resume(throwing: error)
                }
            }
        }
    }

    private func loadViaAppleScript(limit: Int) async throws -> [Album] {
        let script = """
        tell application id "\(Self.musicBundleID)"
            if not running then launch
            set libPlaylist to first library playlist
            set totalCount to count of tracks of libPlaylist
            if totalCount is 0 then return ""
            set maxCount to \(limit)
            if totalCount < maxCount then set maxCount to totalCount
            set tabChar to character id 9
            set outLines to {}
            repeat with i from 1 to maxCount
                try
                    set t to track i of libPlaylist
                    set pid to (persistent ID of t) as text
                    set nm to (name of t) as text
                    set ar to ""
                    try
                        set ar to (artist of t) as text
                    end try
                    set al to ""
                    try
                        set al to (album of t) as text
                    end try
                    set tn to 1
                    try
                        set tn to track number of t
                    end try
                    set durTenths to 0
                    try
                        set durTenths to round ((duration of t) * 10)
                    end try
                    set yr to 0
                    try
                        set yr to year of t
                    end try
                    set end of outLines to (pid & tabChar & nm & tabChar & ar & tabChar & al & tabChar & (tn as text) & tabChar & (durTenths as text) & tabChar & (yr as text))
                end try
            end repeat
            set AppleScript's text item delimiters to linefeed
            return outLines as text
        end tell
        """

        let raw = try await runAppleScript(script)
        guard !raw.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            return []
        }

        struct GroupedBuilder {
            var title: String
            var artist: String
            var year: String?
            var tracks: [Track] = []
            var samplePID: String?
        }

        var groups: [String: GroupedBuilder] = [:]
        for line in raw.split(separator: "\n", omittingEmptySubsequences: true) {
            let cols = line.split(separator: "\t", omittingEmptySubsequences: false).map(String.init)
            guard cols.count >= 7 else { continue }
            let pid = cols[0].trimmingCharacters(in: .whitespaces)
            let name = cols[1].trimmingCharacters(in: .whitespaces)
            let artistRaw = cols[2].trimmingCharacters(in: .whitespaces)
            let albumRaw = cols[3].trimmingCharacters(in: .whitespaces)
            let trackNum = Int(cols[4].trimmingCharacters(in: .whitespaces)) ?? 1
            let durTenths = Double(cols[5].trimmingCharacters(in: .whitespaces)) ?? 0
            let duration = durTenths / 10.0
            let yearVal = Int(cols[6].trimmingCharacters(in: .whitespaces)) ?? 0

            let artist = artistRaw.isEmpty ? "Neznámy interpret" : artistRaw
            let albumTitle = albumRaw.isEmpty ? "Single" : albumRaw
            let key = "\(artist.lowercased())|\(albumTitle.lowercased())"

            let track = Track(
                id: "am-\(pid)",
                title: name.isEmpty ? "Skladba \(trackNum)" : name,
                artist: artist,
                albumTitle: albumTitle,
                trackNumber: max(trackNum, 1),
                duration: duration,
                source: .appleMusic(persistentID: pid, fallbackURL: nil)
            )

            if groups[key] == nil {
                groups[key] = GroupedBuilder(
                    title: albumTitle,
                    artist: artist,
                    year: yearVal > 0 ? String(yearVal) : nil,
                    tracks: [track],
                    samplePID: pid
                )
            } else {
                groups[key]?.tracks.append(track)
                if groups[key]?.year == nil && yearVal > 0 {
                    groups[key]?.year = String(yearVal)
                }
            }
        }

        return groups.map { key, builder -> Album in
            let sorted = builder.tracks.sorted {
                if $0.trackNumber != $1.trackNumber { return $0.trackNumber < $1.trackNumber }
                return $0.title.localizedStandardCompare($1.title) == .orderedAscending
            }
            return Album(
                id: "am-\(key)",
                title: builder.title,
                artist: builder.artist,
                year: builder.year,
                genre: nil,
                tracks: sorted,
                source: .appleMusic,
                artworkData: nil,
                appleMusicSampleTrackID: builder.samplePID
            )
        }.sorted {
            let a = $0.artist.localizedStandardCompare($1.artist)
            if a != .orderedSame { return a == .orderedAscending }
            return $0.title.localizedStandardCompare($1.title) == .orderedAscending
        }
    }

    public func fetchArtwork(forTrackPersistentID pid: String) async -> Data? {
        if let cached = artworkCache[pid] {
            return cached
        }
        if artworkAttempted.contains(pid) {
            return nil
        }
        artworkAttempted.insert(pid)

        let tempPath = FileManager.default.temporaryDirectory
            .appendingPathComponent("coverflow-art-\(pid).img").path

        let safePID = escapeAppleScript(pid)
        let script = """
        tell application id "\(Self.musicBundleID)"
            try
                set t to first track of first library playlist whose persistent ID is "\(safePID)"
                if (count of artworks of t) > 0 then
                    set artData to raw data of artwork 1 of t
                    set outFile to open for access POSIX file "\(tempPath)" with write permission
                    set eof of outFile to 0
                    write artData to outFile
                    close access outFile
                    return "OK"
                end if
            on error
                try
                    close access POSIX file "\(tempPath)"
                end try
            end try
            return "NONE"
        end tell
        """

        guard let result = try? await runAppleScript(script),
              result.trimmingCharacters(in: .whitespacesAndNewlines) == "OK",
              let data = try? Data(contentsOf: URL(fileURLWithPath: tempPath)) else {
            return nil
        }

        try? FileManager.default.removeItem(atPath: tempPath)
        artworkCache[pid] = data
        return data
    }

    public func fetchCurrentTrackArtwork() async -> Data? {
        let tempPath = FileManager.default.temporaryDirectory
            .appendingPathComponent("coverflow-art-current.img").path

        let script = """
        tell application id "\(Self.musicBundleID)"
            try
                if (count of artworks of current track) > 0 then
                    set artData to raw data of artwork 1 of current track
                    set outFile to open for access POSIX file "\(tempPath)" with write permission
                    set eof of outFile to 0
                    write artData to outFile
                    close access outFile
                    return "OK"
                end if
            on error
                try
                    close access POSIX file "\(tempPath)"
                end try
            end try
            return "NONE"
        end tell
        """

        guard let result = try? await runAppleScript(script),
              result.trimmingCharacters(in: .whitespacesAndNewlines) == "OK",
              let data = try? Data(contentsOf: URL(fileURLWithPath: tempPath)) else {
            return nil
        }
        try? FileManager.default.removeItem(atPath: tempPath)
        return data
    }

    /// Reads embedded lyrics from a Music.app track if available.
    public func fetchLyrics(forTrackPersistentID pid: String, title: String, album: String) async -> String? {
        let running = NSRunningApplication.runningApplications(withBundleIdentifier: Self.musicBundleID)
        guard !running.isEmpty else { return nil }

        let safePID = escapeAppleScript(pid)
        let safeTitle = escapeAppleScript(title)
        let safeAlbum = escapeAppleScript(album)
        let script = """
        tell application id "\(Self.musicBundleID)"
            try
                set t to first track of first library playlist whose persistent ID is "\(safePID)"
                return lyrics of t
            on error
                try
                    set t to first track of first library playlist whose name is "\(safeTitle)" and album is "\(safeAlbum)"
                    return lyrics of t
                on error
                    return ""
                end try
            end try
        end tell
        """
        guard let text = try? await runAppleScript(script) else { return nil }
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }

    public func playTrack(persistentID pid: String, title: String, album: String) async throws {
        _ = requestAutomationPermission(promptUser: true)
        let safePID = escapeAppleScript(pid)
        let safeTitle = escapeAppleScript(title)
        let safeAlbum = escapeAppleScript(album)

        let script = """
        tell application id "\(Self.musicBundleID)"
            if not running then launch
            try
                set t to first track of first library playlist whose persistent ID is "\(safePID)"
                play t
                return "OK_PID"
            on error
                try
                    set t to first track of first library playlist whose name is "\(safeTitle)" and album is "\(safeAlbum)"
                    play t
                    return "OK_NAME"
                on error
                    set t to first track of first library playlist whose name is "\(safeTitle)"
                    play t
                    return "OK_TITLE"
                end try
            end try
        end tell
        """
        _ = try await runAppleScript(script)
    }

    public func togglePlayPause() async {
        _ = try? await runAppleScript(#"tell application id "com.apple.Music" to playpause"#)
    }

    public func pause() async {
        let script = """
        if application id "\(Self.musicBundleID)" is running then
            tell application id "\(Self.musicBundleID)" to pause
        end if
        """
        _ = try? await runAppleScript(script)
    }

    public func nextTrack() async {
        _ = try? await runAppleScript(#"tell application id "com.apple.Music" to next track"#)
    }

    public func previousTrack() async {
        _ = try? await runAppleScript(#"tell application id "com.apple.Music" to previous track"#)
    }

    public func seek(to seconds: TimeInterval) async {
        let clamped = max(0, seconds)
        let formatted = String(format: "%.1f", clamped)
        _ = try? await runAppleScript("tell application id \"\(Self.musicBundleID)\" to set player position to \(formatted)")
    }

    public func setVolume(_ volume: Double) async {
        let pct = Int(max(0, min(100, (volume * 100).rounded())))
        _ = try? await runAppleScript("tell application id \"\(Self.musicBundleID)\" to set sound volume to \(pct)")
    }

    /// Locale-safe polling of Music.app playback state & exact position (uses explicit enum checks
    /// and integer tenths-of-a-second so Slovak comma decimals and `«constant»` errors can NEVER happen!).
    public func pollNowPlaying() async -> AppleMusicNowPlaying? {
        let running = NSRunningApplication.runningApplications(withBundleIdentifier: Self.musicBundleID)
        guard !running.isEmpty else { return nil }

        let script = """
        tell application id "\(Self.musicBundleID)"
            set ps to player state
            set st to "stopped"
            if ps is playing then
                set st to "playing"
            else if ps is paused then
                set st to "paused"
            else if ps is fast forwarding then
                set st to "playing"
            else if ps is rewinding then
                set st to "playing"
            end if
            set vol to sound volume
            set tabChar to character id 9
            if st is "stopped" then
                return "stopped" & tabChar & (vol as text)
            end if
            try
                set t to current track
                set pid to (persistent ID of t) as text
                set nm to (name of t) as text
                set ar to ""
                try
                    set ar to (artist of t) as text
                end try
                set al to ""
                try
                    set al to (album of t) as text
                end try
                set posTenths to 0
                try
                    set posTenths to round ((player position) * 10)
                end try
                set durTenths to 0
                try
                    set durTenths to round ((duration of t) * 10)
                end try
                return st & tabChar & pid & tabChar & nm & tabChar & ar & tabChar & al & tabChar & (posTenths as text) & tabChar & (durTenths as text) & tabChar & (vol as text)
            on error
                return "stopped" & tabChar & (vol as text)
            end try
        end tell
        """
        guard let output = try? await runAppleScript(script) else { return nil }
        let trimmed = output.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }

        let cols = trimmed.split(separator: "\t", omittingEmptySubsequences: false).map(String.init)
        if cols.first == "stopped" {
            let vol = (Double(cols.dropFirst().first ?? "75") ?? 75) / 100.0
            return AppleMusicNowPlaying(
                isPlaying: false, isStopped: true, persistentID: nil, title: nil, artist: nil, album: nil,
                position: 0, duration: 0, volume: vol
            )
        }
        guard cols.count >= 8 else { return nil }
        let isPlaying = (cols[0] == "playing")
        let pos = (Double(cols[5]) ?? 0) / 10.0
        let dur = (Double(cols[6]) ?? 0) / 10.0
        let vol = (Double(cols[7]) ?? 75) / 100.0
        return AppleMusicNowPlaying(
            isPlaying: isPlaying,
            isStopped: false,
            persistentID: cols[1],
            title: cols[2],
            artist: cols[3],
            album: cols[4],
            position: pos,
            duration: dur,
            volume: vol
        )
    }

    private func requestAutomationPermission(promptUser: Bool) -> OSStatus {
        let target = NSAppleEventDescriptor(bundleIdentifier: Self.musicBundleID)
        return AEDeterminePermissionToAutomateTarget(
            target.aeDesc,
            typeWildCard,
            typeWildCard,
            promptUser
        )
    }

    private func runAppleScript(_ source: String) async throws -> String {
        try await withCheckedThrowingContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async {
                var errorDict: NSDictionary?
                guard let script = NSAppleScript(source: source) else {
                    continuation.resume(throwing: AppleMusicError.scriptFailed("Neplatný AppleScript."))
                    return
                }
                let result = script.executeAndReturnError(&errorDict)
                if let errorDict {
                    let errNum = (errorDict[NSAppleScript.errorNumber] as? Int) ?? 0
                    let errMsg = (errorDict[NSAppleScript.errorMessage] as? String) ?? "Neznáma chyba (\(errNum))"
                    if errNum == -1743 || errMsg.lowercased().contains("not authorized") {
                        continuation.resume(throwing: AppleMusicError.permissionDenied(errMsg))
                    } else {
                        continuation.resume(throwing: AppleMusicError.scriptFailed("\(errMsg) (\(errNum))"))
                    }
                    return
                }
                continuation.resume(returning: result.stringValue ?? "")
            }
        }
    }

    private static func classifyITLibraryQuality(item: ITLibMediaItem) -> AudioQualityInfo {
        let kindLower = (item.kind ?? "").lowercased()
        let sr = item.sampleRate > 0 ? Int(item.sampleRate) : 44100
        let kbps = item.bitrate > 0 ? Int(item.bitrate) : nil

        if kindLower.contains("atmos") || kindLower.contains("spatial") {
            return AudioQualityInfo(tier: .dolbyAtmos, codec: "Dolby Atmos", sampleRateHz: sr, bitDepth: nil, bitrateKbps: kbps)
        }
        if kindLower.contains("lossless") || kindLower.contains("alac") || kindLower.contains("wav") || kindLower.contains("aiff") || kindLower.contains("flac") || (kbps ?? 0) >= 700 {
            let codec = kindLower.contains("wav") ? "WAV" : (kindLower.contains("aiff") ? "AIFF" : (kindLower.contains("flac") ? "FLAC" : "ALAC"))
            let tier: AudioQualityTier = sr > 48000 ? .hiResLossless : .lossless
            return AudioQualityInfo(tier: tier, codec: codec, sampleRateHz: sr, bitDepth: sr > 48000 ? 24 : 16, bitrateKbps: kbps)
        }
        if item.isCloud || kindLower.contains("apple music") || kindLower.contains("hls") {
            // Apple Music catalog tracks stream in ALAC Lossless when Lossless is enabled in Music.app
            return AudioQualityInfo(tier: .lossless, codec: "ALAC • Apple Music", sampleRateHz: sr, bitDepth: 24, bitrateKbps: nil)
        }
        let codec = kindLower.contains("mpeg") || kindLower.contains("mp3") ? "MP3" : "AAC"
        return AudioQualityInfo(tier: .standard, codec: codec, sampleRateHz: sr, bitDepth: nil, bitrateKbps: kbps)
    }

    private func escapeAppleScript(_ input: String) -> String {
        input
            .replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "\"", with: "\\\"")
    }
}
