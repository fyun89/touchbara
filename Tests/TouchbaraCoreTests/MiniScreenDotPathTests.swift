import CoreGraphics
import Testing

@testable import TouchbaraCore

@Suite("Mini screen dot path")
struct MiniScreenDotPathTests {
    /// The screen spot of the pointer in these tests.
    static let spot = CGPoint(x: 400, y: 400)
    /// How far the dot starts from the pointer on either side: 24 points.
    static let lead: CGFloat = 24

    @Test("a finger moving up starts the dot below the pointer and moves it up through the pointer")
    func fingerUpRunsUp() throws {
        // Input: the pointer at (400, 400), a finger movement of (0, -10), which is up on the screen, and a
        // lead of 24. Expected: the dot starts at (400, 424), below the pointer, and ends at (400, 376), above it.
        let path = try #require(
            MiniScreenDotPath.points(spot: Self.spot, fingerDelta: CGVector(dx: 0, dy: -10), lead: Self.lead))
        #expect(path.start == CGPoint(x: 400, y: 424))
        #expect(path.end == CGPoint(x: 400, y: 376))
    }

    @Test("a finger moving down starts the dot above the pointer and moves it down through the pointer")
    func fingerDownRunsDown() throws {
        // Input: the pointer at (400, 400), a finger movement of (0, 10), which is down, and a lead of 24.
        // Expected: the dot starts at (400, 376), above the pointer, and ends at (400, 424), below it.
        let path = try #require(
            MiniScreenDotPath.points(spot: Self.spot, fingerDelta: CGVector(dx: 0, dy: 10), lead: Self.lead))
        #expect(path.start == CGPoint(x: 400, y: 376))
        #expect(path.end == CGPoint(x: 400, y: 424))
    }

    @Test("a finger moving left starts the dot right of the pointer and moves it left through the pointer")
    func fingerLeftRunsLeft() throws {
        // Input: the pointer at (400, 400), a finger movement of (-10, 0), which is left, and a lead of 24.
        // Expected: the dot starts at (424, 400), right of the pointer, and ends at (376, 400), left of it.
        let path = try #require(
            MiniScreenDotPath.points(spot: Self.spot, fingerDelta: CGVector(dx: -10, dy: 0), lead: Self.lead))
        #expect(path.start == CGPoint(x: 424, y: 400))
        #expect(path.end == CGPoint(x: 376, y: 400))
    }

    @Test("a finger moving right starts the dot left of the pointer and moves it right through the pointer")
    func fingerRightRunsRight() throws {
        // Input: the pointer at (400, 400), a finger movement of (10, 0), which is right, and a lead of 24.
        // Expected: the dot starts at (376, 400), left of the pointer, and ends at (424, 400), right of it.
        let path = try #require(
            MiniScreenDotPath.points(spot: Self.spot, fingerDelta: CGVector(dx: 10, dy: 0), lead: Self.lead))
        #expect(path.start == CGPoint(x: 376, y: 400))
        #expect(path.end == CGPoint(x: 424, y: 400))
    }

    @Test("a diagonal movement puts the pointer at the middle of the path, the lead away from each end")
    func diagonalPathPassesThroughThePointer() throws {
        // Input: the pointer at (400, 400), a finger movement of (3, 4), which has the unit direction (0.6, 0.8),
        // and a lead of 24. Expected: the dot starts at (385.6, 380.8) and ends at (414.4, 419.2). The pointer
        // is the midpoint, and each end is 24 points from it.
        let path = try #require(
            MiniScreenDotPath.points(spot: Self.spot, fingerDelta: CGVector(dx: 3, dy: 4), lead: Self.lead))
        #expect(abs(path.start.x - 385.6) < 1e-9)
        #expect(abs(path.start.y - 380.8) < 1e-9)
        #expect(abs(path.end.x - 414.4) < 1e-9)
        #expect(abs(path.end.y - 419.2) < 1e-9)
        #expect(abs((path.start.x + path.end.x) / 2 - 400) < 1e-9)
        #expect(abs((path.start.y + path.end.y) / 2 - 400) < 1e-9)
    }

    @Test("the length of the finger's movement does not change the lead, only its direction matters")
    func lengthOfMovementDoesNotChangeTheLead() throws {
        // Input: the pointer at (400, 400) and two upward finger movements, of 3 points and of 300 points.
        // Expected: the same path for both, since only the direction sets where the dot starts.
        let short = try #require(
            MiniScreenDotPath.points(spot: Self.spot, fingerDelta: CGVector(dx: 0, dy: -3), lead: Self.lead))
        let long = try #require(
            MiniScreenDotPath.points(spot: Self.spot, fingerDelta: CGVector(dx: 0, dy: -300), lead: Self.lead)
        )
        #expect(short.start == long.start)
        #expect(short.end == long.end)
    }

    @Test("no finger movement has no direction, so there is no dot")
    func noMovementHasNoDot() {
        // Input: a finger movement of (0, 0), and one with a value that is not a number. Expected: nil in both
        // cases, so no dot is drawn without a direction.
        let still = MiniScreenDotPath.points(
            spot: Self.spot, fingerDelta: CGVector(dx: 0, dy: 0), lead: Self.lead)
        let broken = MiniScreenDotPath.points(
            spot: Self.spot, fingerDelta: CGVector(dx: CGFloat.nan, dy: 0), lead: Self.lead)
        #expect(still == nil)
        #expect(broken == nil)
    }
}
