import CoreGraphics

/// Passes each posted event on to `next` only while this process is trusted for Accessibility. The trust is read at
/// each post, so a swipe that outlives the trust posts nothing more.
public final class TrustGatedEventSink: EventSink {
    private let isTrusted: () -> Bool
    private let next: any EventSink

    public init(isTrusted: @escaping () -> Bool, next: any EventSink) {
        self.isTrusted = isTrusted
        self.next = next
    }

    public func post(_ event: CGEvent) {
        guard isTrusted() else { return }
        next.post(event)
    }
}
