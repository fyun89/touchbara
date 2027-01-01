import Foundation
import Testing

@testable import TouchbaraCore
@testable import TouchbaraSystem

@Suite("Dock retry: a change again after one that did not take")
struct DockChangerRetryTests {
    // Input: a Dock whose settings already read as hidden at the bottom, and a retry. Expected: one write and one
    // restart at once, no result until the first read-back 0.25 seconds later, and then true. Why: after a restart
    // that failed following the save, the settings read as set while the Dock still runs the old ones, so a retry must
    // write and restart the Dock rather than report success from the read.
    @Test(
        "a retry writes and restarts a Dock whose settings already read as set, and reports true after the read-back"
    )
    func retryWritesAndRestartsEvenWhenAlreadySet() {
        let alreadySet = FakeDockSettings(preferences: DockPreferences(edge: .bottom, autohide: true))
        let world = ChangeWorld(dock: alreadySet)
        var results: [Bool] = []
        world.changer.retry { results.append($0) }
        #expect(world.dock.writeCount == 1)
        #expect(world.dock.restartCount == 1)
        #expect(results.isEmpty)
        world.scheduler.advance(by: 0.25)
        #expect(results == [true])
        #expect(!world.changer.isWorking)
    }

    // Input: a retry on a Dock whose settings already read as set, and a restart that throws. Expected: false at once,
    // after one write and one restart attempt, and the change is no longer working. Why: a retry that fails at the
    // restart reports it as a first change does, and does not wait for settings that the Dock will not show.
    @Test("a retry whose restart throws reports false at once, after the write")
    func retryRestartFailureReportsFalseAtOnce() {
        let alreadySet = FakeDockSettings(preferences: DockPreferences(edge: .bottom, autohide: true))
        let world = ChangeWorld(dock: alreadySet)
        world.dock.restartError = FakeDockFailure.refused
        var results: [Bool] = []
        world.changer.retry { results.append($0) }
        #expect(results == [false])
        #expect(world.dock.writeCount == 1)
        #expect(world.dock.restartCount == 1)
        #expect(!world.changer.isWorking)
    }

    // Input: a retry asked while a change is still working. Expected: the retry does nothing, so the Dock is written
    // and restarted once, and only the change gets a result. Why: one change at a time, so a retry never races it.
    @Test("a retry asked while a change is working does nothing")
    func retryWhileWorkingDoesNothing() {
        let world = ChangeWorld()
        var first: [Bool] = []
        var second: [Bool] = []
        world.changer.change { first.append($0) }
        world.changer.retry { second.append($0) }
        #expect(world.dock.writeCount == 1)
        #expect(world.dock.restartCount == 1)
        world.scheduler.advance(by: 0.25)
        #expect(first == [true])
        #expect(second.isEmpty)
    }
}
