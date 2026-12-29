import CoreGraphics
import Foundation
import Testing

@testable import TouchbaraSystem

/// The events the poster builds for the two axes and for a momentum coast. Nothing here posts an event: each builder
/// returns the event, and the test reads it back.
@Suite("mini screen scroll poster axes")
struct MiniScreenScrollPosterAxesTests {
    /// The spot the events in these tests sit at, already in whole points.
    private let spot = CGPoint(x: 120, y: 301)

    /// Input: one changed phase of minus 7 across and 40 down. Expected: one continuous changed event with 40 on the
    /// vertical axis and minus 7 on the horizontal one. Why: one event carries both axes, so a diagonal swipe is one
    /// scroll, and the horizontal part is on the second wheel.
    @Test("one scroll event carries both axes, the horizontal one on the second wheel")
    func scrollEventCarriesBothAxes() throws {
        let event = try MiniScreenScrollPoster.scrollEvent(.changed, deltaX: -7, deltaY: 40, at: spot)
        #expect(event.type == .scrollWheel)
        #expect(event.getIntegerValueField(.scrollWheelEventPointDeltaAxis1) == 40)
        #expect(event.getIntegerValueField(.scrollWheelEventPointDeltaAxis2) == -7)
        #expect(event.getIntegerValueField(.scrollWheelEventScrollPhase) == 2)
        #expect(event.getIntegerValueField(.scrollWheelEventIsContinuous) == 1)
    }

    /// Input: a momentum begin, continue and end, each carrying 12 points down. Expected: the momentum phase numbers 1,
    /// 2 and 3, as CoreGraphics numbers them, no scroll phase on any of them, and the continuous flag set. Why: the
    /// system reads a coast from its momentum phase, and a scroll phase on a coast would read as a finger on the pad.
    @Test(
        "a momentum event carries its momentum phase and no scroll phase",
        arguments: zip([MiniScreenMomentumPhase.begin, .continued, .ended], [Int64(1), 2, 3]))
    func momentumEventCarriesItsPhase(phase: MiniScreenMomentumPhase, number: Int64) throws {
        let event = try MiniScreenScrollPoster.momentumEvent(phase, deltaX: 0, deltaY: 12, at: spot)
        #expect(event.type == .scrollWheel)
        #expect(event.getIntegerValueField(.scrollWheelEventMomentumPhase) == number)
        #expect(event.getIntegerValueField(.scrollWheelEventScrollPhase) == 0)
        #expect(event.getIntegerValueField(.scrollWheelEventIsContinuous) == 1)
        #expect(event.getIntegerValueField(.scrollWheelEventPointDeltaAxis1) == 12)
    }

    /// Input: a momentum continue of minus 3 across and 5 down, at 120.4 and 300.6. Expected: minus 3 on the horizontal
    /// axis, the mini screen's mark, and the location at the whole-point spot (120, 301). Why: a coast is marked as the
    /// mini screen's other events are, and it posts at the spot the swipe scrolls at.
    @Test("a momentum event carries both axes, the mini screen's mark and the whole-point spot")
    func momentumEventCarriesBothAxesMarkAndSpot() throws {
        let event = try MiniScreenScrollPoster.momentumEvent(
            .continued, deltaX: -3, deltaY: 5, at: CGPoint(x: 120.4, y: 300.6))
        #expect(event.getIntegerValueField(.scrollWheelEventPointDeltaAxis1) == 5)
        #expect(event.getIntegerValueField(.scrollWheelEventPointDeltaAxis2) == -3)
        #expect(event.getIntegerValueField(.eventSourceUserData) == MiniScreenScrollPoster.userDataMark)
        #expect(event.location == CGPoint(x: 120, y: 301))
    }

    /// Input: a spot with an infinite coordinate, for the two-axis builder and for the momentum builder. Expected: both
    /// refuse it. Why: a bad spot must not send a scroll or a coast anywhere.
    @Test("a spot that is not finite is refused by the two-axis and the momentum builders")
    func nonFiniteSpotIsRefusedByTheNewBuilders() {
        let bad = CGPoint(x: 0, y: CGFloat.infinity)
        #expect(throws: SystemError.self) {
            try MiniScreenScrollPoster.scrollEvent(.changed, deltaX: 1, deltaY: 1, at: bad)
        }
        #expect(throws: SystemError.self) {
            try MiniScreenScrollPoster.momentumEvent(.begin, deltaX: 1, deltaY: 1, at: bad)
        }
    }
}
