import CoreGraphics
import Foundation
import Testing

@testable import TouchbaraCore
@testable import TouchbaraSystem

/// The two axes of a swipe. One scroll change carries both axes, and each axis keeps its own part that is not whole.
/// The horizontal axis is the second wheel. Like the vertical one, it passes its movement on unchanged, so content
/// follows the finger (natural scrolling). Driven by the fakes of the swipe session world: nothing posts or waits.
@Suite("mini screen swipe session axes")
struct MiniScreenSwipeSessionAxesTests {
    /// Input: after the began phase, 5 points across and 25 down. Expected: one change that carries both axes,
    /// plus 25 on the vertical axis and plus 5 on the horizontal one. Why: a diagonal finger movement must scroll
    /// both ways in one event, or its sideways part is lost.
    @Test("a diagonal movement posts one change that carries both axes")
    func diagonalMovementPostsOneChangeWithBothAxes() throws {
        let rig = try startedRig()
        try rig.session.scroll(by: CGVector(dx: 5, dy: 25))
        #expect(rig.trace.events.count == 3)
        let change = try #require(rig.trace.events.last)
        #expect(change.getIntegerValueField(.scrollWheelEventPointDeltaAxis1) == 25)
        #expect(change.getIntegerValueField(.scrollWheelEventPointDeltaAxis2) == 5)
    }

    /// Input: after the began phase, 30 points across and no vertical part. Expected: one change on the horizontal
    /// axis only, plus 30, and nothing on the vertical axis. Why: a sideways swipe must scroll on its own, not be
    /// dropped.
    @Test("a sideways movement posts a change on the horizontal axis only")
    func sidewaysMovementPostsAHorizontalChange() throws {
        let rig = try startedRig()
        try rig.session.scroll(by: CGVector(dx: 30, dy: 0))
        #expect(rig.trace.events.count == 3)
        let change = try #require(rig.trace.events.last)
        #expect(change.getIntegerValueField(.scrollWheelEventPointDeltaAxis1) == 0)
        #expect(change.getIntegerValueField(.scrollWheelEventPointDeltaAxis2) == 30)
    }

    /// Input: after the began phase, 30 points left (minus 30), then 30 points right (plus 30). Expected: the first
    /// posts minus 30 on the horizontal axis and the second posts plus 30. Why: the two directions must scroll
    /// opposite ways, and the horizontal axis keeps its sign as the vertical one does, so content follows the finger.
    @Test(
        "the horizontal movement keeps its sign, as the vertical one does",
        arguments: zip([CGFloat(-30), 30], [Int32(-30), 30]))
    func horizontalSignKeepsLikeTheVerticalOne(movement: CGFloat, expected: Int32) throws {
        let rig = try startedRig()
        try rig.session.scroll(by: CGVector(dx: movement, dy: 0))
        let change = try #require(rig.trace.events.last)
        #expect(change.getIntegerValueField(.scrollWheelEventPointDeltaAxis2) == Int64(expected))
    }

    /// Input: after the began phase, 0.6 points on both axes, then 0.6 on the horizontal axis alone, then 0.6 on the
    /// vertical axis alone. Expected: nothing posts for the first move. The second posts one horizontal pixel and
    /// leaves the vertical 0.6 owed, and the third posts one vertical pixel. Why: each axis carries its own part
    /// that is not whole, so one axis never spends the other's remainder.
    @Test("each axis carries its own part that is not whole")
    func eachAxisCarriesItsOwnRemainder() throws {
        let rig = try startedRig()
        try rig.session.scroll(by: CGVector(dx: 0.6, dy: 0.6))
        #expect(rig.trace.entries.last == "scroll began 0")
        try rig.session.scroll(by: CGVector(dx: 0.6, dy: 0))
        let horizontal = try #require(rig.trace.events.last)
        #expect(horizontal.getIntegerValueField(.scrollWheelEventPointDeltaAxis1) == 0)
        #expect(horizontal.getIntegerValueField(.scrollWheelEventPointDeltaAxis2) == 1)
        try rig.session.scroll(by: CGVector(dx: 0, dy: 0.6))
        let vertical = try #require(rig.trace.events.last)
        #expect(vertical.getIntegerValueField(.scrollWheelEventPointDeltaAxis1) == 1)
        #expect(vertical.getIntegerValueField(.scrollWheelEventPointDeltaAxis2) == 0)
    }

    /// Input: after the began phase, a horizontal movement that is not a number. Expected: a refusal, and the end goes
    /// out first, as it does for a vertical movement. Why: a bad horizontal movement must not leave the swipe open at
    /// the window server.
    @Test("a horizontal movement that is not a number ends the swipe like a vertical one does")
    func notANumberHorizontalMovementEndsTheSwipe() throws {
        let rig = try startedRig()
        let error = try #require(throws: SystemError.self) {
            try rig.session.scroll(by: CGVector(dx: CGFloat.nan, dy: 0))
        }
        guard case .refused = error else {
            Issue.record("a horizontal movement that is not a number should be refused, got \(error)")
            return
        }
        #expect(rig.trace.entries == wholeSwipe())
        #expect(!rig.session.isActive)
    }

    /// Input: a swipe begins, so its began phase has gone out, then an infinite horizontal movement arrives.
    /// Expected: a refusal, after the ended phase has gone out, and the swipe is no longer active. Why: the began
    /// phase is open at the window server, so the error must close it.
    @Test("an infinite horizontal movement after begin ends the swipe with its ended phase")
    func infiniteHorizontalMovementAfterBeganEndsTheSwipe() throws {
        let rig = Rig()
        try rig.session.begin(target: target, spot: spot)
        let error = try #require(throws: SystemError.self) {
            try rig.session.scroll(by: CGVector(dx: CGFloat.infinity, dy: 0))
        }
        guard case .refused = error else {
            Issue.record("a horizontal movement that is infinite should be refused, got \(error)")
            return
        }
        #expect(rig.trace.entries == wholeSwipe())
        #expect(!rig.session.isActive)
    }
}
