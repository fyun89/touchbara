import CoreGraphics
import Testing

@testable import TouchbaraCore
@testable import TouchbaraSystem

/// The calls a session pause made on the mini screen, in order: "stop" or "start".
final class SessionPauseLog {
    private(set) var entries: [String] = []

    func stop() {
        entries.append("stop")
    }

    func start() {
        entries.append("start")
    }
}

@Suite("Mini screen session pause")
struct MiniScreenSessionPauseTests {
    /// A pause whose stop and start calls are recorded in a fresh log.
    private func makePause() -> (pause: MiniScreenSessionPause, log: SessionPauseLog) {
        let log = SessionPauseLog()
        let pause = MiniScreenSessionPause(stopMiniScreen: { log.stop() }, startMiniScreen: { log.start() })
        return (pause, log)
    }

    @Test("a suspend stops the mini screen once and starts nothing")
    func suspendStopsTheMiniScreenOnce() {
        // Input: one suspend, as the Mac sleeps or the screen locks. Expected: the mini screen is stopped once and
        // is not started.
        let (pause, log) = makePause()
        pause.suspend()
        #expect(log.entries == ["stop"])
    }

    @Test("a resume after a suspend starts the mini screen again, after the stop")
    func resumeAfterSuspendStartsTheMiniScreen() {
        // Input: a suspend, then a resume on wake or unlock. Expected: the mini screen is stopped, then started.
        let (pause, log) = makePause()
        pause.suspend()
        pause.resume()
        #expect(log.entries == ["stop", "start"])
    }

    @Test(
        "a second suspend, as a lock follows a sleep, keeps the record so one resume starts the mini screen")
    func secondSuspendKeepsTheRecord() {
        // Input: a suspend on sleep, a second suspend on the lock that follows, then a resume. Expected: one stop,
        // then one start. A second stop must not clear the record, or the mini screen would stay off after unlock.
        let (pause, log) = makePause()
        pause.suspend()
        pause.suspend()
        pause.resume()
        #expect(log.entries == ["stop", "start"])
    }

    @Test("a resume with no earlier suspend starts nothing")
    func resumeWithoutSuspendStartsNothing() {
        // Input: a resume alone, as a wake comes when no stop was made. Expected: no call is made, so a mini screen
        // the session did not stop is not started.
        let (pause, log) = makePause()
        pause.resume()
        #expect(log.entries.isEmpty)
    }

    @Test("a second resume after one resume starts nothing more")
    func secondResumeStartsNothingMore() {
        // Input: a suspend, then two resumes (the wake, then the unlock). Expected: one stop and one start.
        let (pause, log) = makePause()
        pause.suspend()
        pause.resume()
        pause.resume()
        #expect(log.entries == ["stop", "start"])
    }

    @Test("a suspend after a resume stops the mini screen again, and the next resume starts it")
    func suspendAgainAfterResume() {
        // Input: suspend, resume, suspend, resume. Expected: stop, start, stop, start.
        let (pause, log) = makePause()
        pause.suspend()
        pause.resume()
        pause.suspend()
        pause.resume()
        #expect(log.entries == ["stop", "start", "stop", "start"])
    }

    @Test("stop cancels a swipe that is still open, so the session is told the swipe was cut short")
    func stopEndsAnOpenSwipe() {
        // Input: the panel shown on a bar, a swipe begun on a listed window, then stop. Expected: the session's last
        // call is the cancel of the swipe, so it is cut short with no coast. The coordinator's stop already does this,
        // so this test pins it.
        let rig = CoordinatorRig()
        let swipeTarget = MiniScreenTarget(windowNumber: 42, ownerPID: 99)
        rig.coordinator.setBar(MiniScreenFixtures.bar)
        rig.coordinator.start()
        rig.coordinator.handle(.beginSwipe(target: swipeTarget, spot: CGPoint(x: 500, y: 500)))
        rig.coordinator.stop()
        #expect(rig.session.log.last == "cancel")
    }

    @Test("a wake under a lock starts nothing, so the mini screen is not shown under the lock screen")
    func wakeUnderLockStartsNothing() {
        // Input: the screen locks (lock), then the display wakes to the lock screen (resume). Expected: the mini screen
        // stays stopped after the wake. Why: a wake restarts the mini screen only when the session is not locked.
        let (pause, log) = makePause()
        pause.lock()
        pause.resume()
        #expect(log.entries == ["stop"])
    }

    @Test("a lock, a display sleep and a wake start nothing, and the unlock starts the mini screen once")
    func unlockStartsTheMiniScreenOnceAfterWakeUnderLock() {
        // Input: the screen locks, the display sleeps (suspend), the display wakes (resume), the screen unlocks
        // (unlock), then a further wake comes. Expected: after the wake the log is ["stop"]; after the unlock it is
        // ["stop", "start"]; the further wake starts nothing more. Why: only the unlock clears the lock record and
        // starts the mini screen.
        let (pause, log) = makePause()
        pause.lock()
        pause.suspend()
        pause.resume()
        #expect(log.entries == ["stop"])
        pause.unlock()
        #expect(log.entries == ["stop", "start"])
        pause.resume()
        #expect(log.entries == ["stop", "start"])
    }

    @Test("a lock during a sleep holds through the wake, and the unlock starts the mini screen once")
    func lockDuringSleepHoldsThroughWake() {
        // Input: the Mac sleeps (suspend), the screen locks during the sleep (lock), the wake comes (resume), then the
        // screen unlocks (unlock). Expected: after the wake the log is ["stop"]; after the unlock it is
        // ["stop", "start"]. Why: the lock record set during the sleep still holds at the wake.
        let (pause, log) = makePause()
        pause.suspend()
        pause.lock()
        pause.resume()
        #expect(log.entries == ["stop"])
        pause.unlock()
        #expect(log.entries == ["stop", "start"])
    }

    @Test(
        "an unlock with no earlier stop starts nothing, so a mini screen the session did not stop is not started"
    )
    func unlockWithoutStopStartsNothing() {
        // Input: an unlock alone, as the session becomes active with no lock before it. Expected: no call is made.
        // Why: the session-active event also arrives when nothing was stopped, and a mini screen the user turned off must
        // not start.
        let (pause, log) = makePause()
        pause.unlock()
        #expect(log.entries.isEmpty)
    }

    @Test("after an unlock, a sleep with no lock again restarts the mini screen on wake")
    func sleepAfterUnlockResumesOnWake() {
        // Input: a lock and its unlock, then a sleep (suspend) and a wake (resume) with no lock. Expected: stop and
        // start on the unlock, then stop and start again on the sleep and the wake. Why: the unlock must clear the lock
        // record, or no later wake would start the mini screen.
        let (pause, log) = makePause()
        pause.lock()
        pause.unlock()
        pause.suspend()
        pause.resume()
        #expect(log.entries == ["stop", "start", "stop", "start"])
    }
}
