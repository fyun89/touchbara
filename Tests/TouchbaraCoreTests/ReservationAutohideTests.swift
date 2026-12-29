import CoreGraphics
import Testing

@testable import TouchbaraCore

@Suite("Reservation with auto-hide")
struct ReservationAutohideTests {
    static let hidden = ReservationFixtures.environment(autohide: true)
    static let bottom = ReservationFixtures.bottom

    @Test("a revealed Dock over the strip is left alone: no write, record kept")
    func revealedDockOverStripIsLeftAlone() {
        let step = ReservationPlannerTests.plan(
            ReservationFixtures.revealed, record: ReservationFixtures.hiddenRecord,
            environment: Self.hidden)
        #expect(step == .none)
    }

    @Test("with a 60 point bar, a revealed Dock at the bar's height is left alone")
    func revealedDockAtBarHeightIsLeftAlone() {
        let step = ReservationPlannerTests.plan(
            ReservationFixtures.revealed, record: ReservationFixtures.hiddenRecord60, barHeight: 60,
            environment: Self.hidden)
        #expect(step == .none)
    }

    @Test("a visible row follows the Dock's width, so a rewritten width still matches")
    func visibleRowMatchesAnyWidth() {
        let rewritten = CGRect(x: 169, y: 1030, width: 1397, height: 103)
        #expect(
            ReservationPlanner.hasRow(
                rewritten, applied: ReservationFixtures.applied.rect, widthMustMatch: false))
    }

    @Test("a saved strip needs its width too, so a revealed Dock of another width is not the row")
    func stripRowNeedsItsWidth() {
        let revealed = ReservationFixtures.revealed.rect
        let strip = ReservationFixtures.hiddenStrip60.rect
        #expect(!ReservationPlanner.hasRow(revealed, applied: strip, widthMustMatch: true))
    }

    @Test("auto-hide off, the Dock still on the strip puts the zero-height original back")
    func toggleOffRestoresHiddenOriginal() {
        let step = ReservationPlannerTests.plan(
            ReservationFixtures.hiddenStrip, record: ReservationFixtures.hiddenRecord,
            environment: Self.bottom)
        #expect(step == .restore(original: ReservationFixtures.hiddenOriginal))
    }

    @Test("auto-hide off, a revealed Dock is captured as the original and extended upward")
    func toggleOffCapturesRevealedDock() {
        let visible = DockRect(rect: CGRect(x: 417, y: 1033, width: 902, height: 100), reason: 5)
        let step = ReservationPlannerTests.plan(
            ReservationFixtures.revealed, record: ReservationFixtures.hiddenRecord,
            environment: Self.bottom)
        #expect(step == .saveAndApply(original: ReservationFixtures.revealed, applied: visible))
    }

    @Test("the auto-hide strip is wanted only for an auto-hidden bottom Dock on the main screen")
    func stripIsWantedOnlyForAutohideBottomOnMain() {
        let leftHidden = ReservationFixtures.environment(edge: .left, autohide: true)
        let otherScreen = ReservationFixtures.environment(autohide: true, onMainScreen: false)
        #expect(ReservationPlanner.usesAutohideStrip(Self.hidden))
        #expect(!ReservationPlanner.usesAutohideStrip(Self.bottom))
        #expect(!ReservationPlanner.usesAutohideStrip(leftHidden))
        #expect(!ReservationPlanner.usesAutohideStrip(otherScreen))
    }

    @Test("quit with auto-hide on puts back the zero-height rect while the Dock is hidden")
    func quitWhileHiddenPutsBackZeroHeight() {
        let restored = ReservationPlanner.rectOnQuit(
            current: ReservationFixtures.hiddenStrip,
            record: ReservationFixtures.hiddenRecord, autohide: true)
        #expect(restored == ReservationFixtures.hiddenOriginal)
    }

    @Test("quit with auto-hide on puts back the zero-height rect while the Dock is revealed")
    func quitWhileRevealedPutsBackZeroHeight() {
        let restored = ReservationPlanner.rectOnQuit(
            current: ReservationFixtures.revealed,
            record: ReservationFixtures.hiddenRecord, autohide: true)
        #expect(restored == ReservationFixtures.hiddenOriginal)
    }

    @Test("quit with auto-hide on uses the zero-height shape even if the original was revealed")
    func quitPutsBackZeroHeightOverRevealedOriginal() {
        // The original's left edge and width (417 and 902) are kept, on the bottom edge (y 1133).
        let restored = ReservationPlanner.rectOnQuit(
            current: ReservationFixtures.hiddenStrip,
            record: ReservationFixtures.revealedOriginalRecord, autohide: true)
        #expect(restored == ReservationFixtures.hiddenOriginal)
    }

    @Test("quit with auto-hide on leaves alone a rect off the bottom edge or too tall")
    func quitLeavesAloneRectOffBottomOrTall() {
        let raised = DockRect(rect: CGRect(x: 417, y: 1000, width: 902, height: 50), reason: 5)
        let tall = DockRect(rect: CGRect(x: 0, y: 0, width: 1736, height: 1133), reason: 5)
        let record = ReservationFixtures.hiddenRecord
        #expect(ReservationPlanner.rectOnQuit(current: raised, record: record, autohide: true) == nil)
        #expect(ReservationPlanner.rectOnQuit(current: tall, record: record, autohide: true) == nil)
    }

    @Test("quit with auto-hide off puts back the zero-height original when the Dock shows zero height")
    func quitWithoutAutohidePutsBackZeroHeight() {
        let restored = ReservationPlanner.rectOnQuit(
            current: ReservationFixtures.hiddenOriginal, record: ReservationFixtures.hiddenRecord)
        #expect(restored == ReservationFixtures.hiddenOriginal)
    }

    @Test("on quit with auto-hide, the controller restores the zero-height rect and clears")
    func controllerRestoresZeroHeightOnQuit() throws {
        let rig = ReservationControllerTests.Rig(
            dockRect: ReservationFixtures.hiddenStrip, record: ReservationFixtures.revealedOriginalRecord)
        try rig.controller().restoreOnQuit(current: ReservationFixtures.hiddenStrip, autohide: true)
        #expect(rig.dock.rect == ReservationFixtures.hiddenOriginal)
        #expect(rig.store.record == nil)
        #expect(rig.log.events == ["set", "clear"])
    }

    @Test("with auto-hide off, the controller leaves a revealed rect alone and keeps the record")
    func controllerLeavesRevealedRectAloneWithoutAutohide() throws {
        let rig = ReservationControllerTests.Rig(
            dockRect: ReservationFixtures.revealed, record: ReservationFixtures.hiddenRecord)
        try rig.controller().restoreOnQuit(current: ReservationFixtures.revealed)
        #expect(rig.dock.setCount == 0)
        #expect(rig.store.record == ReservationFixtures.hiddenRecord)
    }
}
