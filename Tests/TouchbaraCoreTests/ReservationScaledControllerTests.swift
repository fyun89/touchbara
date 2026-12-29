import CoreGraphics
import Testing

@testable import TouchbaraCore

/// The reservation controller when the bar is drawn at a scaled height. Each test builds the controller for the height
/// it tests with, as `ReservationService` does for the bar's real height, and checks the writes that follow.
@Suite("Reservation controller at a scaled bar height")
struct ReservationScaledControllerTests {
    typealias Rig = ReservationControllerTests.Rig

    @Test("a relaunch with no record saves the Dock's rect and applies the 34 point row")
    func noRecordAppliesScaledRow() throws {
        // Input: the Dock's own rect, no record, a controller for 34 points. Expected: save, then set the 34 point row,
        // and the record keeps the Dock's own rect as its original.
        let rig = Rig(dockRect: ReservationFixtures.original)
        try rig.controller(barHeight: 34).tick(
            current: rig.dock.rect, environment: ReservationFixtures.bottom)
        #expect(rig.dock.rect == ReservationScaledFixtures.applied34)
        #expect(rig.store.record == ReservationScaledFixtures.savedRecord34)
        #expect(rig.log.events == ["save", "set"])
    }

    @Test("a 40 point row goes to 34 points and back, and each change is rebuilt from the same original")
    func ownRowGoesDownAndBack() throws {
        // Input: the 40 point row with its record, a controller for 34 points, then a controller for 40 points on the
        // row just set. Expected: one save and one set per change, and the original stays the Dock's own rect.
        let rig = Rig(dockRect: ReservationFixtures.applied, record: ReservationFixtures.savedRecord)
        try rig.controller(barHeight: 34).tick(
            current: rig.dock.rect, environment: ReservationFixtures.bottom)
        #expect(rig.dock.rect == ReservationScaledFixtures.applied34)
        try rig.controller(barHeight: 40).tick(
            current: rig.dock.rect, environment: ReservationFixtures.bottom)
        #expect(rig.dock.rect == ReservationFixtures.applied)
        #expect(rig.store.record == ReservationFixtures.savedRecord)
        #expect(rig.log.events == ["save", "set", "save", "set"])
    }

    @Test("a relaunch at 34 points keeps the saved original of the 40 point row, so it is not a new original")
    func relaunchKeepsSavedOriginal() throws {
        // Input: the 40 point row and its record from an earlier launch, a controller for 34 points. Expected: the 34
        // point row is set and the record still holds the Dock's own rect as its original, not the 40 point row.
        let rig = Rig(dockRect: ReservationFixtures.applied, record: ReservationFixtures.savedRecord)
        try rig.controller(barHeight: 34).tick(
            current: rig.dock.rect, environment: ReservationFixtures.bottom)
        #expect(rig.store.record == ReservationScaledFixtures.savedRecord34)
        #expect(rig.dock.rect == ReservationScaledFixtures.applied34)
    }

    @Test("a row the Dock widened is rebuilt at 34 points and saved from the Dock's own height at its width")
    func widenedRowIsRebuiltAtNewHeight() throws {
        // Input: the 40 point row the Dock widened to 1397 points, its saved record, a controller for 34 points.
        // Expected: one save and one set. The original is the Dock's own 63 point rect at 1397 points wide, and the
        // Dock is left with the 34 point row at that width.
        let rig = Rig(
            dockRect: ReservationScaledFixtures.widenedApplied40, record: ReservationFixtures.savedRecord)
        try rig.controller(barHeight: 34).tick(
            current: rig.dock.rect, environment: ReservationFixtures.bottom)
        #expect(rig.dock.rect == ReservationScaledFixtures.widenedApplied34)
        #expect(rig.store.record == ReservationScaledFixtures.widenedRecord34)
        #expect(rig.log.events == ["save", "set"])
    }

    @Test("a widened row already at the bar's height writes nothing")
    func widenedRowAtBarHeightWritesNothing() throws {
        // Input: the 34 point row the Dock widened, its record saved at 34 points, a controller for 34 points.
        // Expected: no save and no set, because the row already has the bar's height.
        let rig = Rig(
            dockRect: ReservationScaledFixtures.widenedApplied34,
            record: ReservationScaledFixtures.savedRecord34)
        try rig.controller(barHeight: 34).tick(
            current: rig.dock.rect, environment: ReservationFixtures.bottom)
        #expect(rig.log.events.isEmpty)
    }

    @Test("after a widened row is rebuilt at a new height, the next tick on that row writes nothing")
    func nextTickAfterWidenedRebuildWritesNothing() throws {
        // Input: the widened 40 point row, a controller for 34 points, and two ticks on the Dock's reported rect.
        // Expected: the first tick saves and sets the 34 point row. The second finds that row in place and
        // writes nothing.
        let rig = Rig(
            dockRect: ReservationScaledFixtures.widenedApplied40, record: ReservationFixtures.savedRecord)
        let controller = rig.controller(barHeight: 34)
        try controller.tick(current: rig.dock.rect, environment: ReservationFixtures.bottom)
        try controller.tick(current: rig.dock.rect, environment: ReservationFixtures.bottom)
        #expect(rig.dock.rect == ReservationScaledFixtures.widenedApplied34)
        #expect(rig.log.events == ["save", "set"])
    }

    @Test("a refused write for a widened row at a new height keeps the previous record")
    func refusedWidenedRebuildKeepsRecord() {
        // Input: the widened 40 point row with its saved record, the Dock refusing writes, a controller for 34 points.
        // Expected: one write is attempted and refused, the Dock keeps its 40 point row, and the record is the saved
        // one again, so the next launch still matches what the Dock shows.
        let rig = Rig(
            dockRect: ReservationScaledFixtures.widenedApplied40, record: ReservationFixtures.savedRecord)
        rig.dock.refuseSets = true
        #expect(throws: FakeError.self) {
            try rig.controller(barHeight: 34).tick(
                current: rig.dock.rect, environment: ReservationFixtures.bottom)
        }
        #expect(rig.dock.writeAttempts == 1)
        #expect(rig.dock.rect == ReservationScaledFixtures.widenedApplied40)
        #expect(rig.store.record == ReservationFixtures.savedRecord)
    }

    @Test("quitting after a widened row was rebuilt restores the Dock's own height at its new width")
    func quitRestoresOwnHeightAfterWidenedRebuild() throws {
        // Input: the widened 40 point row, a 34 point tick that rebuilds it, then quit. Expected: the rebuilt row is
        // set first, and quitting puts back the Dock's own 63 point rect at its new width and clears the record.
        let rig = Rig(
            dockRect: ReservationScaledFixtures.widenedApplied40, record: ReservationFixtures.savedRecord)
        try rig.controller(barHeight: 34).tick(
            current: rig.dock.rect, environment: ReservationFixtures.bottom)
        #expect(rig.dock.rect == ReservationScaledFixtures.widenedApplied34)
        try rig.controller().restoreOnQuit(current: rig.dock.rect)
        #expect(rig.dock.rect == ReservationScaledFixtures.dockOwnWidened)
        #expect(rig.store.record == nil)
    }

    @Test("with auto-hide on, the strip is rebuilt flush with the bottom edge at a 34 point bar")
    func stripFollowsNewHeight() throws {
        // Input: the 40 point strip with its record (a zero-height original), a controller for 34 points, auto-hide on.
        // Expected: the strip is set at 34 points, and the record keeps the zero-height original.
        let hidden = ReservationFixtures.environment(autohide: true)
        let rig = Rig(dockRect: ReservationFixtures.hiddenStrip, record: ReservationFixtures.hiddenRecord)
        try rig.controller(barHeight: 34).tick(current: rig.dock.rect, environment: hidden)
        #expect(rig.dock.rect == ReservationScaledFixtures.hiddenStrip34)
        let expected = ReservationRecord(
            original: ReservationFixtures.hiddenOriginal, applied: ReservationScaledFixtures.hiddenStrip34)
        #expect(rig.store.record == expected)
        #expect(rig.log.events == ["save", "set"])
    }

    @Test("with auto-hide on, a revealed Dock at a new bar height writes nothing and keeps the record")
    func revealedDockWritesNothingAtNewHeight() throws {
        // Input: the Dock revealed over the 40 point strip, its record, a controller for 34 points, auto-hide on.
        // Expected: no save and no set. The revealed Dock is left alone, and the record waits for the Dock to hide.
        let hidden = ReservationFixtures.environment(autohide: true)
        let rig = Rig(dockRect: ReservationFixtures.revealed, record: ReservationFixtures.hiddenRecord)
        try rig.controller(barHeight: 34).tick(current: rig.dock.rect, environment: hidden)
        #expect(rig.log.events.isEmpty)
        #expect(rig.store.record == ReservationFixtures.hiddenRecord)
    }

    @Test("a tick's bar height overrides the height the controller was built with")
    func tickHeightOverridesBuiltHeight() throws {
        // Input: no record, a controller built for 40 points, and a tick that passes the 34 point height, as the app
        // does on every tick. Expected: the 34 point row is saved and set, as if the controller had been built for 34.
        let rig = Rig(dockRect: ReservationFixtures.original)
        try rig.controller(barHeight: 40).tick(
            current: rig.dock.rect, environment: ReservationFixtures.bottom, barHeight: 34)
        #expect(rig.dock.rect == ReservationScaledFixtures.applied34)
        #expect(rig.store.record == ReservationScaledFixtures.savedRecord34)
    }

    @Test("a refused write stops reserving for the session, so a tick at a new height writes nothing")
    func refusalHoldsAcrossHeights() {
        // Input: no record, the Dock refusing writes, a controller built for 40 points, and one refused tick. Writes
        // then work again, and the next tick passes a 34 point height. Expected: the next tick throws the same
        // refusal without a write attempt, so the Dock sees one attempt in all and keeps its original rect.
        let rig = Rig(dockRect: ReservationFixtures.original)
        rig.dock.refuseSets = true
        let controller = rig.controller(barHeight: 40)
        #expect(throws: FakeError.self) {
            try controller.tick(current: rig.dock.rect, environment: ReservationFixtures.bottom)
        }
        rig.dock.refuseSets = false
        #expect(throws: FakeError.self) {
            try controller.tick(
                current: rig.dock.rect, environment: ReservationFixtures.bottom, barHeight: 34)
        }
        #expect(rig.dock.writeAttempts == 1)
        #expect(rig.dock.rect == ReservationFixtures.original)
    }
}
