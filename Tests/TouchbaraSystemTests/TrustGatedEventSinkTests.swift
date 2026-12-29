import CoreGraphics
import Testing

@testable import TouchbaraCore
@testable import TouchbaraSystem

@Suite("Trust-gated event sink")
struct TrustGatedEventSinkTests {
    /// A sink that keeps the events it receives, in order, and posts nothing.
    final class RecordingSink: EventSink {
        private(set) var events: [CGEvent] = []

        func post(_ event: CGEvent) {
            events.append(event)
        }
    }

    /// A pointer move to a point on `y`, built and not posted.
    static func move(_ offset: CGFloat) throws -> CGEvent {
        try MiniScreenScrollPoster.pointerMoveEvent(at: CGPoint(x: 1, y: offset))
    }

    @Test("a post while Accessibility is on reaches the next sink, in order")
    func trustedPostsAreForwarded() throws {
        // Input: two events posted with Accessibility on. Expected: the next sink receives both, in order.
        let trust = TrustFlag()
        let next = RecordingSink()
        let gate = TrustGatedEventSink(isTrusted: { trust.isTrusted }, next: next)
        let first = try Self.move(10)
        let second = try Self.move(20)
        gate.post(first)
        gate.post(second)
        #expect(next.events.count == 2)
        #expect(next.events.first === first)
        #expect(next.events.last === second)
    }

    @Test("a post while Accessibility is off is dropped, so the next sink receives nothing")
    func untrustedPostIsDropped() throws {
        // Input: one event posted with Accessibility off. Expected: the next sink receives no event.
        let trust = TrustFlag()
        trust.isTrusted = false
        let next = RecordingSink()
        let gate = TrustGatedEventSink(isTrusted: { trust.isTrusted }, next: next)
        gate.post(try Self.move(10))
        #expect(next.events.isEmpty)
    }

    @Test(
        "trust is read at every post, so a post after trust returns goes through and one during the loss does not"
    )
    func trustIsReadAtEachPost() throws {
        // Input: a post with trust, a post without it, then a post with it again. Expected: the first and the
        // third reach the next sink and the second does not.
        let trust = TrustFlag()
        let next = RecordingSink()
        let gate = TrustGatedEventSink(isTrusted: { trust.isTrusted }, next: next)
        let kept = try Self.move(10)
        let lost = try Self.move(20)
        let again = try Self.move(30)
        gate.post(kept)
        trust.isTrusted = false
        gate.post(lost)
        trust.isTrusted = true
        gate.post(again)
        #expect(next.events.count == 2)
        #expect(next.events.first === kept)
        #expect(next.events.last === again)
    }
}
