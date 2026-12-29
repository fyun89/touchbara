import CoreGraphics
import Testing

@testable import TouchbaraCore
@testable import TouchbaraSystem

/// The coordinator's route for a cancelled swipe: the touch adapter sends `.cancelSwipe`, and it must reach the
/// session as a cancel.
@Suite("Mini screen coordinator cancel")
struct MiniScreenCoordinatorCancelTests {
    @Test("a cancelSwipe command through the coordinator reaches the session as a cancel, not an end")
    func cancelSwipeReachesTheSession() {
        // Input: the panel shown on a bar, a swipe begun on a listed window (42 of process 99), then a cancelSwipe
        // command handled by the coordinator. Expected: the session's last call is "cancel" and it was never asked to
        // "end". Why: the adapter is in the app target, which has no tests, so this arm is the only link proven here.
        let rig = CoordinatorRig()
        let swipeTarget = MiniScreenTarget(windowNumber: 42, ownerPID: 99)
        rig.coordinator.setBar(MiniScreenFixtures.bar)
        rig.coordinator.start()
        rig.coordinator.handle(.beginSwipe(target: swipeTarget, spot: CGPoint(x: 500, y: 500)))
        rig.coordinator.handle(.cancelSwipe)
        #expect(rig.session.log.last == "cancel")
        #expect(!rig.session.log.contains("end"))
    }
}
