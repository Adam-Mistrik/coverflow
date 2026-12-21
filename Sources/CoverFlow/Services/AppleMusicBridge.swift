import AppKit
import Foundation

public struct AppleMusicNowPlaying: Sendable, Equatable {
    public let isPlaying: Bool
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
    case scriptFailed(String)

    public var errorDescription: String? {
        switch self {
        case .permissionDenied:
            return "Aplikácia CoverFlow potrebuje povolenie na ovládanie apky Hudba (Systémové nastavenia → Súkromie a bezpečnosť → Automatizácia)."
        case .scriptFailed(let msg):
            return "Nepodarilo sa spojiť s Apple Music: \(msg)"
        }
    }
}

/// Asynchronous bridge to macOS Music.app via osascript.
/// Never blocks the main thread and loads album artwork lazily on demand.
public actor AppleMusicBridge {
    private var artworkCache: [String: Data] = [:]
    private var artworkAttempted: Set<String> = []

    public init() {}

    /// Fetches tracks from macOS Music.app library and groups them into Albums.
    /// Limits initial fetch to 2500 tracks for snappy performance.
    public func fetchLibraryAlbums(limit: Int = 2500) async throws -> [Album] {
        let script = """
        tell application "Music"
            if not running then launch
            set libTracks to tracks of library playlist 1
            set totalCount to count of libTracks
            if totalCount is 0 then return ""
            set maxCount to \(limit)
            if totalCount < maxCount then set maxCount to totalCount
            set pids to persistent ID of tracks 1 thru maxCount of library playlist 1
            set names to name of tracks 1 thru maxCount of library playlist 1
            set artists to artist of tracks 1 thru maxCount of library playlist 1
            set albums to album of tracks 1 thru maxCount of library playlist 1
            set trackNums to track number of tracks 1 thru maxCount of library playlist 1
            set durations to duration of tracks 1 thru maxCount of library playlist 1
            set years to year of tracks 1 thru maxCount of library playlist 1
            set outLines to {}
            set tabChar to character id 9
            repeat with i from 1 to maxCount
                set end of outLines to ((item i of pids as text) & tabChar & (item i of names as text) & tabChar & (item i of artists as text) & tabChar & (item i of albums as text) & tabChar & (item i of trackNums as text) & tabChar & (item i of durations as text) & tabChar & (item i of years as text))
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
        let lines = raw.split(separator: "\n", omittingEmptySubsequences: true)

        for line in lines {
            let cols = line.split(separator: "\t", omittingEmptySubsequences: false).map(String.init)
            guard cols.count >= 7 else { continue }
            let pid = cols[0].trimmingCharacters(in: .whitespaces)
            let name = cols[1].trimmingCharacters(in: .whitespaces)
            let artistRaw = cols[2].trimmingCharacters(in: .whitespaces)
            let albumRaw = cols[3].trimmingCharacters(in: .whitespaces)
            let trackNum = Int(cols[4].trimmingCharacters(in: .whitespaces)) ?? 1
            let durationStr = cols[5].replacingOccurrences(of: ",", with: ".").trimmingCharacters(in: .whitespaces)
            let duration = Double(durationStr) ?? 0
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
                source: .appleMusic(persistentID: pid)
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

        let albums = groups.map { key, builder -> Album in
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
        }

        return albums.sorted {
            let a = $0.artist.localizedStandardCompare($1.artist)
            if a != .orderedSame { return a == .orderedAscending }
            return $0.title.localizedStandardCompare($1.title) == .orderedAscending
        }
    }

    /// Lazily fetches artwork data from Music.app for a specific track persistent ID.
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

        let script = """
        tell application "Music"
            try
                set t to first track of library playlist 1 whose persistent ID is "\(pid)"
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

    public func playTrack(persistentID pid: String) async throws {
        let script = """
        tell application "Music"
            set t to first track of library playlist 1 whose persistent ID is "\(pid)"
            play t
        end tell
        """
        _ = try await runAppleScript(script)
    }

    public func togglePlayPause() async {
        _ = try? await runAppleScript(#"tell application "Music" to playpause"#)
    }

    public func pause() async {
        _ = try? await runAppleScript(#"tell application "Music" to if running then pause"#)
    }

    public func nextTrack() async {
        _ = try? await runAppleScript(#"tell application "Music" to next track"#)
    }

    public func previousTrack() async {
        _ = try? await runAppleScript(#"tell application "Music" to previous track"#)
    }

    public func seek(to seconds: TimeInterval) async {
        let clamped = max(0, seconds)
        _ = try? await runAppleScript("tell application \"Music\" to set player position to \(clamped)")
    }

    public func setVolume(_ volume: Double) async {
        let pct = Int(max(0, min(100, (volume * 100).rounded())))
        _ = try? await runAppleScript("tell application \"Music\" to set sound volume to \(pct)")
    }

    public func pollNowPlaying() async -> AppleMusicNowPlaying? {
        let script = """
        tell application "System Events"
            if not (exists process "Music") then return "NOT_RUNNING"
        end tell
        tell application "Music"
            set st to player state as text
            set vol to sound volume
            if st is "stopped" then
                return "STOPPED" & (character id 9) & vol
            end if
            set t to current track
            set pid to persistent ID of t
            set nm to name of t
            set ar to artist of t
            set al to album of t
            set pos to player position
            set dur to duration of t
            set tabChar to character id 9
            return st & tabChar & pid & tabChar & nm & tabChar & ar & tabChar & al & tabChar & pos & tabChar & dur & tabChar & vol
        end tell
        """
        guard let output = try? await runAppleScript(script) else { return nil }
        let trimmed = output.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed == "NOT_RUNNING" || trimmed.isEmpty {
            return nil
        }
        let cols = trimmed.split(separator: "\t", omittingEmptySubsequences: false).map(String.init)
        if cols.first == "STOPPED" {
            let vol = (Double(cols.dropFirst().first ?? "75") ?? 75) / 100.0
            return AppleMusicNowPlaying(
                isPlaying: false, persistentID: nil, title: nil, artist: nil, album: nil,
                position: 0, duration: 0, volume: vol
            )
        }
        guard cols.count >= 8 else { return nil }
        let isPlaying = (cols[0] == "playing")
        let pos = Double(cols[5].replacingOccurrences(of: ",", with: ".")) ?? 0
        let dur = Double(cols[6].replacingOccurrences(of: ",", with: ".")) ?? 0
        let vol = (Double(cols[7]) ?? 75) / 100.0
        return AppleMusicNowPlaying(
            isPlaying: isPlaying,
            persistentID: cols[1],
            title: cols[2],
            artist: cols[3],
            album: cols[4],
            position: pos,
            duration: dur,
            volume: vol
        )
    }

    private func runAppleScript(_ source: String) async throws -> String {
        try await withCheckedThrowingContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async {
                let process = Process()
                process.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")
                process.arguments = ["-e", source]

                let stdoutPipe = Pipe()
                let stderrPipe = Pipe()
                process.standardOutput = stdoutPipe
                process.standardError = stderrPipe

                do {
                    try process.run()
                    process.waitUntilExit()
                    let outData = stdoutPipe.fileHandleForReading.readDataToEndOfFile()
                    let errData = stderrPipe.fileHandleForReading.readDataToEndOfFile()
                    let outStr = String(data: outData, encoding: .utf8) ?? ""
                    let errStr = String(data: errData, encoding: .utf8) ?? ""

                    if process.terminationStatus == 0 {
                        continuation.resume(returning: outStr)
                    } else if errStr.contains("-1743") || errStr.lowercased().contains("not authorized") {
                        continuation.resume(throwing: AppleMusicError.permissionDenied(errStr))
                    } else {
                        continuation.resume(throwing: AppleMusicError.scriptFailed(errStr.trimmingCharacters(in: .whitespacesAndNewlines)))
                    }
                } catch {
                    continuation.resume(throwing: AppleMusicError.scriptFailed(error.localizedDescription))
                }
            }
        }
    }
}
