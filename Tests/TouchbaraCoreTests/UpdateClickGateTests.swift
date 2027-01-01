import Testing

@testable import TouchbaraCore

/// The click gate of the update banner. A click that comes before the updater can check is kept, and runs once
/// the updater can. A click that can check runs at once and keeps nothing. These tests fix that a click is neither
/// lost nor run twice, so the app's notifier only passes in the updater's state and runs what the gate answers.
@Suite("Update click gate")
struct UpdateClickGateTests {
    /// Input: a click while the updater can check. Expected: true, so the check starts now. Why: a click on the
    /// banner while the updater is ready opens the update window at once.
    @Test("a click while the updater can check starts the check")
    func clickWhileReadyStartsTheCheck() {
        var gate = UpdateClickGate()
        let checksNow = gate.click(canCheck: true)
        #expect(checksNow)
    }

    /// Input: a click while the updater cannot check, then the updater turns able to check. Expected: false for
    /// the click, so no check starts then, and true for the change, so the kept click runs. Why: a click made while
    /// a check is running or before the updater starts must not be lost.
    @Test("a click while the updater cannot check is kept until it can")
    func clickWhileBusyIsKeptUntilReady() {
        var gate = UpdateClickGate()
        let checksNow = gate.click(canCheck: false)
        let keptRuns = gate.canCheckChanged(to: true)
        #expect(!checksNow)
        #expect(keptRuns)
    }

    /// Input: a kept click, then the updater reports that it still cannot check, and then that it can. Expected:
    /// false for the first change, so the click does not run early, and true for the second. Why: a check started
    /// while the updater is busy fails, and the click would be lost with it.
    @Test("a kept click waits while the updater still cannot check")
    func keptClickWaitsWhileStillBusy() {
        var gate = UpdateClickGate()
        _ = gate.click(canCheck: false)
        let runsWhileBusy = gate.canCheckChanged(to: false)
        let runsWhenReady = gate.canCheckChanged(to: true)
        #expect(!runsWhileBusy)
        #expect(runsWhenReady)
    }

    /// Input: a kept click that has run, then the updater goes busy and can check again. Expected: true for the
    /// first run, then false for the busy change and for the second ready change. Why: a click runs once, and
    /// running it again would open a second check.
    @Test("a kept click runs once, not again on a later change")
    func keptClickRunsOnlyOnce() {
        var gate = UpdateClickGate()
        _ = gate.click(canCheck: false)
        let firstRun = gate.canCheckChanged(to: true)
        let busyChange = gate.canCheckChanged(to: false)
        let secondRun = gate.canCheckChanged(to: true)
        #expect(firstRun)
        #expect(!busyChange)
        #expect(!secondRun)
    }

    /// Input: the updater turns able to check, and no click is kept. Expected: false. Why: the updater becoming
    /// ready by itself must never open the update window.
    @Test("a change to able-to-check with no click kept starts nothing")
    func readyWithoutAClickStartsNothing() {
        var gate = UpdateClickGate()
        let runs = gate.canCheckChanged(to: true)
        #expect(!runs)
    }

    /// Input: two clicks while the updater cannot check, then the updater turns able to check twice. Expected: true
    /// for the first change and false for the second. Why: two clicks made before the updater is ready keep one
    /// click, so one check opens and not two.
    @Test("repeated clicks while the updater is busy keep one click")
    func repeatedBusyClicksKeepOneClick() {
        var gate = UpdateClickGate()
        _ = gate.click(canCheck: false)
        _ = gate.click(canCheck: false)
        let firstRun = gate.canCheckChanged(to: true)
        let secondRun = gate.canCheckChanged(to: true)
        #expect(firstRun)
        #expect(!secondRun)
    }

    /// Input: a kept click, then a click while the updater can check, then a change to able-to-check. Expected: the
    /// second click starts the check, and the change starts nothing, since the older kept click is gone. Why: the
    /// check that starts now already answers the earlier click, and running it again would open a second check.
    @Test("a click that checks now drops an older kept click")
    func checkNowDropsTheKeptClick() {
        var gate = UpdateClickGate()
        _ = gate.click(canCheck: false)
        let checksNow = gate.click(canCheck: true)
        let keptRuns = gate.canCheckChanged(to: true)
        #expect(checksNow)
        #expect(!keptRuns)
    }
}
