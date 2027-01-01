import Foundation
import Testing

@testable import TouchbaraCore
@testable import TouchbaraSystem

@Suite("Dock change")
struct DockChangerTests {
    // Input: a Dock that is not set, and a restart that leaves it running with both settings. Expected: one write and
    // one restart at once, no result until the first read-back 0.25 seconds later, and then true. Why: the change
    // reports success only when the Dock reads back as hidden at the bottom.
    @Test("a change the Dock takes reports true at the first read-back that sees it running and set")
    func changeReportsTrueWhenDockRunsSet() {
        let world = ChangeWorld()
        var results: [Bool] = []
        world.changer.change { results.append($0) }
        #expect(world.dock.writeCount == 1)
        #expect(world.dock.restartCount == 1)
        #expect(results.isEmpty)
        world.scheduler.advance(by: 0.25)
        #expect(results == [true])
        #expect(!world.changer.isWorking)
    }

    // Input: a write that throws. Expected: false at once, no restart, and the change is no longer working. Why: the
    // Dock was never restarted, so there is nothing to wait for.
    @Test("a write that throws reports false at once and does not restart the Dock")
    func writeFailureReportsFalseAtOnce() {
        let world = ChangeWorld()
        world.dock.writeError = FakeDockFailure.refused
        var results: [Bool] = []
        world.changer.change { results.append($0) }
        #expect(results == [false])
        #expect(world.dock.restartCount == 0)
        #expect(!world.changer.isWorking)
    }

    // Input: a write that works and a restart that throws. Expected: false at once, after one write and one restart
    // attempt, and the change is no longer working. Why: a Dock that could not be restarted will not show the new
    // settings, so the change must not wait for them.
    @Test("a restart that throws reports false at once, after the write")
    func restartFailureReportsFalseAtOnce() {
        let world = ChangeWorld()
        world.dock.restartError = FakeDockFailure.refused
        var results: [Bool] = []
        world.changer.change { results.append($0) }
        #expect(results == [false])
        #expect(world.dock.writeCount == 1)
        #expect(world.dock.restartCount == 1)
        #expect(!world.changer.isWorking)
    }

    // Input: the write leaves the Dock hidden but on the left edge, and the Dock runs again. Expected: no result for
    // 4.75 seconds, then false at exactly 5 seconds, and the change is no longer working after that. Why: a Dock with
    // one of the two settings wrong is not set, and the change gives up at the five second limit.
    @Test("one setting not applied reports false after 5 seconds, not before")
    func oneSettingNotAppliedReportsFalseAfterFiveSeconds() {
        let world = ChangeWorld()
        world.dock.preferencesAfterWrite = DockPreferences(edge: .left, autohide: true)
        var results: [Bool] = []
        world.changer.change { results.append($0) }
        world.scheduler.advance(by: 4.75)
        #expect(results.isEmpty)
        #expect(world.changer.isWorking)
        world.scheduler.advance(by: 0.25)
        #expect(results == [false])
        #expect(!world.changer.isWorking)
    }

    // Input: both settings are applied, but the restart leaves the Dock not running. Expected: no result for 4.75
    // seconds, then false at exactly 5 seconds. Why: a Dock that never comes back is not a change that took, even
    // when its settings were written.
    @Test("a Dock that does not run again reports false after 5 seconds, not before")
    func dockNotBackReportsFalseAfterFiveSeconds() {
        let world = ChangeWorld()
        world.dock.comesBackOnRestart = false
        var results: [Bool] = []
        world.changer.change { results.append($0) }
        world.scheduler.advance(by: 4.75)
        #expect(results.isEmpty)
        world.scheduler.advance(by: 0.25)
        #expect(results == [false])
        #expect(!world.changer.isWorking)
    }

    // Input: the restart leaves the Dock not running, and it runs again 1 second later with both settings. Expected:
    // no result while the Dock is not running, then true at the next read-back. Why: the change reports on a Dock
    // that is back, not on the settings alone.
    @Test("the change waits while the Dock is not running, then reports true once it runs with both settings")
    func changeWaitsForTheDockToRunAgain() {
        let world = ChangeWorld()
        world.dock.comesBackOnRestart = false
        var results: [Bool] = []
        world.changer.change { results.append($0) }
        world.scheduler.advance(by: 1)
        #expect(results.isEmpty)
        world.dock.running = true
        world.scheduler.advance(by: 0.25)
        #expect(results == [true])
    }

    // Input: a Dock that is hidden at the bottom already. Expected: true at once, with no write and no restart. Why:
    // a Dock that is set must not be touched again.
    @Test("a Dock that is already set reports true at once, with no write and no restart")
    func alreadySetReportsTrueWithoutWriting() {
        let alreadySet = FakeDockSettings(preferences: DockPreferences(edge: .bottom, autohide: true))
        let world = ChangeWorld(dock: alreadySet)
        var results: [Bool] = []
        world.changer.change { results.append($0) }
        #expect(results == [true])
        #expect(world.dock.writeCount == 0)
        #expect(world.dock.restartCount == 0)
        #expect(!world.changer.isWorking)
    }

    // Input: a second change asked while the first is still working. Expected: the second call does nothing, so the
    // Dock is written and restarted once, and only the first call gets a result. Why: one change at a time, so two
    // writes never race each other.
    @Test("a second change while one is working does nothing: one write, one restart, one result")
    func secondChangeWhileWorkingDoesNothing() {
        let world = ChangeWorld()
        var first: [Bool] = []
        var second: [Bool] = []
        world.changer.change { first.append($0) }
        world.changer.change { second.append($0) }
        #expect(world.dock.writeCount == 1)
        #expect(world.dock.restartCount == 1)
        world.scheduler.advance(by: 0.25)
        #expect(first == [true])
        #expect(second.isEmpty)
    }

    // Input: a first change whose write fails, then a second change with the write working. Expected: the first
    // reports false, and the second runs and reports true. Why: a failed change must leave the changer free for the
    // next try.
    @Test("after a failed change, a new change runs and can report true")
    func changeCanBeTriedAgainAfterFailure() {
        let world = ChangeWorld()
        world.dock.writeError = FakeDockFailure.refused
        var results: [Bool] = []
        world.changer.change { results.append($0) }
        #expect(results == [false])
        world.dock.writeError = nil
        world.changer.change { results.append($0) }
        #expect(world.dock.writeCount == 2)
        world.scheduler.advance(by: 0.25)
        #expect(results == [false, true])
    }

    // Input: a Dock on the left edge with autohide off, and a save that fails on the first change and works on the
    // second. Expected: the first change reports false at once; the second writes and restarts the Dock again, and
    // reports true only after the read-back. Why: a failed save must leave the Dock as it was, so the next try starts
    // from the true state instead of reporting a Dock that is not set as already set.
    @Test("after a failed save, the next change writes and restarts the Dock instead of reporting it as set")
    func changeAfterFailedSaveWritesAndRestartsAgain() {
        let store = FakeDockPreferenceStore(values: [
            "orientation": "left" as CFString, "autohide": kCFBooleanFalse
        ])
        store.synchronizeSucceeds = false
        let dock = StoreBackedDock(store: store)
        let clock = DockChangeClock()
        let scheduler = DockChangeScheduler(clock: clock)
        let changer = DockChanger(dock: dock, scheduler: scheduler, clock: clock)
        var results: [Bool] = []
        changer.change { results.append($0) }
        #expect(results == [false])
        store.synchronizeSucceeds = true
        changer.change { results.append($0) }
        #expect(dock.restartCount == 1)
        #expect(results == [false])
        scheduler.advance(by: 0.25)
        #expect(results == [false, true])
    }
}

/// The errors the fake Dock throws when a test asks it to refuse.
enum FakeDockFailure: Error {
    case refused
}

/// A Dock the test controls. A write leaves `preferencesAfterWrite`, a restart leaves the Dock running only when
/// `comesBackOnRestart` is true, and each call is counted.
final class FakeDockSettings: DockSettingsWriting {
    var preferences: DockPreferences
    var running = true
    var preferencesAfterWrite = DockPreferences(edge: .bottom, autohide: true)
    var comesBackOnRestart = true
    var writeError: Error?
    var restartError: Error?
    private(set) var writeCount = 0
    private(set) var restartCount = 0

    init(preferences: DockPreferences = DockPreferences(edge: .left, autohide: false)) {
        self.preferences = preferences
    }

    func write() throws {
        writeCount += 1
        if let writeError {
            throw writeError
        }
        preferences = preferencesAfterWrite
    }

    func restartDock() throws {
        restartCount += 1
        if let restartError {
            throw restartError
        }
        running = comesBackOnRestart
    }

    func read() -> DockPreferences {
        preferences
    }

    func dockRunning() -> Bool {
        running
    }
}

/// The clock a change test moves forward by hand.
final class DockChangeClock: MiniScreenClock {
    private(set) var seconds: TimeInterval = 0

    func now() -> TimeInterval {
        seconds
    }

    func move(to time: TimeInterval) {
        seconds = time
    }
}

/// A scheduler that holds its work until the test advances the clock, so the polling runs without real sleeps.
final class DockChangeScheduler: DelayScheduling {
    private struct Pending {
        let due: TimeInterval
        let work: () -> Void
    }

    private let clock: DockChangeClock
    private var pending: [Pending] = []

    init(clock: DockChangeClock) {
        self.clock = clock
    }

    func runAfter(_ seconds: TimeInterval, _ work: @escaping () -> Void) {
        pending.append(Pending(due: clock.now() + seconds, work: work))
    }

    /// Moves the clock forward by `seconds`. Work that falls due on the way runs in due order, each at its own time.
    func advance(by seconds: TimeInterval) {
        let target = clock.now() + seconds
        while let next = takeNext(dueBy: target) {
            clock.move(to: next.due)
            next.work()
        }
        clock.move(to: target)
    }

    /// Removes and returns the work due earliest, when it is due by `time`. Nil when no work is due by then.
    private func takeNext(dueBy time: TimeInterval) -> Pending? {
        guard let index = pending.indices.min(by: { pending[$0].due < pending[$1].due }),
            pending[index].due <= time
        else { return nil }
        return pending.remove(at: index)
    }
}

/// The parts a change test needs: a fake Dock, a clock and scheduler the test moves by hand, and the changer.
final class ChangeWorld {
    let dock: FakeDockSettings
    let scheduler: DockChangeScheduler
    let changer: DockChanger

    init(dock: FakeDockSettings = FakeDockSettings()) {
        let clock = DockChangeClock()
        let scheduler = DockChangeScheduler(clock: clock)
        self.dock = dock
        self.scheduler = scheduler
        self.changer = DockChanger(dock: dock, scheduler: scheduler, clock: clock)
    }
}

/// Saving the Dock's two settings through its preference store: what a save that fails leaves readable, and what a
/// save that works makes readable.
@Suite("Dock settings save")
struct DockSettingsSaveTests {
    // Input: a Dock on the left edge with autohide off, and a save that fails. Expected: the write throws, and then
    // read() still reports the left edge with autohide off. Why: a failed save leaves this process already reading the
    // new values, so the old ones must be put back, or every reader here would see a Dock that is not set.
    @Test("a save that fails leaves the old Dock settings readable")
    func failedSaveLeavesOldSettingsReadable() {
        let store = FakeDockPreferenceStore(values: [
            "orientation": "left" as CFString, "autohide": kCFBooleanFalse
        ])
        store.synchronizeSucceeds = false
        let settings = SystemDockSettings(store: store)
        #expect(throws: DockChangeError.self) { try settings.write() }
        #expect(settings.read() == DockPreferences(edge: .left, autohide: false))
    }

    // Input: a Dock with no settings saved, and a save that fails. Expected: the write throws, and read() reports the
    // macOS defaults, the bottom edge with autohide off. Why: a key that was unset before the change must be removed
    // again, not left at the new value, or the Dock would read as set.
    @Test("a save that fails with nothing saved before leaves the default settings readable")
    func failedSaveWithNothingSavedLeavesDefaultsReadable() {
        let store = FakeDockPreferenceStore()
        store.synchronizeSucceeds = false
        let settings = SystemDockSettings(store: store)
        #expect(throws: DockChangeError.self) { try settings.write() }
        #expect(settings.read() == DockPreferences(edge: .bottom, autohide: false))
    }

    // Input: a Dock on the left edge with autohide off, and a save that works. Expected: the write does not throw, and
    // read() reports the bottom edge with autohide on. Why: the saved change is what the app needs, and read() must
    // show it.
    @Test("a save that works makes the new Dock settings readable")
    func savedSettingsAreReadable() throws {
        let store = FakeDockPreferenceStore(values: [
            "orientation": "left" as CFString, "autohide": kCFBooleanFalse
        ])
        let settings = SystemDockSettings(store: store)
        try settings.write()
        #expect(settings.read() == DockPreferences(edge: .bottom, autohide: true))
    }
}

/// A preference store the test controls. A set changes what `value(forKey:)` returns at once, as the real preference
/// cache does, whether or not `synchronize` then succeeds. Nothing here reaches the real Dock's preferences.
final class FakeDockPreferenceStore: DockPreferenceStore {
    private var values: [String: CFPropertyList]
    var synchronizeSucceeds = true

    init(values: [String: CFPropertyList] = [:]) {
        self.values = values
    }

    func value(forKey key: String) -> CFPropertyList? {
        values[key]
    }

    func setValue(_ value: CFPropertyList?, forKey key: String) {
        values[key] = value
    }

    func synchronize() -> Bool {
        synchronizeSucceeds
    }
}

/// A Dock whose settings go through the real `SystemDockSettings` over a fake store. Its restart is counted, not run,
/// so no change test runs killall.
final class StoreBackedDock: DockSettingsWriting {
    private let settings: SystemDockSettings
    private(set) var restartCount = 0

    init(store: FakeDockPreferenceStore) {
        settings = SystemDockSettings(store: store)
    }

    func write() throws {
        try settings.write()
    }

    func restartDock() throws {
        restartCount += 1
    }

    func read() -> DockPreferences {
        settings.read()
    }

    func dockRunning() -> Bool {
        true
    }
}
