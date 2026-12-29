import CoreGraphics
import Testing

@testable import TouchbaraCore

@Suite("Mini screen projection")
struct MiniScreenProjectionTests {
    /// A display whose corner is not at the origin, so a projection that forgets the display's offset fails.
    /// It is 1024 by 768 points, so a 256 point map of it has a scale of exactly 4.
    static let display = CGRect(x: 1000, y: 500, width: 1024, height: 768)

    /// The test display on a 256 point map.
    static func projection() throws -> MiniScreenProjection {
        try #require(MiniScreenProjection(display: display, mapWidth: 256))
    }

    @Test("the scale is the display width over the map width")
    func scaleIsDisplayWidthOverMapWidth() throws {
        // Input: the 1024 point wide display on a 256 point map. Expected: a scale of 4 screen points per map point.
        let projection = try Self.projection()
        #expect(projection.scale == 4)
    }

    @Test("the top-left corner of the map is the top-left corner of the display")
    func mapOriginIsTheDisplayOrigin() throws {
        // Input: map point (0, 0). Expected: screen point (1000, 500), the display's top-left corner.
        let projection = try Self.projection()
        #expect(projection.screenPoint(fromMap: CGPoint(x: 0, y: 0)) == CGPoint(x: 1000, y: 500))
    }

    @Test("the far corner of the map is the bottom-right corner of the display")
    func mapFarCornerIsTheDisplayFarCorner() throws {
        // Input: map point (256, 192), the far corner of a 256 point wide map, which is 192 points tall at
        // this aspect ratio. Expected: screen point (2024, 1268), the display's bottom-right corner.
        let projection = try Self.projection()
        let corner = projection.screenPoint(fromMap: CGPoint(x: 256, y: 192))
        #expect(corner == CGPoint(x: 2024, y: 1268))
    }

    @Test("a screen point maps into the map and back to the same point")
    func screenPointRoundTripIsExact() throws {
        // Input: screen point (1040, 600). Expected: map point (10, 25), and the screen point (1040, 600)
        // again when the map point is projected back. Every value here is exact in binary, so the
        // comparison is exact.
        let projection = try Self.projection()
        let mapPoint = projection.mapPoint(fromScreen: CGPoint(x: 1040, y: 600))
        #expect(mapPoint == CGPoint(x: 10, y: 25))
        #expect(projection.screenPoint(fromMap: mapPoint) == CGPoint(x: 1040, y: 600))
    }

    @Test("on the real built-in display size a map point comes back within a billionth of a point")
    func realDisplaySizeRoundTrip() throws {
        // Input: the 1736 by 1133 built-in display on a 260 point map, and map point (123.4, 56.7).
        // Expected: a scale of 1736 over 260, and the map point back within 1e-9 points, which is the
        // rounding of the floating point division.
        let display = CGRect(x: 0, y: 0, width: 1736, height: 1133)
        let projection = try #require(MiniScreenProjection(display: display, mapWidth: 260))
        let screen = projection.screenPoint(fromMap: CGPoint(x: 123.4, y: 56.7))
        let back = projection.mapPoint(fromScreen: screen)
        #expect(abs(projection.scale - 1736.0 / 260.0) < 1e-9)
        #expect(abs(back.x - 123.4) < 1e-9)
        #expect(abs(back.y - 56.7) < 1e-9)
    }

    @Test("a screen rectangle becomes a map rectangle with its origin and size divided by the scale")
    func rectangleIsDividedByTheScale() throws {
        // Input: the screen rectangle (1100, 600, 200, 100) on the test display. Expected: the map
        // rectangle (25, 25, 50, 25), since (1100 - 1000) and (600 - 500) divided by 4 give the origin,
        // and the size divided by 4.
        let projection = try Self.projection()
        let rect = projection.mapRect(fromScreen: CGRect(x: 1100, y: 600, width: 200, height: 100))
        #expect(rect == CGRect(x: 25, y: 25, width: 50, height: 25))
    }

    @Test("a zero or negative map width, or a display with no width or no height, has no projection")
    func invalidSizesHaveNoProjection() {
        // Input: map widths 0 and -10 on the test display, and displays 0 points wide and 0 points tall.
        // Expected: nil in every case, so no scale is ever a division by zero.
        #expect(MiniScreenProjection(display: Self.display, mapWidth: 0) == nil)
        #expect(MiniScreenProjection(display: Self.display, mapWidth: -10) == nil)
        let noWidth = CGRect(x: 0, y: 0, width: 0, height: 768)
        let noHeight = CGRect(x: 0, y: 0, width: 1024, height: 0)
        #expect(MiniScreenProjection(display: noWidth, mapWidth: 256) == nil)
        #expect(MiniScreenProjection(display: noHeight, mapWidth: 256) == nil)
    }
}
