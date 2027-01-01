import CoreGraphics
import Testing

@testable import TouchbaraCore

@Suite("Reservation across an auto-hide change")
struct ReservationAutohideTransitionTests {
    static let visible = ReservationFixtures.bottom
    static let hidden = ReservationFixtures.environment(autohide: true)

    // Input: a row taken with auto-hide off (the visible Dock, extended upward), auto-hide now on, and the Dock
    // already hidden: zero height on the bottom edge. Expected: the hidden shape becomes the new original and the
    // row moves to the full-width strip. Why: while the Dock is hidden, the rect to put back is the hidden shape,
    // so the saved record must hold that shape.
    @Test("auto-hide on, Dock hidden: the hidden shape becomes the original and the row moves to the strip")
    func turningAutohideOnWithDockHiddenMovesRowToStrip() {
        let step = ReservationPlannerTests.plan(
            ReservationFixtures.hiddenOriginal, record: ReservationFixtures.savedRecord,
            environment: Self.hidden)
        #expect(
            step
                == .saveAndApply(
                    original: ReservationFixtures.hiddenOriginal, applied: ReservationFixtures.hiddenStrip))
    }

    // Input: the same record, auto-hide now on, and the Dock still showing the visible row the record holds.
    // Expected: the row is reapplied as the strip and the visible original is kept. Why: the original must stay
    // the visible Dock, so that turning auto-hide off again rebuilds the visible row from it.
    @Test("auto-hide on, Dock still on the visible row: the row becomes the strip and the original is kept")
    func turningAutohideOnWhileRowShownKeepsVisibleOriginal() {
        let step = ReservationPlannerTests.plan(
            ReservationFixtures.applied, record: ReservationFixtures.savedRecord, environment: Self.hidden)
        #expect(
            step == .reapply(original: ReservationFixtures.original, applied: ReservationFixtures.hiddenStrip)
        )
    }

    // Input: the record holding the visible original and the strip (auto-hide was turned on), then quit with
    // auto-hide on while the Dock shows the strip. Expected: the zero-height shape on the bottom edge, at the
    // original's left edge and width, which is what a hidden Dock shows, and not the visible original. Why: quit
    // follows the setting in force, so it must not put the visible row back against auto-hide.
    @Test("quit after auto-hide was turned on puts back the zero-height shape, never the visible original")
    func quitAfterTurningAutohideOnPutsBackHiddenShape() {
        let record = ReservationRecord(
            original: ReservationFixtures.original, applied: ReservationFixtures.hiddenStrip)
        let restored = ReservationPlanner.rectOnQuit(
            current: ReservationFixtures.hiddenStrip, record: record, autohide: true)
        let hiddenShape = DockRect(rect: CGRect(x: 192, y: 1133, width: 1352, height: 0), reason: 5)
        #expect(restored == hiddenShape)
        #expect(restored != ReservationFixtures.original)
    }

    // Input: the record holding the visible original and the strip (auto-hide was turned on), then auto-hide
    // turned off while the Dock still shows the strip. Expected: the visible row is rebuilt from the kept visible
    // original. Why: turning auto-hide off must bring the Dock back as the visible row it was, not as the hidden
    // shape.
    @Test("auto-hide turned off after the strip: the visible row is rebuilt from the kept visible original")
    func turningAutohideOffRebuildsVisibleRowFromOriginal() {
        let record = ReservationRecord(
            original: ReservationFixtures.original, applied: ReservationFixtures.hiddenStrip)
        let step = ReservationPlannerTests.plan(
            ReservationFixtures.hiddenStrip, record: record, environment: Self.visible)
        #expect(
            step == .reapply(original: ReservationFixtures.original, applied: ReservationFixtures.applied))
    }
}
