import Testing

@testable import TouchbaraCore

final class FakeTouchBarStatus: TouchBarStatusProviding {
    var status: Int
    private(set) var readCount = 0
    private let log: EventLog

    init(status: Int, log: EventLog) {
        self.status = status
        self.log = log
    }

    func readStatus() -> Int {
        readCount += 1
        return status
    }

    func setStatus(_ value: Int) {
        status = value
        log.record("set:\(value)")
    }
}

final class FakeMirrorStore: MirrorStatusStoring {
    var saved: Int?
    var failSave = false
    private let log: EventLog

    init(saved: Int? = nil, log: EventLog) {
        self.saved = saved
        self.log = log
    }

    func load() throws -> Int? {
        saved
    }

    func save(_ status: Int) throws {
        if failSave { throw FakeError.saveRefused }
        log.record("save:\(status)")
        saved = status
    }

    func clear() throws {
        log.record("clear")
        saved = nil
    }
}

@Suite("Mirror controller")
struct MirrorControllerTests {
    /// A fake status and a fake store wired to one event log.
    struct Rig {
        let log = EventLog()
        let status: FakeTouchBarStatus
        let store: FakeMirrorStore

        init(status: Int, saved: Int? = nil) {
            self.status = FakeTouchBarStatus(status: status, log: log)
            self.store = FakeMirrorStore(saved: saved, log: log)
        }

        func controller() -> MirrorController {
            MirrorController(status: status, store: store)
        }
    }

    @Test("entering App Touch Bar saves the previous status before setting it to 2")
    func enterSavesBeforeSetting() throws {
        let rig = Rig(status: 0)
        try rig.controller().enter()
        #expect(rig.log.events == ["save:0", "set:2"])
        #expect(rig.store.saved == 0)
        #expect(rig.status.status == 2)
    }

    @Test("entering reads the Touch Bar status once, so the saved value and the check see the same read")
    func enterReadsStatusOnce() throws {
        let rig = Rig(status: 0)
        try rig.controller().enter()
        #expect(rig.status.readCount == 1)
    }

    @Test("a second enter never overwrites the saved status")
    func secondEnterKeepsFirstSaved() throws {
        let rig = Rig(status: 0)
        let controller = rig.controller()
        try controller.enter()
        try controller.enter()
        #expect(rig.store.saved == 0)
        #expect(rig.log.events == ["save:0", "set:2"])
    }

    @Test("leaving restores the saved status and clears the store (quit uses the same path)")
    func leaveRestoresAndClears() throws {
        let rig = Rig(status: 0)
        let controller = rig.controller()
        try controller.enter()
        try controller.leave()
        #expect(rig.status.status == 0)
        #expect(rig.store.saved == nil)
        #expect(rig.log.events == ["save:0", "set:2", "set:0", "clear"])
    }

    @Test("leaving without an earlier enter touches nothing")
    func leaveWithoutEnterDoesNothing() throws {
        let rig = Rig(status: 1)
        try rig.controller().leave()
        #expect(rig.status.status == 1)
        #expect(rig.log.events.isEmpty)
    }

    @Test("launch recovery restores a status left behind by a crash and clears the store")
    func recoversLeftoverAtLaunch() throws {
        let rig = Rig(status: 2, saved: 0)
        try rig.controller().recoverLeftover()
        #expect(rig.status.status == 0)
        #expect(rig.store.saved == nil)
        #expect(rig.log.events == ["set:0", "clear"])
    }

    @Test("launch recovery with nothing left over does nothing")
    func recoveryWithNothingLeftOver() throws {
        let rig = Rig(status: 1)
        try rig.controller().recoverLeftover()
        #expect(rig.status.status == 1)
        #expect(rig.log.events.isEmpty)
    }

    @Test("after a crash, entering again never saves 2 as the previous status")
    func leftoverIsNotOverwritten() throws {
        let rig = Rig(status: 2, saved: 0)
        try rig.controller().enter()
        #expect(rig.store.saved == 0)
        #expect(rig.log.events.isEmpty)
    }

    @Test("a failed save throws and the status is not set")
    func failedSaveStopsSwitch() {
        let rig = Rig(status: 0)
        rig.store.failSave = true
        #expect(throws: FakeError.self) {
            try rig.controller().enter()
        }
        #expect(rig.status.status == 0)
        #expect(rig.log.events.isEmpty)
    }
}
