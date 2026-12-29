import CoreGraphics
import Foundation
import Testing

@testable import TouchbaraSystem

/// The events `MiniScreenScrollPoster` builds and posts for a swipe. Nothing here posts an event or moves the
/// pointer: the sink is a fake that records what it is given, and the events are read back.
@Suite("mini screen scroll poster")
struct MiniScreenScrollPosterTests {
    /// Records the events a poster posts, in order.
    private final class RecordingSink: EventSink {
        private(set) var events: [CGEvent] = []

        func post(_ event: CGEvent) {
            events.append(event)
        }
    }

    /// The spot the swipes in these tests scroll at, already in whole points.
    private let spot = CGPoint(x: 120, y: 301)

    /// Input: a swipe posted as began with no distance, changed by 40 pixels, then ended with no
    /// distance, all at one spot. Expected: three events in that order, with the phase numbers
    /// CoreGraphics gives them, 1, 2 and 4. Why: the system reads a scroll gesture from its phases,
    /// so the order and the numbers are part of the contract the system reads.
    @Test("a swipe posts began, changed and ended in that order, with CoreGraphics' phase numbers")
    func swipePostsPhasesInOrder() throws {
        let sink = RecordingSink()
        let poster = MiniScreenScrollPoster(sink: sink)
        try poster.postScroll(.began, pixels: 0, at: spot)
        try poster.postScroll(.changed, pixels: 40, at: spot)
        try poster.postScroll(.ended, pixels: 0, at: spot)
        #expect(sink.events.map { $0.getIntegerValueField(.scrollWheelEventScrollPhase) } == [1, 2, 4])
    }

    /// Input: one changed phase of 40 pixels at the spot. Expected: a continuous scroll event with 40
    /// pixels on the vertical axis and 0 on the horizontal one. Why: pixel units keep the distance
    /// exact, and a swipe never scrolls sideways.
    @Test("a scroll is a continuous pixel scroll on the vertical axis only")
    func scrollIsContinuousPixelsOnVerticalAxis() throws {
        let event = try MiniScreenScrollPoster.scrollEvent(.changed, pixels: 40, at: spot)
        #expect(event.type == .scrollWheel)
        #expect(event.getIntegerValueField(.scrollWheelEventIsContinuous) == 1)
        #expect(event.getIntegerValueField(.scrollWheelEventPointDeltaAxis1) == 40)
        #expect(event.getIntegerValueField(.scrollWheelEventPointDeltaAxis2) == 0)
    }

    /// Input: a changed phase of 40 pixels, then one of minus 40 pixels. Expected: the vertical delta
    /// keeps its sign, so the two scroll opposite ways. Why: the sign sets the direction of the scroll,
    /// and a flipped sign would move the pane the wrong way.
    @Test(
        "the sign of the pixels is kept, so a positive and a negative distance scroll opposite ways",
        arguments: [Int32(40), -40])
    func pixelSignIsKept(pixels: Int32) throws {
        let event = try MiniScreenScrollPoster.scrollEvent(.changed, pixels: pixels, at: spot)
        #expect(event.getIntegerValueField(.scrollWheelEventPointDeltaAxis1) == Int64(pixels))
    }

    /// Input: a scroll at the spot (120.4, 300.6). Expected: the event's location is (120, 301), the
    /// spot in whole points. Why: the event is routed to the pane under its location, and a whole-point
    /// spot keeps the scroll and the pointer move on the same point.
    @Test("the event is at the spot, rounded to whole points")
    func eventIsAtTheWholePointSpot() throws {
        let sink = RecordingSink()
        let poster = MiniScreenScrollPoster(sink: sink)
        try poster.postScroll(.changed, pixels: 40, at: CGPoint(x: 120.4, y: 300.6))
        #expect(sink.events.map(\.location) == [CGPoint(x: 120, y: 301)])
    }

    /// Input: a full swipe of three phases. Expected: every event carries the mini screen's user-data mark.
    /// Why: the map and the notch ignore events Touchbara posted itself, so the mark is the second guard
    /// against a swipe feeding back into the map.
    @Test("every event carries the mini screen's user-data mark")
    func everyEventCarriesTheMark() throws {
        let sink = RecordingSink()
        let poster = MiniScreenScrollPoster(sink: sink)
        try poster.postScroll(.began, pixels: 0, at: spot)
        try poster.postScroll(.changed, pixels: 40, at: spot)
        try poster.postScroll(.ended, pixels: 0, at: spot)
        let marks = sink.events.map { $0.getIntegerValueField(.eventSourceUserData) }
        #expect(marks == Array(repeating: MiniScreenScrollPoster.userDataMark, count: 3))
    }

    /// Input: a pointer move to the spot, then a full swipe. Expected: four events are posted, a mouse
    /// move and three scrolls, and nothing else. Why: the mini screen only moves the pointer and scrolls, so
    /// no mouse button and no key event can leave it.
    @Test("no posted event is a mouse button or a key event")
    func noButtonOrKeyEventIsPosted() throws {
        let sink = RecordingSink()
        let poster = MiniScreenScrollPoster(sink: sink)
        try poster.movePointer(to: spot)
        try poster.postScroll(.began, pixels: 0, at: spot)
        try poster.postScroll(.changed, pixels: 40, at: spot)
        try poster.postScroll(.ended, pixels: 0, at: spot)
        #expect(sink.events.count == 4)
        #expect(sink.events.allSatisfy { $0.type == .scrollWheel || $0.type == .mouseMoved })
    }

    /// Input: a pointer move to (100.4, 200.6). Expected: one mouse-moved event at (100, 201), carrying
    /// the mark. Why: the pointer moves by a posted move, and the move lands on the same whole-point spot
    /// the scrolls use.
    @Test("a pointer move posts one mouse-moved event at the whole-point spot")
    func pointerMovePostsOneMouseMovedEventAtTheWholePointSpot() throws {
        let sink = RecordingSink()
        let poster = MiniScreenScrollPoster(sink: sink)
        try poster.movePointer(to: CGPoint(x: 100.4, y: 200.6))
        #expect(sink.events.map(\.type) == [.mouseMoved])
        #expect(sink.events.map(\.location) == [CGPoint(x: 100, y: 201)])
        let marks = sink.events.map { $0.getIntegerValueField(.eventSourceUserData) }
        #expect(marks == [MiniScreenScrollPoster.userDataMark])
    }

    /// Input: a spot with a NaN or an infinite coordinate. Expected: a pointer move and a scroll both
    /// throw `SystemError.refused`, and neither posts an event. Why: a bad spot must not send the pointer
    /// or a scroll anywhere.
    @Test(
        "a spot that is not finite is refused, and neither the pointer nor a scroll moves",
        arguments: [
            CGPoint(x: CGFloat.nan, y: 0),
            CGPoint(x: 0, y: CGFloat.infinity),
            CGPoint(x: -CGFloat.infinity, y: CGFloat.nan)
        ])
    func nonFiniteSpotIsRefused(badSpot: CGPoint) throws {
        let sink = RecordingSink()
        let poster = MiniScreenScrollPoster(sink: sink)
        let moveError = try #require(throws: SystemError.self) { try poster.movePointer(to: badSpot) }
        guard case .refused = moveError else {
            Issue.record("a pointer move to a spot that is not finite should be refused, got \(moveError)")
            return
        }
        let scrollError = try #require(throws: SystemError.self) {
            try poster.postScroll(.changed, pixels: 40, at: badSpot)
        }
        guard case .refused = scrollError else {
            Issue.record("a scroll at a spot that is not finite should be refused, got \(scrollError)")
            return
        }
        #expect(sink.events.isEmpty)
    }
}
