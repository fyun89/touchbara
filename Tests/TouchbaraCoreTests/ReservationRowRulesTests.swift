import CoreGraphics
import Testing

@testable import TouchbaraCore

/// The row rules that depend on the saved row's shape (a strip or a visible row), and the rule for a zero-height
/// rect or original while auto-hide is off.
@Suite("Reservation row rules")
struct ReservationRowRulesTests {
    static let bottom = ReservationFixtures.bottom
    /// The visible Dock rect at the strip's height for a 60 point bar, extended upward by the bar.
    static let extended60 = DockRect(rect: CGRect(x: 417, y: 1013, width: 902, height: 120), reason: 5)
    /// The same visible Dock rect extended upward by a 40 point bar.
    static let extended40 = DockRect(rect: CGRect(x: 417, y: 1033, width: 902, height: 100), reason: 5)

    @Test("a saved row is the strip unless it keeps the Dock's left edge and width")
    func savedStripIsRecognisedByShape() {
        #expect(ReservationPlanner.isStripRow(ReservationFixtures.hiddenRecord))
        #expect(!ReservationPlanner.isStripRow(ReservationFixtures.savedRecord))
    }

    @Test("a visible Dock rect at the strip's height is extended, not taken for the strip")
    func visibleRectAtStripHeightIsExtended() {
        let step = ReservationPlannerTests.plan(
            ReservationFixtures.revealed, record: ReservationFixtures.hiddenRecord60, barHeight: 60,
            environment: Self.bottom)
        #expect(step == .saveAndApply(original: ReservationFixtures.revealed, applied: Self.extended60))
    }

    @Test("quit leaves a visible Dock rect at the strip's height alone")
    func quitLeavesVisibleRectAtStripHeightAlone() {
        let restored = ReservationPlanner.rectOnQuit(
            current: ReservationFixtures.revealed, record: ReservationFixtures.hiddenRecord60)
        #expect(restored == nil)
    }

    @Test("the controller extends a visible Dock rect at the strip's height and saves it")
    func controllerExtendsVisibleRectAtStripHeight() throws {
        let rig = ReservationControllerTests.Rig(
            dockRect: ReservationFixtures.revealed, record: ReservationFixtures.hiddenRecord60)
        try rig.controller(barHeight: 60).tick(
            current: ReservationFixtures.revealed, environment: Self.bottom)
        #expect(rig.dock.rect == Self.extended60)
        #expect(
            rig.store.record
                == ReservationRecord(original: ReservationFixtures.revealed, applied: Self.extended60))
        #expect(rig.log.events == ["save", "set"])
    }

    @Test("the controller leaves a visible Dock rect at the strip's height alone on quit")
    func controllerQuitLeavesVisibleRectAlone() throws {
        let rig = ReservationControllerTests.Rig(
            dockRect: ReservationFixtures.revealed, record: ReservationFixtures.hiddenRecord60)
        try rig.controller(barHeight: 60).restoreOnQuit(current: ReservationFixtures.revealed)
        #expect(rig.dock.setCount == 0)
        #expect(rig.store.record == ReservationFixtures.hiddenRecord60)
    }

    @Test("with auto-hide off, a zero-height rect is never extended and no record is made")
    func zeroHeightRectIsNotExtendedWithoutAutohide() {
        let step = ReservationPlannerTests.plan(ReservationFixtures.hiddenOriginal, environment: Self.bottom)
        #expect(step == .none)
    }

    @Test("with auto-hide off, a zero-height rect puts the saved original back and clears the record")
    func zeroHeightRectRestoresOriginalWithoutAutohide() {
        let step = ReservationPlannerTests.plan(
            ReservationFixtures.hiddenOriginal, record: ReservationFixtures.hiddenRecord,
            environment: Self.bottom)
        #expect(step == .restore(original: ReservationFixtures.hiddenOriginal))
    }

    @Test("quit with auto-hide off puts back a zero-height original from the bar's own row")
    func quitFromOwnRowPutsBackZeroHeightWithoutAutohide() {
        let restored = ReservationPlanner.rectOnQuit(
            current: ReservationFixtures.hiddenStrip, record: ReservationFixtures.hiddenRecord)
        #expect(restored == ReservationFixtures.hiddenOriginal)
    }

    @Test("with auto-hide off, the controller puts the zero-height original back and clears")
    func controllerRestoresZeroHeightOriginalWithoutAutohide() throws {
        let rig = ReservationControllerTests.Rig(
            dockRect: ReservationFixtures.hiddenStrip, record: ReservationFixtures.hiddenRecord)
        try rig.controller().tick(current: ReservationFixtures.hiddenStrip, environment: Self.bottom)
        #expect(rig.dock.rect == ReservationFixtures.hiddenOriginal)
        #expect(rig.store.record == nil)
        #expect(rig.log.events == ["set", "clear"])
    }

    @Test("after that restore, the zero-height rect is left alone until the Dock's real rect arrives")
    func waitsForRealRectAfterRestore() throws {
        let rig = ReservationControllerTests.Rig(
            dockRect: ReservationFixtures.hiddenOriginal, record: ReservationFixtures.hiddenRecord)
        let controller = rig.controller()
        try controller.tick(current: ReservationFixtures.hiddenOriginal, environment: Self.bottom)
        try controller.tick(current: ReservationFixtures.hiddenOriginal, environment: Self.bottom)
        #expect(rig.log.events == ["set", "clear"])
        rig.dock.rect = ReservationFixtures.revealed
        try controller.tick(current: ReservationFixtures.revealed, environment: Self.bottom)
        #expect(rig.dock.rect == Self.extended40)
        #expect(
            rig.store.record
                == ReservationRecord(original: ReservationFixtures.revealed, applied: Self.extended40))
        #expect(rig.log.events == ["set", "clear", "save", "set"])
    }

    @Test("quit with auto-hide off makes the controller put back a zero-height original")
    func controllerQuitPutsBackZeroHeightWithoutAutohide() throws {
        let rig = ReservationControllerTests.Rig(
            dockRect: ReservationFixtures.hiddenOriginal, record: ReservationFixtures.hiddenRecord)
        try rig.controller().restoreOnQuit(current: ReservationFixtures.hiddenOriginal)
        #expect(rig.dock.setCount == 1)
        #expect(rig.store.record == nil)
        #expect(rig.log.events == ["set", "clear"])
    }
}
