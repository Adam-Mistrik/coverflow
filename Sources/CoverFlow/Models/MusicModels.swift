import AppKit
import Foundation
import SwiftUI

public enum LibrarySource: String, CaseIterable, Identifiable, Sendable {
    case appleMusic = "Apple Music"
    case local = "Lokálna hudba"
    case demo = "Ukážka"

    public var id: String { rawValue }

    public var systemImage: String {
        switch self {
        case .appleMusic: return "music.note"
        case .local: return "folder.fill"
        case .demo: return "sparkles"
        }
    }
}

public enum RepeatMode: String, CaseIterable, Sendable {
    case off
    case all
    case one

    public var next: RepeatMode {
        switch self {
        case .off: return .all
        case .all: return .one
        case .one: return .off
        }
    }

    public var systemImage: String {
        switch self {
        case .off: return "repeat"
        case .all: return "repeat"
        case .one: return "repeat.1"
        }
    }
}

public enum AudioQualityTier: String, Hashable, Sendable {
    case hiResLossless = "Hi-Res Lossless"
    case lossless = "Lossless"
    case dolbyAtmos = "Dolby Atmos"
    case standard = "AAC"

    public var isLosslessOrBetter: Bool {
        self == .hiResLossless || self == .lossless || self == .dolbyAtmos
    }
}

public struct AudioQualityInfo: Hashable, Sendable {
    public let tier: AudioQualityTier
    public let codec: String
    public let sampleRateHz: Int?
    public let bitDepth: Int?
    public let bitrateKbps: Int?

    public init(
        tier: AudioQualityTier,
        codec: String,
        sampleRateHz: Int? = nil,
        bitDepth: Int? = nil,
        bitrateKbps: Int? = nil
    ) {
        self.tier = tier
        self.codec = codec
        self.sampleRateHz = sampleRateHz
        self.bitDepth = bitDepth
        self.bitrateKbps = bitrateKbps
    }

    public var badgeLabel: String {
        switch tier {
        case .hiResLossless: return "Hi-Res Lossless"
        case .lossless: return "Lossless"
        case .dolbyAtmos: return "Dolby Atmos"
        case .standard: return codec
        }
    }

    public var formattedSampleRate: String? {
        guard let hz = sampleRateHz, hz > 0 else { return nil }
        if hz % 1000 == 0 {
            return "\(hz / 1000) kHz"
        }
        return String(format: "%.1f kHz", Double(hz) / 1000.0)
    }

    public var technicalSummary: String {
        var parts: [String] = []
        if let bitDepth, bitDepth > 0 {
            parts.append("\(bitDepth)-bit")
        }
        if let sr = formattedSampleRate {
            parts.append(sr)
        }
        if !codec.isEmpty {
            parts.append(codec)
        }
        if let kbps = bitrateKbps, kbps > 0 {
            parts.append("\(kbps) kbps")
        }
        return parts.joined(separator: " / ")
    }
}

public enum TrackSource: Hashable, Sendable {
    case localFile(URL)
    case appleMusic(persistentID: String, fallbackURL: URL?)
    case demo(seed: Int)
}

public struct Track: Identifiable, Hashable, Sendable {
    public let id: String
    public let title: String
    public let artist: String
    public let albumTitle: String
    public let trackNumber: Int
    public let duration: TimeInterval
    public let isExplicit: Bool
    public let audioQuality: AudioQualityInfo?
    public let source: TrackSource

    public init(
        id: String,
        title: String,
        artist: String,
        albumTitle: String,
        trackNumber: Int,
        duration: TimeInterval,
        isExplicit: Bool = false,
        audioQuality: AudioQualityInfo? = nil,
        source: TrackSource
    ) {
        self.id = id
        self.title = title
        self.artist = artist
        self.albumTitle = albumTitle
        self.trackNumber = trackNumber
        self.duration = duration
        self.isExplicit = isExplicit
        self.audioQuality = audioQuality
        self.source = source
    }

    public var formattedDuration: String {
        TimeFormatter.format(duration)
    }
}

public struct Album: Identifiable, Sendable {
    public let id: String
    public let title: String
    public let artist: String
    public let year: String?
    public let genre: String?
    public let tracks: [Track]
    public let source: LibrarySource
    public let artworkData: Data?
    public let appleMusicSampleTrackID: String?

    public init(
        id: String,
        title: String,
        artist: String,
        year: String? = nil,
        genre: String? = nil,
        tracks: [Track],
        source: LibrarySource,
        artworkData: Data? = nil,
        appleMusicSampleTrackID: String? = nil
    ) {
        self.id = id
        self.title = title
        self.artist = artist
        self.year = year
        self.genre = genre
        self.tracks = tracks
        self.source = source
        self.artworkData = artworkData
        self.appleMusicSampleTrackID = appleMusicSampleTrackID
    }

    public var isExplicit: Bool {
        tracks.contains(where: \.isExplicit)
    }

    public var totalDuration: TimeInterval {
        tracks.reduce(0) { $0 + $1.duration }
    }

    public var subtitleSummary: String {
        var parts: [String] = []
        if let year, !year.isEmpty {
            parts.append(year)
        }
        let count = tracks.count
        let trackWord: String
        switch count {
        case 1: trackWord = "skladba"
        case 2, 3, 4: trackWord = "skladby"
        default: trackWord = "skladieb"
        }
        parts.append("\(count) \(trackWord)")
        if totalDuration > 0 {
            let minutes = Int(totalDuration / 60)
            parts.append("\(minutes) min")
        }
        return parts.joined(separator: " • ")
    }
}

/// Extracted 4-color ambient palette from album artwork for fluid full-screen Apple Music-style atmosphere.
public struct AmbientPalette: Equatable, Sendable {
    public let primaryR: Double
    public let primaryG: Double
    public let primaryB: Double
    public let secondaryR: Double
    public let secondaryG: Double
    public let secondaryB: Double
    public let tertiaryR: Double
    public let tertiaryG: Double
    public let tertiaryB: Double
    public let accentR: Double
    public let accentG: Double
    public let accentB: Double

    public init(
        primaryR: Double, primaryG: Double, primaryB: Double,
        secondaryR: Double, secondaryG: Double, secondaryB: Double,
        tertiaryR: Double? = nil, tertiaryG: Double? = nil, tertiaryB: Double? = nil,
        accentR: Double? = nil, accentG: Double? = nil, accentB: Double? = nil
    ) {
        self.primaryR = primaryR
        self.primaryG = primaryG
        self.primaryB = primaryB
        self.secondaryR = secondaryR
        self.secondaryG = secondaryG
        self.secondaryB = secondaryB
        self.tertiaryR = tertiaryR ?? primaryR * 0.72
        self.tertiaryG = tertiaryG ?? primaryG * 0.72
        self.tertiaryB = tertiaryB ?? primaryB * 0.80
        self.accentR = accentR ?? primaryR
        self.accentG = accentG ?? primaryG
        self.accentB = accentB ?? primaryB
    }

    public static let classicDark = AmbientPalette(
        primaryR: 0.14, primaryG: 0.24, primaryB: 0.44,
        secondaryR: 0.06, secondaryG: 0.10, secondaryB: 0.22,
        tertiaryR: 0.10, tertiaryG: 0.14, tertiaryB: 0.30,
        accentR: 0.20, accentG: 0.32, accentB: 0.54
    )

    public var primaryColor: Color { Color(red: primaryR, green: primaryG, blue: primaryB) }
    public var secondaryColor: Color { Color(red: secondaryR, green: secondaryG, blue: secondaryB) }
    public var tertiaryColor: Color { Color(red: tertiaryR, green: tertiaryG, blue: tertiaryB) }
    public var accentColor: Color { Color(red: accentR, green: accentG, blue: accentB) }
}

public enum TimeFormatter {
    public static func format(_ seconds: TimeInterval) -> String {
        guard seconds.isFinite, seconds >= 0 else { return "0:00" }
        let total = Int(seconds.rounded(.down))
        let hours = total / 3600
        let mins = (total % 3600) / 60
        let secs = total % 60
        if hours > 0 {
            return String(format: "%d:%02d:%02d", hours, mins, secs)
        }
        return String(format: "%d:%02d", mins, secs)
    }
}

/// Pure layout calculations for 3D Cover Flow (calibrated fusion of iPad Music Flow & iOS 17 Cover Flow).
public struct CoverTransform: Equatable, Sendable {
    public let xOffset: CGFloat
    public let angleDegrees: Double
    public let scale: CGFloat
    public let zIndex: Double
    public let opacity: Double
    public let dimming: Double
}

public enum CoverFlowLayoutMath {
    /// Computes authentic 3D Cover Flow geometry for an album at `delta = index - scrollPosition`.
    public static func transform(for delta: CGFloat, coverSize: CGFloat) -> CoverTransform {
        let absDelta = abs(delta)
        let sign: CGFloat = delta >= 0 ? 1 : -1

        // Smooth transition zone from center (-1...1) into dramatic 3D side wings
        let sideProgress = min(absDelta, 1.0)
        let eased = sideProgress * sideProgress * (3.0 - 2.0 * sideProgress)

        // Authentic inward cover tilt (~60° matches both iPad Music Flow & iOS 17 concept)
        let maxAngle: Double = 60.0
        let angleDegrees = Double(-sign) * maxAngle * Double(eased)

        // Tighter, dramatic fanning wings flanking a commanding centered hero cover
        let centerGap = coverSize * 0.72
        let stackSpacing = coverSize * 0.26
        let xOffset: CGFloat
        if absDelta <= 1.0 {
            xOffset = sign * centerGap * eased
        } else {
            xOffset = sign * (centerGap + (absDelta - 1.0) * stackSpacing)
        }

        // Hero cover pops boldly forward (1.0), side covers recede cleanly into depth
        let baseScale: CGFloat = 1.0 - 0.16 * eased
        let depthDecay: CGFloat = max(0, (absDelta - 1.0)) * 0.016
        let scale = max(0.66, baseScale - depthDecay)

        // Back-to-front painter's order (center on top)
        let zIndex = 1000.0 - Double(absDelta) * 10.0

        // Fade distant covers softly into the dark stage edges beyond 7 positions
        let opacity: Double
        if absDelta > 8.5 {
            opacity = 0.0
        } else if absDelta > 6.5 {
            opacity = Double(max(0, 1.0 - (absDelta - 6.5) / 2.0))
        } else {
            opacity = 1.0
        }

        // Depth shading on angled covers (preserves rich color while giving 3D separation)
        let dimming = min(0.56, Double(eased) * 0.20 + Double(max(0, absDelta - 1.0)) * 0.055)

        return CoverTransform(
            xOffset: xOffset,
            angleDegrees: angleDegrees,
            scale: scale,
            zIndex: zIndex,
            opacity: opacity,
            dimming: dimming
        )
    }
}
