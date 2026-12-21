import AppKit
import Testing
@testable import CoverFlow

@Suite("CoverFlow Core Tests")
struct CoverFlowTests {
    @Test("Center cover is front-facing, full scale, and top zIndex")
    func centerCoverTransform() {
        let t = CoverFlowLayoutMath.transform(for: 0, coverSize: 320)
        #expect(abs(t.xOffset) < 0.001)
        #expect(abs(t.angleDegrees) < 0.001)
        #expect(abs(t.scale - 1.0) < 0.001)
        #expect(abs(t.zIndex - 1000.0) < 0.001)
        #expect(abs(t.opacity - 1.0) < 0.001)
        #expect(abs(t.dimming) < 0.001)
    }

    @Test("Left and right covers are symmetric and angled inward")
    func sideCoversSymmetric() {
        let left = CoverFlowLayoutMath.transform(for: -1, coverSize: 320)
        let right = CoverFlowLayoutMath.transform(for: 1, coverSize: 320)

        #expect(abs(left.xOffset + right.xOffset) < 0.001)
        #expect(abs(left.angleDegrees + right.angleDegrees) < 0.001)
        #expect(left.angleDegrees > 55.0)
        #expect(right.angleDegrees < -55.0)
        #expect(abs(left.scale - right.scale) < 0.001)
        #expect(left.scale < 1.0)
        #expect(left.zIndex < 1000.0)
    }

    @Test("Distant covers fade smoothly into the dark stage")
    func distantCoversFade() {
        let mid = CoverFlowLayoutMath.transform(for: 4, coverSize: 320)
        let far = CoverFlowLayoutMath.transform(for: 9, coverSize: 320)
        #expect(abs(mid.opacity - 1.0) < 0.001)
        #expect(abs(far.opacity) < 0.001)
        #expect(far.zIndex < mid.zIndex)
    }

    @Test("TimeFormatter formats seconds, minutes, and hours")
    func timeFormatting() {
        #expect(TimeFormatter.format(0) == "0:00")
        #expect(TimeFormatter.format(65) == "1:05")
        #expect(TimeFormatter.format(3661) == "1:01:01")
        #expect(TimeFormatter.format(-5) == "0:00")
    }

    @Test("Demo library provides 10 albums with valid artwork and color palettes")
    func demoLibraryArtworkAndPalette() {
        let albums = DemoLibraryProvider.makeDemoAlbums()
        #expect(albums.count == 10)
        for album in albums {
            #expect(!album.tracks.isEmpty)
            #expect((album.artworkData?.count ?? 0) > 1000)
            let img = album.artworkData.flatMap { NSImage(data: $0) }
            #expect(img != nil)
            let palette = ArtworkColorExtractor.extractPalette(from: img)
            #expect(palette.primaryR >= 0 && palette.primaryR <= 1)
            #expect(palette.primaryG >= 0 && palette.primaryG <= 1)
            #expect(palette.primaryB >= 0 && palette.primaryB <= 1)
        }
    }

    @Test("LRC lyrics parser extracts timestamps and tracks active line")
    func lrcLyricsParsing() {
        let sample = """
        [00:02.50] First line
        [00:10.00] Second line
        [01:05.25] Chorus line
        """
        let lyrics = LyricsService.parseLRC(sample, sourceLabel: "Test")
        #expect(lyrics.isSynced == true)
        #expect(lyrics.lines.count == 3)
        #expect(lyrics.lines[0].text == "First line")
        #expect(abs((lyrics.lines[2].time ?? 0) - 65.25) < 0.01)
        #expect(lyrics.activeLineIndex(at: 0.0) == nil)
        #expect(lyrics.activeLineIndex(at: 3.0) == 0)
        #expect(lyrics.activeLineIndex(at: 12.0) == 1)
        #expect(lyrics.activeLineIndex(at: 70.0) == 2)
    }

    @Test("AudioQualityInfo formats sample rates and technical specs accurately")
    func audioQualityFormatting() {
        let hiRes = AudioQualityInfo(tier: .hiResLossless, codec: "ALAC", sampleRateHz: 96000, bitDepth: 24, bitrateKbps: 2840)
        #expect(hiRes.badgeLabel == "Hi-Res Lossless")
        #expect(hiRes.formattedSampleRate == "96 kHz")
        #expect(hiRes.technicalSummary == "24-bit / 96 kHz / ALAC / 2840 kbps")

        let cd = AudioQualityInfo(tier: .lossless, codec: "FLAC", sampleRateHz: 44100, bitDepth: 16, bitrateKbps: 1411)
        #expect(cd.badgeLabel == "Lossless")
        #expect(cd.formattedSampleRate == "44.1 kHz")
        #expect(cd.tier.isLosslessOrBetter == true)
    }
}
