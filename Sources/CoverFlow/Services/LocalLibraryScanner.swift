import AVFoundation
import Foundation

/// Recursively scans local folders / audio files, extracts embedded metadata and artwork
/// using AVFoundation, and groups tracks into Albums.
public final class LocalLibraryScanner: Sendable {
    public static let supportedExtensions: Set<String> = [
        "mp3", "m4a", "flac", "wav", "aiff", "aif", "aac", "alac", "caf"
    ]

    private static let coverImageNames: Set<String> = [
        "cover.jpg", "cover.jpeg", "cover.png",
        "folder.jpg", "folder.jpeg", "folder.png",
        "front.jpg", "front.jpeg", "front.png",
        "artwork.jpg", "artwork.jpeg", "artwork.png",
        "album.jpg", "album.jpeg", "album.png"
    ]

    public init() {}

    public func scan(urls: [URL]) async -> [Album] {
        let audioFiles = collectAudioFiles(from: urls)
        guard !audioFiles.isEmpty else { return [] }

        var items: [ExtractedItem] = []
        items.reserveCapacity(audioFiles.count)

        await withTaskGroup(of: ExtractedItem?.self) { group in
            for fileURL in audioFiles {
                group.addTask {
                    await self.extractMetadata(from: fileURL)
                }
            }
            for await item in group {
                if let item {
                    items.append(item)
                }
            }
        }

        // Group into albums by normalized (artist + albumTitle)
        var grouped: [String: [ExtractedItem]] = [:]
        for item in items {
            grouped[item.albumKey, default: []].append(item)
        }

        var albums: [Album] = []
        albums.reserveCapacity(grouped.count)

        for (key, groupItems) in grouped {
            let sortedTracks = groupItems
                .map(\.track)
                .sorted { lhs, rhs in
                    if lhs.trackNumber != rhs.trackNumber {
                        return lhs.trackNumber < rhs.trackNumber
                    }
                    return lhs.title.localizedStandardCompare(rhs.title) == .orderedAscending
                }

            guard let first = groupItems.first else { continue }
            let embeddedArt = groupItems.compactMap(\.artworkData).first
            let folderArt = embeddedArt == nil ? findFolderArtwork(in: first.folderURL) : nil
            let year = groupItems.compactMap(\.year).first

            let album = Album(
                id: "local-\(key)",
                title: first.track.albumTitle,
                artist: first.track.artist,
                year: year,
                genre: nil,
                tracks: sortedTracks,
                source: .local,
                artworkData: embeddedArt ?? folderArt
            )
            albums.append(album)
        }

        return albums.sorted {
            let artistOrder = $0.artist.localizedStandardCompare($1.artist)
            if artistOrder != .orderedSame { return artistOrder == .orderedAscending }
            return $0.title.localizedStandardCompare($1.title) == .orderedAscending
        }
    }

    private func collectAudioFiles(from urls: [URL]) -> [URL] {
        let fm = FileManager.default
        var found: [URL] = []
        var seen = Set<String>()

        for url in urls {
            var isDir: ObjCBool = false
            guard fm.fileExists(atPath: url.path, isDirectory: &isDir) else { continue }

            if isDir.boolValue {
                if let enumerator = fm.enumerator(
                    at: url,
                    includingPropertiesForKeys: [.isRegularFileKey],
                    options: [.skipsHiddenFiles]
                ) {
                    while let fileURL = enumerator.nextObject() as? URL {
                        let ext = fileURL.pathExtension.lowercased()
                        if Self.supportedExtensions.contains(ext), seen.insert(fileURL.path).inserted {
                            found.append(fileURL)
                        }
                    }
                }
            } else {
                let ext = url.pathExtension.lowercased()
                if Self.supportedExtensions.contains(ext), seen.insert(url.path).inserted {
                    found.append(url)
                }
            }
        }
        return found
    }

    private struct ExtractedItem: Sendable {
        let track: Track
        let albumKey: String
        let year: String?
        let artworkData: Data?
        let folderURL: URL
    }

    private func extractMetadata(from url: URL) async -> ExtractedItem? {
        let asset = AVURLAsset(url: url)

        var title = Self.cleanFileName(url)
        var artist = "Neznámy interpret"
        var albumTitle = url.deletingLastPathComponent().lastPathComponent
        if albumTitle.isEmpty { albumTitle = "Neznámy album" }
        var trackNumber = Self.inferTrackNumber(from: url.deletingPathExtension().lastPathComponent)
        var year: String?
        var artworkData: Data?
        var durationSeconds: TimeInterval = 0

        if let duration = try? await asset.load(.duration) {
            let secs = CMTimeGetSeconds(duration)
            if secs.isFinite && secs > 0 {
                durationSeconds = secs
            }
        }

        if let metadata = try? await asset.load(.commonMetadata) {
            for item in metadata {
                guard let key = item.commonKey else { continue }
                switch key {
                case .commonKeyTitle:
                    if let val = try? await item.load(.stringValue), !val.trimmingCharacters(in: .whitespaces).isEmpty {
                        title = val
                    }
                case .commonKeyArtist:
                    if let val = try? await item.load(.stringValue), !val.trimmingCharacters(in: .whitespaces).isEmpty {
                        artist = val
                    }
                case .commonKeyAlbumName:
                    if let val = try? await item.load(.stringValue), !val.trimmingCharacters(in: .whitespaces).isEmpty {
                        albumTitle = val
                    }
                case .commonKeyArtwork:
                    if artworkData == nil, let data = try? await item.load(.dataValue) {
                        artworkData = data
                    }
                case .commonKeyCreationDate:
                    if let val = try? await item.load(.stringValue), val.count >= 4 {
                        year = String(val.prefix(4))
                    }
                default:
                    break
                }
            }
        }

        // Try format-specific track number (ID3 TRCK or iTunes trkn)
        if let formats = try? await asset.load(.availableMetadataFormats) {
            for format in formats {
                if let items = try? await asset.loadMetadata(for: format) {
                    for item in items {
                        if let id = item.identifier {
                            if id == .id3MetadataTrackNumber {
                                if let str = try? await item.load(.stringValue) {
                                    let numStr = str.split(separator: "/").first.map(String.init) ?? str
                                    if let num = Int(numStr.trimmingCharacters(in: .whitespaces)) {
                                        trackNumber = num
                                    }
                                }
                            } else if id == .iTunesMetadataTrackNumber {
                                if let num = try? await item.load(.numberValue) {
                                    trackNumber = num.intValue
                                } else if let data = try? await item.load(.dataValue), data.count >= 4 {
                                    let num = (Int(data[2]) << 8) | Int(data[3])
                                    if num > 0 { trackNumber = num }
                                }
                            }
                        }
                    }
                }
            }
        }

        let quality = await extractAudioQuality(from: asset, url: url)

        let track = Track(
            id: "local-\(url.path)",
            title: title,
            artist: artist,
            albumTitle: albumTitle,
            trackNumber: max(trackNumber, 1),
            duration: durationSeconds,
            audioQuality: quality,
            source: .localFile(url)
        )

        let albumKey = "\(artist.lowercased())|\(albumTitle.lowercased())"
        return ExtractedItem(
            track: track,
            albumKey: albumKey,
            year: year,
            artworkData: artworkData,
            folderURL: url.deletingLastPathComponent()
        )
    }

    private func extractAudioQuality(from asset: AVURLAsset, url: URL) async -> AudioQualityInfo? {
        let ext = url.pathExtension.lowercased()
        guard let audioTrack = try? await asset.loadTracks(withMediaType: .audio).first else {
            return nil
        }

        var sampleRateHz: Int?
        var bitDepth: Int?
        var formatID: AudioFormatID = 0

        if let descriptions = try? await audioTrack.load(.formatDescriptions),
           let firstDesc = descriptions.first {
            if let asbd = CMAudioFormatDescriptionGetStreamBasicDescription(firstDesc)?.pointee {
                formatID = asbd.mFormatID
                if asbd.mSampleRate > 0 {
                    sampleRateHz = Int(asbd.mSampleRate.rounded())
                }
                if asbd.mBitsPerChannel > 0 {
                    bitDepth = Int(asbd.mBitsPerChannel)
                } else if formatID == kAudioFormatAppleLossless || formatID == kAudioFormatFLAC {
                    // Derive bit depth from format flags when mBitsPerChannel is 0 (common in ALAC/FLAC ASBD)
                    switch asbd.mFormatFlags {
                    case 1: bitDepth = 16
                    case 2: bitDepth = 20
                    case 3: bitDepth = 24
                    case 4: bitDepth = 32
                    default: bitDepth = 16
                    }
                }
            }
        }

        var bitrateKbps: Int?
        if let rate = try? await audioTrack.load(.estimatedDataRate), rate > 0 {
            bitrateKbps = Int((rate / 1000.0).rounded())
        }

        let codec: String
        let isLossless: Bool
        switch formatID {
        case kAudioFormatAppleLossless:
            codec = "ALAC"
            isLossless = true
        case kAudioFormatFLAC:
            codec = "FLAC"
            isLossless = true
        case kAudioFormatLinearPCM:
            codec = (ext == "aif" || ext == "aiff") ? "AIFF" : "WAV"
            isLossless = true
        case kAudioFormatEnhancedAC3, kAudioFormatAC3:
            codec = "Dolby Atmos"
            return AudioQualityInfo(
                tier: .dolbyAtmos,
                codec: codec,
                sampleRateHz: sampleRateHz,
                bitDepth: bitDepth,
                bitrateKbps: bitrateKbps
            )
        case kAudioFormatMPEGLayer3:
            codec = "MP3"
            isLossless = false
        case kAudioFormatMPEG4AAC, kAudioFormatMPEG4AAC_HE, kAudioFormatMPEG4AAC_LD:
            codec = "AAC"
            isLossless = false
        default:
            if ext == "flac" { codec = "FLAC"; isLossless = true }
            else if ext == "alac" { codec = "ALAC"; isLossless = true }
            else if ext == "wav" { codec = "WAV"; isLossless = true }
            else if ext == "aiff" || ext == "aif" { codec = "AIFF"; isLossless = true }
            else { codec = ext.uppercased(); isLossless = false }
        }

        let tier: AudioQualityTier
        if isLossless {
            let sr = sampleRateHz ?? 44100
            let bd = bitDepth ?? 16
            tier = (sr > 48000 || bd > 24) ? .hiResLossless : .lossless
        } else {
            tier = .standard
        }

        return AudioQualityInfo(
            tier: tier,
            codec: codec,
            sampleRateHz: sampleRateHz,
            bitDepth: bitDepth,
            bitrateKbps: bitrateKbps
        )
    }

    private func findFolderArtwork(in folder: URL) -> Data? {
        let fm = FileManager.default
        guard let contents = try? fm.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil) else {
            return nil
        }
        // Prefer standard cover names first
        for file in contents {
            if Self.coverImageNames.contains(file.lastPathComponent.lowercased()) {
                return try? Data(contentsOf: file)
            }
        }
        // Otherwise pick first jpg/png in folder
        for file in contents {
            let ext = file.pathExtension.lowercased()
            if ext == "jpg" || ext == "jpeg" || ext == "png" {
                return try? Data(contentsOf: file)
            }
        }
        return nil
    }

    private static func cleanFileName(_ url: URL) -> String {
        let raw = url.deletingPathExtension().lastPathComponent
        // Strip leading "01 - " or "01. "
        let cleaned = raw.replacingOccurrences(
            of: #"^\d{1,2}[\s._-]+(?=\S)"#,
            with: "",
            options: .regularExpression
        )
        return cleaned.isEmpty ? raw : cleaned
    }

    private static func inferTrackNumber(from filename: String) -> Int {
        let prefix = filename.prefix { $0.isNumber }
        return Int(prefix) ?? 1
    }
}
