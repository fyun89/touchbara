import CoreGraphics
import Testing

@testable import TouchbaraCore

final class FakeDock: DockRectProviding {
    var rect: DockRect
    /// When set, every write throws, as a refused SkyLight call does.
    var refuseSets = false
    private(set) var setCount = 0
    /// Every call to `setRect`, refused or not. A refused write is not logged or counted in `setCount`.
    private(set) var writeAttempts = 0
    private(set) var lastSet: DockRect?
    private let log: EventLog

    init(rect: DockRect, log: EventLog) {
        self.rect = rect
        self.log = log
    }

    func setRect(_ value: DockRect) throws {
        writeAttempts += 1
        if refuseSets { throw FakeError.setRefused }
        rect = value
        setCount += 1
        lastSet = value
        log.record("set")
    }
}

final class FakeStore: ReservationStoring {
    var record: ReservationRecord?
    var failSave = false
    var failLoad = false
    var failClear = false
    private let log: EventLog

    init(record: ReservationRecord?, log: EventLog) {
        self.record = record
        self.log = log
    }

    func load() throws -> ReservationRecord? {
        if failLoad { throw FakeError.loadRefused }
        return record
    }

    func save(_ record: ReservationRecord) throws {
        if failSave { throw FakeError.saveRefused }
        log.record("save")
        self.record = record
    }

    func clear() throws {
        if failClear { throw FakeError.clearRefused }
        log.record("clear")
        record = nil
    }
}

@Suite("Reservation controller")
struct ReservationControllerTests {
    /// A fake Dock and a fake store that share one event log.
    struct Rig {
        let log = EventLog()
        let dock: FakeDock
        let store: FakeStore

        init(dockRect: DockRect, record: ReservationRecord? = nil) {
            dock = FakeDock(rect: dockRect, log: log)
            store = FakeStore(record: record, log: log)
        }

        func controller(barHeight: CGFloat = 40) -> ReservationController {
            ReservationController(provider: dock, store: store, barHeight: barHeight)
        }
    }

    @Test("the first tick saves the record before it sets the rect")
    func savesBeforeSetting() throws {
        let rig = Rig(dockRect: ReservationFixtures.original)
        try rig.controller().tick(current: rig.dock.rect, environment: ReservationFixtures.bottom)
        #expect(rig.log.events == ["save", "set"])
        #expect(rig.dock.rect == ReservationFixtures.applied)
        #expect(rig.store.record == ReservationFixtures.savedRecord)
    }

    @Test("later ticks with the row in place write nothing")
    func idleTicksWriteNothing() throws {
        let rig = Rig(dockRect: ReservationFixtures.original)
        let controller = rig.controller()
        try controller.tick(current: rig.dock.rect, environment: ReservationFixtures.bottom)
        try controller.tick(current: rig.dock.rect, environment: ReservationFixtures.bottom)
        #expect(rig.log.events == ["save", "set"])
    }

    @Test("a failed save throws and leaves the Dock untouched")
    func failedSaveLeavesDockAlone() {
        let rig = Rig(dockRect: ReservationFixtures.original)
        rig.store.failSave = true
        #expect(throws: FakeError.self) {
            try rig.controller().tick(current: rig.dock.rect, environment: ReservationFixtures.bottom)
        }
        #expect(rig.dock.setCount == 0)
    }

    @Test("a failed load throws and leaves the Dock untouched")
    func failedLoadThrows() {
        let rig = Rig(dockRect: ReservationFixtures.original)
        rig.store.failLoad = true
        #expect(throws: FakeError.self) {
            try rig.controller().tick(current: rig.dock.rect, environment: ReservationFixtures.bottom)
        }
        #expect(rig.dock.setCount == 0)
    }

    @Test("a Dock rewrite becomes the new original and the row is applied again")
    func dockRewriteBecomesOriginal() throws {
        let rig = Rig(dockRect: ReservationFixtures.original)
        let controller = rig.controller()
        try controller.tick(current: rig.dock.rect, environment: ReservationFixtures.bottom)
        let rewritten = DockRect(rect: CGRect(x: 169, y: 1070, width: 1397, height: 63), reason: 5)
        rig.dock.rect = rewritten
        try controller.tick(current: rig.dock.rect, environment: ReservationFixtures.bottom)
        let reapplied = DockRect(rect: CGRect(x: 169, y: 1030, width: 1397, height: 103), reason: 5)
        #expect(rig.store.record?.original == rewritten)
        #expect(rig.dock.rect == reapplied)
        #expect(rig.log.events == ["save", "set", "save", "set"])
    }

    @Test("quitting restores the original while the row is still ours, sets before it clears the record")
    func quitRestoresOriginal() throws {
        let rig = Rig(dockRect: ReservationFixtures.original)
        let controller = rig.controller()
        try controller.tick(current: rig.dock.rect, environment: ReservationFixtures.bottom)
        try controller.restoreOnQuit(current: rig.dock.rect)
        #expect(rig.dock.rect == ReservationFixtures.original)
        #expect(rig.store.record == nil)
        #expect(rig.log.events == ["save", "set", "set", "clear"])
    }

    @Test("quitting with a row the Dock rewrote restores the original height at the Dock's width")
    func quitRestoresWithTheDocksWidth() throws {
        let rig = Rig(dockRect: ReservationFixtures.original)
        let controller = rig.controller()
        try controller.tick(current: rig.dock.rect, environment: ReservationFixtures.bottom)
        rig.dock.rect = DockRect(rect: CGRect(x: 169, y: 1030, width: 1397, height: 103), reason: 5)
        try controller.restoreOnQuit(current: rig.dock.rect)
        let restored = DockRect(rect: CGRect(x: 169, y: 1070, width: 1397, height: 63), reason: 5)
        #expect(rig.dock.rect == restored)
        #expect(rig.dock.setCount == 2)
        #expect(rig.store.record == nil)
    }

    @Test("quitting leaves a rect the Dock replaced without the row alone and keeps the record")
    func quitLeavesReplacedRectAlone() throws {
        let rig = Rig(dockRect: ReservationFixtures.original)
        let controller = rig.controller()
        try controller.tick(current: rig.dock.rect, environment: ReservationFixtures.bottom)
        let replaced = DockRect(rect: CGRect(x: 169, y: 1070, width: 1397, height: 63), reason: 5)
        rig.dock.rect = replaced
        try controller.restoreOnQuit(current: rig.dock.rect)
        #expect(rig.dock.rect == replaced)
        #expect(rig.dock.setCount == 1)
        #expect(rig.store.record != nil)
    }

    @Test("quitting with no record does nothing")
    func quitWithoutRecord() throws {
        let rig = Rig(dockRect: ReservationFixtures.original)
        try rig.controller().restoreOnQuit(current: rig.dock.rect)
        #expect(rig.log.events.isEmpty)
    }

    @Test("a second controller on the same record and Dock does not stack a second row")
    func secondControllerDoesNotStack() throws {
        let rig = Rig(dockRect: ReservationFixtures.original)
        try rig.controller().tick(current: rig.dock.rect, environment: ReservationFixtures.bottom)
        try rig.controller().tick(current: rig.dock.rect, environment: ReservationFixtures.bottom)
        #expect(rig.dock.setCount == 1)
        #expect(rig.dock.rect == ReservationFixtures.applied)
    }

    @Test("after a crash the saved original is kept, the row is not stacked, and quitting restores it")
    func crashRecoveryUsesSavedOriginal() throws {
        let rig = Rig(
            dockRect: ReservationFixtures.applied, record: ReservationFixtures.savedRecord)
        let controller = rig.controller()
        try controller.tick(current: rig.dock.rect, environment: ReservationFixtures.bottom)
        #expect(rig.dock.setCount == 0)
        try controller.restoreOnQuit(current: rig.dock.rect)
        #expect(rig.dock.rect == ReservationFixtures.original)
        #expect(rig.store.record == nil)
    }

    @Test("after a crash with a new bar height the row is rebuilt from the saved original")
    func crashWithNewBarHeight() throws {
        let rig = Rig(
            dockRect: ReservationFixtures.applied, record: ReservationFixtures.savedRecord)
        try rig.controller(barHeight: 50).tick(
            current: rig.dock.rect, environment: ReservationFixtures.bottom)
        let taller = DockRect(rect: CGRect(x: 192, y: 1020, width: 1352, height: 113), reason: 5)
        #expect(rig.dock.rect == taller)
        #expect(
            rig.store.record
                == ReservationRecord(original: ReservationFixtures.original, applied: taller))
        #expect(rig.log.events == ["save", "set"])
    }

    @Test("moving the Dock to a side restores the original and clears the record")
    func sideDockRestores() throws {
        let rig = Rig(
            dockRect: ReservationFixtures.applied, record: ReservationFixtures.savedRecord)
        try rig.controller().tick(current: rig.dock.rect, environment: ReservationFixtures.left)
        #expect(rig.dock.rect == ReservationFixtures.original)
        #expect(rig.store.record == nil)
        #expect(rig.log.events == ["set", "clear"])
    }

    @Test("the reason value read from the system is passed back unchanged when the rect is set")
    func reasonPassedBack() throws {
        let rig = Rig(dockRect: DockRect(rect: ReservationFixtures.original.rect, reason: 7))
        try rig.controller().tick(current: rig.dock.rect, environment: ReservationFixtures.bottom)
        #expect(rig.dock.lastSet?.reason == 7)
        #expect(rig.store.record?.applied.reason == 7)
    }

    @Test("a tall Dock rect is never extended, so nothing is written")
    func tallRectWritesNothing() throws {
        let tall = DockRect(rect: CGRect(x: 0, y: 0, width: 1736, height: 1133), reason: 5)
        let rig = Rig(dockRect: tall)
        try rig.controller().tick(current: rig.dock.rect, environment: ReservationFixtures.bottom)
        #expect(rig.log.events.isEmpty)
    }

    @Test("a failed clear after a restore converges on the next tick")
    func clearFailureConverges() throws {
        let rig = Rig(
            dockRect: ReservationFixtures.applied, record: ReservationFixtures.savedRecord)
        rig.store.failClear = true
        #expect(throws: FakeError.self) {
            try rig.controller().tick(current: rig.dock.rect, environment: ReservationFixtures.left)
        }
        #expect(rig.dock.rect == ReservationFixtures.original)
        rig.store.failClear = false
        try rig.controller().tick(current: rig.dock.rect, environment: ReservationFixtures.left)
        #expect(rig.store.record == nil)
        #expect(rig.dock.setCount == 1)
    }

    @Test("a failed load during quit throws and leaves the Dock untouched")
    func quitLoadFailureLeavesDockAlone() {
        let rig = Rig(
            dockRect: ReservationFixtures.applied, record: ReservationFixtures.savedRecord)
        rig.store.failLoad = true
        #expect(throws: FakeError.self) {
            try rig.controller().restoreOnQuit(current: rig.dock.rect)
        }
        #expect(rig.dock.setCount == 0)
    }

    @Test("with the auto-hide strip wanted, a saved row is reapplied as the strip")
    func autohideReappliesStrip() throws {
        let rig = Rig(
            dockRect: ReservationFixtures.applied, record: ReservationFixtures.savedRecord)
        let hidden = DockEnvironment(
            edge: .bottom, autohide: true, isOnMainScreen: true,
            screenFrame: ReservationFixtures.screen)
        try rig.controller().tick(current: rig.dock.rect, environment: hidden)
        let strip = DockRect(rect: CGRect(x: 0, y: 1093, width: 1736, height: 40), reason: 5)
        #expect(rig.dock.rect == strip)
        #expect(rig.log.events == ["save", "set"])
    }

    @Test("a crash between the save and the set re-applies the row without saving the record again")
    func crashAfterSaveReappliesWithoutSaving() throws {
        let rig = Rig(
            dockRect: ReservationFixtures.original, record: ReservationFixtures.savedRecord)
        try rig.controller().tick(current: rig.dock.rect, environment: ReservationFixtures.bottom)
        #expect(rig.dock.rect == ReservationFixtures.applied)
        #expect(rig.store.record == ReservationFixtures.savedRecord)
        #expect(rig.log.events == ["set"])
    }
    @Test("a refused Dock write throws and stops reserving for the session, keeping the record")
    func refusedWriteStopsReserving() {
        let rig = Rig(dockRect: ReservationFixtures.original)
        rig.dock.refuseSets = true
        let controller = rig.controller()
        #expect(throws: FakeError.self) {
            try controller.tick(current: rig.dock.rect, environment: ReservationFixtures.bottom)
        }
        #expect(rig.store.record == ReservationFixtures.savedRecord)
        #expect(throws: FakeError.self) {
            try controller.tick(current: rig.dock.rect, environment: ReservationFixtures.bottom)
        }
        #expect(rig.dock.writeAttempts == 1)
        #expect(rig.log.events == ["save"])
    }

    @Test("a refused restore on quit throws and keeps the record, so the next launch does not stack a row")
    func refusedRestoreKeepsRecord() {
        let rig = Rig(dockRect: ReservationFixtures.applied, record: ReservationFixtures.savedRecord)
        rig.dock.refuseSets = true
        #expect(throws: FakeError.self) {
            try rig.controller().restoreOnQuit(current: rig.dock.rect)
        }
        #expect(rig.store.record == ReservationFixtures.savedRecord)
    }

    @Test("a refused re-apply saves the previous record again, so it still matches the Dock")
    func refusedReapplyKeepsPreviousRecord() {
        let rig = Rig(dockRect: ReservationFixtures.applied, record: ReservationFixtures.savedRecord)
        rig.dock.refuseSets = true
        #expect(throws: FakeError.self) {
            try rig.controller(barHeight: 50).tick(
                current: rig.dock.rect, environment: ReservationFixtures.bottom)
        }
        #expect(rig.dock.rect == ReservationFixtures.applied)
        #expect(rig.store.record == ReservationFixtures.savedRecord)
    }

    @Test("after a refused re-apply, quitting still restores the original and clears the record")
    func refusedReapplyCanStillBeUndone() throws {
        let rig = Rig(dockRect: ReservationFixtures.applied, record: ReservationFixtures.savedRecord)
        rig.dock.refuseSets = true
        #expect(throws: FakeError.self) {
            try rig.controller(barHeight: 50).tick(
                current: rig.dock.rect, environment: ReservationFixtures.bottom)
        }
        rig.dock.refuseSets = false
        try rig.controller().restoreOnQuit(current: rig.dock.rect)
        #expect(rig.dock.rect == ReservationFixtures.original)
        #expect(rig.store.record == nil)
    }

    @Test("a tick returns the record in force after it, so the caller does not load the record again")
    func tickReturnsRecordInForce() throws {
        let rig = Rig(dockRect: ReservationFixtures.original)
        let controller = rig.controller()
        let saved = try controller.tick(current: rig.dock.rect, environment: ReservationFixtures.bottom)
        #expect(saved == ReservationFixtures.savedRecord)
        let restored = try controller.tick(current: rig.dock.rect, environment: ReservationFixtures.left)
        #expect(restored == nil)
    }
}
