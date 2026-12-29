import CoreGraphics
import Testing

@testable import TouchbaraCore
@testable import TouchbaraSystem

/// The refresh hands the touch surface the panel's frame, so a swipe's spot can be kept clear of the panel. The frame
/// is the scene's, the target frame of the panel. Driven by the coordinator's fakes, and nothing posts an event.
@Suite("mini screen coordinator surface panel frame")
struct MiniScreenCoordinatorPanelFrameTests {
    @Test("a refresh gives the touch surface the scene's panel frame")
    func refreshGivesTheSurfaceThePanelFrame() {
        // Input: the panel is shown over the bar, and the refresh runs once at start. Expected: the panel frame the
        // scene holds is not nil, and the surface handed to the presenter carries that same frame. Why: the spot
        // choice keeps a swipe clear of the panel, and it needs the frame to do so.
        let rig = CoordinatorRig()
        rig.source.reads = [MiniScreenFixtures.read(number: 5, pid: 10)]
        rig.source.regularApps = [10: "Mail"]
        rig.coordinator.setBar(MiniScreenFixtures.bar)
        rig.coordinator.start()
        let panelFrame = rig.coordinator.scene.panelFrame
        #expect(panelFrame != nil)
        #expect(rig.presenter.outlineShows.last?.surface.panelFrame == panelFrame)
    }
}
