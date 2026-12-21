import AppKit
import Foundation

public enum LibrarySource: String, CaseIterable, Identifiable, Sendable {
    case local = "Lokálna hudba"
    case appleMusic = "Apple Music"
    case demo = "Ukážka"

    public var id: String { rawValue }

    public var systemImage: String {
        switch self {
        case .local: return "folder.fill"
        case .appleMusic: return "music.note"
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

public enum TrackSource: Hashable, Sendable {
    case localFile(URL)
    case appleMusic(persistentID: String)
    case demo(seed: Int)
}

public struct Track: Identifiable, Hashable, Sendable {
    public let id: String
    public let title: String
    public let artist: String
    public let albumTitle: String
    public let trackNumber: Int
    public let duration: TimeInterval
    public let source: TrackSource

    public init(
        id: String,
        title: String,
        artist: String,
        albumTitle: String,
        trackNumber: Int,
        duration: TimeInterval,
        source: TrackSource
    ) {
        self.id = id
        self.title = title
        self.artist = artist
        self.albumTitle = albumTitle
        self.trackNumber = trackNumber
        self.duration = duration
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

/// Pure layout calculations for classic iOS 6 / iTunes 3D Cover Flow.
public struct CoverTransform: Equatable, Sendable {
    public let xOffset: CGFloat
    public let angleDegrees: Double
    public let scale: CGFloat
    public let zIndex: Double
    public let opacity: Double
    public let dimming: Double
}

public enum CoverFlowLayoutMath {
    /// Computes authentic classic Cover Flow geometry for an album at `delta = index - scrollPosition`.
    public static func transform(for delta: CGFloat, coverSize: CGFloat) -> CoverTransform {
        let absDelta = abs(delta)
        let sign: CGFloat = delta >= 0 ? 1 : -1

        // Smooth transition zone from center (-1...1) into side stacks
        let sideProgress = min(absDelta, 1.0)
        // Smoothstep easing for buttery rotation out of center
        let eased = sideProgress * sideProgress * (3.0 - 2.0 * sideProgress)

        // Classic iOS/iTunes cover tilt is ~62° facing inward toward the viewer
        let maxAngle: Double = 62.0
        let angleDegrees = Double(-sign) * maxAngle * Double(eased)

        // Horizontal spacing: generous gap next to centered album, tight overlapping stack further out
        let centerGap = coverSize * 0.78
        let stackSpacing = coverSize * 0.25
        let xOffset: CGFloat
        if absDelta <= 1.0 {
            xOffset = sign * centerGap * eased
        } else {
            xOffset = sign * (centerGap + (absDelta - 1.0) * stackSpacing)
        }

        // Center cover pops forward (1.0), side covers recede slightly (0.82 -> 0.74)
        let baseScale: CGFloat = 1.0 - 0.18 * eased
        let depthDecay: CGFloat = max(0, (absDelta - 1.0)) * 0.014
        let scale = max(0.68, baseScale - depthDecay)

        // Proper back-to-front painter's order (center on top)
        let zIndex = 1000.0 - Double(absDelta) * 10.0

        // Fade distant covers gently into the dark stage beyond 7 positions
        let opacity: Double
        if absDelta > 8.5 {
            opacity = 0.0
        } else if absDelta > 6.5 {
            opacity = Double(max(0, 1.0 - (absDelta - 6.5) / 2.0))
        } else {
            opacity = 1.0
        }

        // Subtle shading on angled side covers (simulates classic iOS overhead spotlight)
        let dimming = min(0.58, Double(eased) * 0.24 + Double(max(0, absDelta - 1.0)) * 0.055)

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
