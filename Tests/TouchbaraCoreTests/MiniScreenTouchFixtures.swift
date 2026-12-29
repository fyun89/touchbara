import CoreGraphics
import Testing

@testable import TouchbaraCore

/// The shared inputs of the mini screen touch tests: the test projection and the window a touch lands on.
enum MiniScreenTouchFixtures {
    /// The test display: 1024 by 768 points at the origin, shown on a 256 point map, so one map point is four points.
    static let display = CGRect(x: 0, y: 0, width: 1024, height: 768)

    /// The test projection. Its scale is exactly 4, so every expected screen value is exact in binary.
    static func projection() throws -> MiniScreenProjection {
        try #require(MiniScreenProjection(display: display, mapWidth: 256))
    }

    /// The Safari window that a touch on the map lands on in most tests.
    static let safari = MiniScreenTarget(windowNumber: 42, ownerPID: 100)
}

/// A touch surface with fixed answers: the window a touch lands on (nil for empty ground), and whether a window
/// above that window covers the spot.
struct StubTouchSurface: MiniScreenTouchSurface {
    /// The window every touch on the map lands on, or nil for empty ground.
    let hit: MiniScreenTarget?
    /// Whether a window above the target covers the spot.
    let covered: Bool

    func target(atMapPoint point: CGPoint) -> MiniScreenTarget? {
        hit
    }

    func isCovered(_ spot: CGPoint, above target: MiniScreenTarget) -> Bool {
        covered
    }

    /// The spot itself when nothing covers it, and nil when something does, as the covered rule had it before the
    /// spot choice. The stub never moves a spot.
    func scrollSpot(for spot: CGPoint, above target: MiniScreenTarget) -> CGPoint? {
        covered ? nil : spot
    }
}
