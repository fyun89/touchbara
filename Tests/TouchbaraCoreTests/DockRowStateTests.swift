import Testing

@testable import TouchbaraCore

@Suite("Dock row state: what the Settings Dock row shows")
struct DockRowStateTests {
    // Input: the Dock is not hidden at the bottom, and no change is under way. Expected: notSet, so the row offers
    // Change Dock as an enabled button. Why: a Dock that is not set is the one state where the button makes a change.
    @Test("a Dock that is not set, with no change under way, shows the not set state")
    func notSetWhenIdle() {
        #expect(DockRowState.of(isSet: false, isWorking: false) == .notSet)
    }

    // Input: the Dock is hidden at the bottom, and no change is under way. Expected: done, so the row dims its button
    // and shows the done caption. Why: a Dock that is already set needs no change, and the row says so.
    @Test("a Dock that is set, with no change under way, shows the done state")
    func doneWhenSetAndIdle() {
        #expect(DockRowState.of(isSet: true, isWorking: false) == .done)
    }

    // Input: a change is under way, and the Dock does not read as set yet. Expected: working, so the button is dimmed
    // and the spinner runs. Why: the row shows the change from the click until the read-back ends.
    @Test("a change under way shows the working state while the Dock is not yet set")
    func workingWhileNotYetSet() {
        #expect(DockRowState.of(isSet: false, isWorking: true) == .working)
    }

    // Input: a change is under way, and the Dock already reads as set because the read-back has not ended. Expected:
    // working, not done. Why: the row keeps its working state until the change ends, so it claims no success early.
    @Test("a change under way stays working even when the Dock already reads as set")
    func workingUntilTheChangeEnds() {
        #expect(DockRowState.of(isSet: true, isWorking: true) == .working)
    }

    // Input: the Dock is hidden at the bottom, and the last change ended with the Dock still reading as set. Expected:
    // notSet, so the row offers Change Dock as an enabled button under the not-set caption. Why: a change that did not
    // take is not a success, so the row claims none, and the user can try the change again.
    @Test("a Dock that reads as set after a change that did not take shows the not set state")
    func notSetAfterAFailedChangeWhileSet() {
        #expect(DockRowState.of(isSet: true, isWorking: false, lastChangeFailed: true) == .notSet)
    }

    // Input: the Dock does not read as set, and the last change did not take. Expected: notSet. Why: the failure
    // changes nothing for a Dock that is not set, which the row shows as not set anyway.
    @Test("a Dock that is not set after a change that did not take shows the not set state")
    func notSetAfterAFailedChangeWhileNotSet() {
        #expect(DockRowState.of(isSet: false, isWorking: false, lastChangeFailed: true) == .notSet)
    }

    // Input: a new change is under way after one that did not take, and the Dock reads as set. Expected: working.
    // Why: the row shows a change under way as working until it ends, whatever the change before it did.
    @Test("a change under way after a change that did not take shows the working state")
    func workingAfterAFailedChange() {
        #expect(DockRowState.of(isSet: true, isWorking: true, lastChangeFailed: true) == .working)
    }

    // Input: the Dock is hidden at the bottom, and the last change took. Expected: done. Why: once a change has taken,
    // the row shows the Dock as set, so a retry that succeeds leaves the Failed state behind.
    @Test("a Dock that reads as set after a change that took shows the done state")
    func doneAfterASuccessfulChange() {
        #expect(DockRowState.of(isSet: true, isWorking: false, lastChangeFailed: false) == .done)
    }

    // Input: the row is Failed, and a read finds the Dock not set. Expected: the row is no longer Failed, so the
    // not-set state offers Change Dock as an enabled button. Why: a Dock that is not set is the user's to change
    // again, so an earlier failure does not hold the row back.
    @Test("a read that finds the Dock not set ends the Failed state")
    func notSetReadEndsFailure() {
        #expect(DockRowState.failedAfterRead(true, dockIsSet: false) == false)
    }

    // Input: the row is Failed, and a read finds the Dock set, as after a restart that threw. Expected: the row stays
    // Failed. Why: the settings were written but the change did not take, so the row claims no success until a change
    // takes.
    @Test("a read that finds the Dock set keeps the Failed state until a change takes")
    func setReadKeepsFailure() {
        #expect(DockRowState.failedAfterRead(true, dockIsSet: true) == true)
    }

    // Input: the row is not Failed, and a read finds the Dock set or not set. Expected: the row is not Failed after
    // either read. Why: a read never starts a Failed state; only a change that did not take does.
    @Test("a read never makes a row that is not Failed into a Failed one")
    func readNeverStartsFailure() {
        #expect(DockRowState.failedAfterRead(false, dockIsSet: true) == false)
        #expect(DockRowState.failedAfterRead(false, dockIsSet: false) == false)
    }

    // Input: the row is Failed, a read finds the Dock not set, and a later read finds it set again. Expected: notSet
    // after the first read, and done after the second. Why: the row follows a change made in System Settings, so a
    // Dock set again later shows as done, as it would have had the earlier change never failed.
    @Test("a Dock set again after a read that found it not set shows the done state")
    func setAgainAfterANotSetReadIsDone() {
        var failed = true
        failed = DockRowState.failedAfterRead(failed, dockIsSet: false)
        #expect(DockRowState.of(isSet: false, isWorking: false, lastChangeFailed: failed) == .notSet)
        failed = DockRowState.failedAfterRead(failed, dockIsSet: true)
        #expect(DockRowState.of(isSet: true, isWorking: false, lastChangeFailed: failed) == .done)
    }
}
