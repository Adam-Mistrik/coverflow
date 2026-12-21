import Testing
@testable import CoverFlow

@Suite("CoverFlow Core Tests")
struct CoverFlowTests {
    @Test("Center cover is front-facing, full scale, and top zIndex")
    func centerCoverTransform() {
        let t = CoverFlowLayoutMath.transform(for: 0, coverSize: 280)
        #expect(abs(t.xOffset) < 0.001)
        #expect(abs(t.angleDegrees) < 0.001)
        #expect(abs(t.scale - 1.0) < 0.001)
        #expect(abs(t.zIndex - 1000.0) < 0.001)
        #expect(abs(t.opacity - 1.0) < 0.001)
        #expect(abs(t.dimming) < 0.001)
    }

    @Test("Left and right covers are symmetric and angled inward")
    func sideCoversSymmetric() {
        let left = CoverFlowLayoutMath.transform(for: -1, coverSize: 280)
        let right = CoverFlowLayoutMath.transform(for: 1, coverSize: 280)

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
        let mid = CoverFlowLayoutMath.transform(for: 4, coverSize: 280)
        let far = CoverFlowLayoutMath.transform(for: 9, coverSize: 280)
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

    @Test("Demo library provides 10 albums with valid artwork")
    func demoLibraryArtwork() {
        let albums = DemoLibraryProvider.makeDemoAlbums()
        #expect(albums.count == 10)
        for album in albums {
            #expect(!album.tracks.isEmpty)
            #expect((album.artworkData?.count ?? 0) > 1000)
        }
    }
}
