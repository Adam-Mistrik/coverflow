import AVFoundation
import Foundation

public struct LyricLine: Identifiable, Equatable, Sendable {
    public let id: Int
    public let time: TimeInterval?
    public let text: String

    public init(id: Int, time: TimeInterval?, text: String) {
        self.id = id
        self.time = time
        self.text = text
    }
}

public struct SongLyrics: Equatable, Sendable {
    public let lines: [LyricLine]
    public let isSynced: Bool
    public let sourceLabel: String

    public init(lines: [LyricLine], isSynced: Bool, sourceLabel: String) {
        self.lines = lines
        self.isSynced = isSynced
        self.sourceLabel = sourceLabel
    }

    public func activeLineIndex(at currentTime: TimeInterval) -> Int? {
        guard isSynced else { return nil }
        var active: Int?
        for (idx, line) in lines.enumerated() {
            if let t = line.time, t <= currentTime + 0.25 {
                active = idx
            } else if let t = line.time, t > currentTime + 0.25 {
                break
            }
        }
        return active
    }
}

/// Multi-source lyrics fetcher:
/// 1. Built-in synced lyrics for Demo showcase tracks
/// 2. Embedded lyrics in local audio files (AVFoundation metadata)
/// 3. Apple Music embedded lyrics via Music.app scripting
/// 4. Online synced/plain lyrics via LRCLIB (free public API, cached in memory)
public actor LyricsService {
    private var cache: [String: SongLyrics] = [:]
    private let appleMusicBridge: AppleMusicBridge

    public init(appleMusicBridge: AppleMusicBridge) {
        self.appleMusicBridge = appleMusicBridge
    }

    public func fetchLyrics(for track: Track) async -> SongLyrics? {
        let key = "\(track.artist.lowercased())|\(track.title.lowercased())"
        if let cached = cache[key] {
            return cached
        }

        // 1. Built-in synced demo lyrics
        if case .demo(let seed) = track.source {
            let demo = Self.makeDemoLyrics(for: track, seed: seed)
            cache[key] = demo
            return demo
        }

        // 2. Embedded lyrics in local audio file
        if case .localFile(let url) = track.source {
            if let embedded = await extractEmbeddedLyrics(from: url) {
                cache[key] = embedded
                return embedded
            }
        }

        // 3. Embedded lyrics in Apple Music track
        if case .appleMusic(let pid, let fallbackURL) = track.source {
            if let amText = await appleMusicBridge.fetchLyrics(forTrackPersistentID: pid, title: track.title, album: track.albumTitle),
               !amText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                let parsed = Self.parseText(amText, sourceLabel: "Apple Music")
                cache[key] = parsed
                return parsed
            }
            if let fallbackURL, let embedded = await extractEmbeddedLyrics(from: fallbackURL) {
                cache[key] = embedded
                return embedded
            }
        }

        // 4. Online lookup via LRCLIB (supports time-synced LRC & plain lyrics)
        if let online = await fetchFromLRCLIB(track: track) {
            cache[key] = online
            return online
        }

        return nil
    }

    private func extractEmbeddedLyrics(from url: URL) async -> SongLyrics? {
        let asset = AVURLAsset(url: url)
        if let lyrics = try? await asset.load(.lyrics),
           !lyrics.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return Self.parseText(lyrics, sourceLabel: "Zo súboru")
        }
        return nil
    }

    private func fetchFromLRCLIB(track: Track) async -> SongLyrics? {
        var components = URLComponents(string: "https://lrclib.net/api/get")
        var items = [
            URLQueryItem(name: "track_name", value: track.title),
            URLQueryItem(name: "artist_name", value: track.artist),
            URLQueryItem(name: "album_name", value: track.albumTitle)
        ]
        if track.duration > 0 {
            items.append(URLQueryItem(name: "duration", value: String(Int(track.duration.rounded()))))
        }
        components?.queryItems = items

        if let url = components?.url, let result = await requestLRCLIB(url: url) {
            return result
        }

        // Fallback to search endpoint if exact match didn't hit
        var searchComp = URLComponents(string: "https://lrclib.net/api/search")
        searchComp?.queryItems = [
            URLQueryItem(name: "track_name", value: track.title),
            URLQueryItem(name: "artist_name", value: track.artist)
        ]
        guard let searchURL = searchComp?.url else { return nil }
        return await requestLRCLIBSearch(url: searchURL)
    }

    private struct LRCLIBResponse: Decodable {
        let syncedLyrics: String?
        let plainLyrics: String?
        let instrumental: Bool?
    }

    private func requestLRCLIB(url: URL) async -> SongLyrics? {
        var request = URLRequest(url: url)
        request.timeoutInterval = 8
        request.setValue("CoverFlowMac/1.2 (https://github.com/Adam-Mistrik/coverflow)", forHTTPHeaderField: "User-Agent")

        guard let (data, response) = try? await URLSession.shared.data(for: request),
              let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode),
              let decoded = try? JSONDecoder().decode(LRCLIBResponse.self, from: data) else {
            return nil
        }
        return convertLRCLIB(decoded)
    }

    private func requestLRCLIBSearch(url: URL) async -> SongLyrics? {
        var request = URLRequest(url: url)
        request.timeoutInterval = 8
        request.setValue("CoverFlowMac/1.2 (https://github.com/Adam-Mistrik/coverflow)", forHTTPHeaderField: "User-Agent")

        guard let (data, response) = try? await URLSession.shared.data(for: request),
              let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode),
              let list = try? JSONDecoder().decode([LRCLIBResponse].self, from: data),
              let best = list.first(where: { ($0.syncedLyrics?.isEmpty == false) || ($0.plainLyrics?.isEmpty == false) }) else {
            return nil
        }
        return convertLRCLIB(best)
    }

    private func convertLRCLIB(_ resp: LRCLIBResponse) -> SongLyrics? {
        if let synced = resp.syncedLyrics, !synced.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return Self.parseLRC(synced, sourceLabel: "LRCLIB • Synchronizovaný")
        }
        if let plain = resp.plainLyrics, !plain.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return Self.parsePlain(plain, sourceLabel: "LRCLIB")
        }
        if resp.instrumental == true {
            return SongLyrics(
                lines: [LyricLine(id: 0, time: 0, text: "♪ Inštrumentálna skladba ♪")],
                isSynced: false,
                sourceLabel: "LRCLIB"
            )
        }
        return nil
    }

    public static func parseText(_ raw: String, sourceLabel: String) -> SongLyrics {
        let lrc = parseLRC(raw, sourceLabel: sourceLabel)
        if lrc.isSynced {
            return lrc
        }
        return parsePlain(raw, sourceLabel: sourceLabel)
    }

    public static func parseLRC(_ raw: String, sourceLabel: String) -> SongLyrics {
        // Matches [mm:ss.xx] or [mm:ss.xxx] or [mm:ss]
        let pattern = #"^\[(\d{1,2}):(\d{2})(?:[.:](\d{1,3}))?\]\s*(.*)$"#
        guard let regex = try? NSRegularExpression(pattern: pattern) else {
            return parsePlain(raw, sourceLabel: sourceLabel)
        }

        var parsed: [(TimeInterval, String)] = []
        for rawLine in raw.components(separatedBy: .newlines) {
            let line = rawLine.trimmingCharacters(in: .whitespaces)
            let nsRange = NSRange(line.startIndex..., in: line)
            guard let match = regex.firstMatch(in: line, range: nsRange),
                  let minRange = Range(match.range(at: 1), in: line),
                  let secRange = Range(match.range(at: 2), in: line),
                  let textRange = Range(match.range(at: 4), in: line) else {
                continue
            }
            let mins = Double(line[minRange]) ?? 0
            let secs = Double(line[secRange]) ?? 0
            var frac: Double = 0
            if match.range(at: 3).location != NSNotFound, let fracRange = Range(match.range(at: 3), in: line) {
                let fracStr = String(line[fracRange])
                let denom = pow(10.0, Double(fracStr.count))
                frac = (Double(fracStr) ?? 0) / denom
            }
            let text = String(line[textRange]).trimmingCharacters(in: .whitespaces)
            let time = mins * 60.0 + secs + frac
            parsed.append((time, text.isEmpty ? "♪" : text))
        }

        guard !parsed.isEmpty else {
            return parsePlain(raw, sourceLabel: sourceLabel)
        }
        parsed.sort { $0.0 < $1.0 }
        let lines = parsed.enumerated().map { idx, item in
            LyricLine(id: idx, time: item.0, text: item.1)
        }
        return SongLyrics(lines: lines, isSynced: true, sourceLabel: sourceLabel)
    }

    public static func parsePlain(_ raw: String, sourceLabel: String) -> SongLyrics {
        let lines = raw
            .components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
            .enumerated()
            .map { LyricLine(id: $0.offset, time: nil, text: $0.element) }
        return SongLyrics(lines: lines, isSynced: false, sourceLabel: sourceLabel)
    }

    private static func makeDemoLyrics(for track: Track, seed: Int) -> SongLyrics {
        let verses: [[String]] = [
            [
                "Svetlá mesta zrkadlia sa v tme,",
                "ihla padá na čierny vinyl ticho znie.",
                "Každý tón sa nesie nočnou ulicou,",
                "hudba dýcha pod sklenenou hladinou.",
                "♪",
                "Otoč obal, nechaj melódiu rásť,",
                "v spomienkach sa vracia starý dobrý čas.",
                "Analógové teplo v každej sekunde,",
                "tento rytmus ešte dlho v nás zostane."
            ],
            [
                "Midnight reflections on the glossy floor,",
                "Spinning the record like we did before.",
                "Soft electric chords across the stereo air,",
                "Every album cover holding memories there.",
                "♪",
                "Slide the vinyl out and let the needle fall,",
                "Warm glowing colors painting every wall.",
                "From the first quiet note till the fading end,",
                "Spinning through the night with an old-school friend."
            ]
        ]
        let chosen = verses[abs(seed) % verses.count]
        let step = max(4.0, min(14.0, track.duration / Double(chosen.count + 2)))
        var lines: [LyricLine] = [
            LyricLine(id: 0, time: 0.0, text: "\(track.title) — \(track.artist)")
        ]
        for (i, text) in chosen.enumerated() {
            lines.append(LyricLine(id: i + 1, time: 2.0 + Double(i) * step, text: text))
        }
        return SongLyrics(lines: lines, isSynced: true, sourceLabel: "Ukážka • Synchronizovaný")
    }
}
