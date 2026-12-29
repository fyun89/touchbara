import CoreGraphics
import Foundation
import Testing

@testable import TouchbaraCore
@testable import TouchbaraSystem

/// One call a raiser makes on its windowing implementation, in the order it makes them. A test reads the
/// recorded list back and compares it with the calls one raise must make, so a raise that reaches a window
/// too early, reaches it twice, or runs a later step after a failed one is caught.
enum RecordedCall: Equatable, Sendable {
    /// The raiser listed the windows of the app `processID`.
    case windows(pid_t)
    /// The raiser raised the window at index `index` of the fake's list.
    case raise(Int)
    /// The raiser set the window at index `index` as its app's main window.
    case makeMain(Int)
    /// The raiser made the app `processID` frontmost.
    case makeFrontmost(pid_t)
}

/// One window of the fake app: the number the private lookup found for it, or nil when it found none, and
/// its frame, or nil when the frame could not be read. A window with both nil says nothing the choice can
/// use, and a window whose number is not the target's never matches by frame.
struct FakeWindow {
    /// The window server's number, or nil when the private lookup is missing or failed for this window.
    var number: CGWindowID?
    /// The window's frame in top-left-origin global points, or nil when it could not be read.
    var frame: CGRect?
    /// The error the frame read throws, or nil when it does not throw. A read told to throw gives no frame.
    var frameError: AccessibilityWindowingError?
}

/// Stands in for the Accessibility calls of the app a tap names. Its windows are the indices of `listed`,
/// front to back as Accessibility lists them, and every call the raiser makes is recorded in order. A step
/// or a window's frame read can be told to throw one of the two errors, so every failure of a raise can be
/// driven. It conforms to the real `AccessibilityWindowing`, so the compiler checks the fake against the
/// calls the raiser needs, and no test ever raises a real window through it.
final class FakeWindowing: AccessibilityWindowing {
    /// The window the fake holds: its index in `listed`, the order Accessibility lists the windows in.
    typealias Window = Int

    /// The windows the fake lists, front to back. A window is its index in this list.
    private(set) var listed: [FakeWindow] = []
    /// Every call the raiser made, in the order it made them.
    private(set) var calls: [RecordedCall] = []
    /// The errors the steps throw, one entry per step that was told to throw. A step with no entry succeeds.
    private var thrown: [(step: MiniScreenRaiseStep, error: AccessibilityWindowingError)] = []

    /// Lists these windows, front to back, as the fake app's windows.
    func list(_ windows: [FakeWindow]) {
        listed = windows
    }

    /// Makes `step` throw `error` from now on, in place of any error it was told to throw before.
    func fail(_ step: MiniScreenRaiseStep, with error: AccessibilityWindowingError) {
        stopFailing(step)
        thrown.append((step: step, error: error))
    }

    /// Lets `step` succeed again after it was told to throw, which a raise that failed and then has to be
    /// raised again needs.
    func stopFailing(_ step: MiniScreenRaiseStep) {
        thrown.removeAll { $0.step == step }
    }

    /// The app's windows in the order the fake lists them, or the error the step was told to throw.
    func windows(ofApp processID: pid_t) throws -> [Int] {
        try record(.windows(processID), step: .listWindows)
        return Array(listed.indices)
    }

    /// The number of the window at `index`, or nil when the fake holds no number for that window.
    func windowNumber(of window: Int) -> CGWindowID? {
        at(window)?.number
    }

    /// The frame of the window at `index`, or nil when the fake holds no frame for that window. A window
    /// whose frame read is told to throw gives the error it holds instead.
    func frame(of window: Int) throws -> CGRect? {
        if let error = at(window)?.frameError {
            throw error
        }
        return at(window)?.frame
    }

    /// Raises the window at `index`, or throws the error the step was told to throw.
    func raise(_ window: Int) throws {
        try record(.raise(window), step: .raise)
    }

    /// Sets the window at `index` as its app's main window, or throws the error the step was told to throw.
    func makeMain(_ window: Int) throws {
        try record(.makeMain(window), step: .makeMain)
    }

    /// Makes the app `processID` frontmost, or throws the error the step was told to throw.
    func makeFrontmost(app processID: pid_t) throws {
        try record(.makeFrontmost(processID), step: .makeFrontmost)
    }

    /// The window at `index`, or nil when the index is not in the list.
    private func at(_ index: Int) -> FakeWindow? {
        guard listed.indices.contains(index) else { return nil }
        return listed[index]
    }

    /// The error `step` was told to throw, or nil when it succeeds.
    private func error(for step: MiniScreenRaiseStep) -> AccessibilityWindowingError? {
        thrown.first { $0.step == step }?.error
    }

    /// Records `call`, then throws the error `step` was told to throw. The call is recorded before the throw,
    /// because the call list has to show the step that failed.
    private func record(_ call: RecordedCall, step: MiniScreenRaiseStep) throws {
        calls.append(call)
        if let error = error(for: step) {
            throw error
        }
    }
}

/// A clock the tests move by hand, in seconds, from an arbitrary start. Time moves only where a test sets
/// `now`, so no test sleeps to wait for a pause to end and no fixed calendar date is involved.
final class TestClock {
    /// The time the gate reads, in seconds.
    var now: TimeInterval = 0
}

/// The Accessibility permission a raiser asks for, and how often it asked. A test sets `trusted` between two
/// raises and reads `questions` to see that the raiser asks on every raise instead of remembering an answer.
final class TrustProbe {
    /// What the probe answers now.
    var trusted = true
    /// How many times the raiser asked for the permission.
    private(set) var questions = 0

    /// Counts one question and answers `trusted`.
    func isTrusted() -> Bool {
        questions += 1
        return trusted
    }
}

/// Raising the window a tap on the mini screen names, through Accessibility behind a protocol. Every test passes
/// `FakeWindowing`, so no test raises a real window, posts an event, or reads a window title, and the gate's
/// clock is a `TestClock` a test moves by hand. A raise asks for the trust, asks the gate, lists the
/// windows, lets the pure choice pick one, and then raises it, makes it main and makes the app frontmost,
/// in that order, stopping at the first step that fails.
@Suite("Mini screen window raiser")
struct MiniScreenWindowRaiserTests {
    /// The window a tap on the map aims at: window number 22 of the app of `ownerPID`.
    static let targetNumber: CGWindowID = 22
    /// Its bounds, in top-left-origin global points, the space Accessibility reports positions and sizes in.
    static let targetBounds = CGRect(x: 100, y: 200, width: 600, height: 400)
    /// The process that owns the target window.
    static let ownerPID: pid_t = 4242
    /// Another app, for the tests where one app's pause has to leave a second app alone.
    static let otherPID: pid_t = 7777

    /// The calls one complete raise of the window at `index` makes, for the app `pid`: list, raise,
    /// make main, make frontmost.
    static func completeRaise(of pid: pid_t, raising index: Int) -> [RecordedCall] {
        [.windows(pid), .raise(index), .makeMain(index), .makeFrontmost(pid)]
    }

    /// Raises the target window of `ownerPID` on `raiser`, and hands back the outcome.
    static func raiseTarget(on raiser: MiniScreenWindowRaiser<FakeWindowing>) -> MiniScreenRaiseOutcome {
        raiser.raise(windowNumber: targetNumber, bounds: targetBounds, ownerPID: ownerPID)
    }

    /// A gate on a clock that stays at 0, for the tests that record no timeout: with no pause on record the
    /// gate always allows a read, so no time has to move.
    static func stillGate() -> AccessibilityReadGate {
        let clock = TestClock()
        return AccessibilityReadGate(now: { clock.now })
    }

    /// A raiser on the fake `windowing`, the read gate `gate`, and the trust closure `isTrusted`, which most
    /// tests leave at its default of "trusted".
    static func raiser(
        _ windowing: FakeWindowing,
        gate: AccessibilityReadGate,
        isTrusted: @escaping () -> Bool = { true }
    ) -> MiniScreenWindowRaiser<FakeWindowing> {
        MiniScreenWindowRaiser(windowing: windowing, gate: gate, isTrusted: isTrusted)
    }

    /// A raiser on an app with one window of the target number and no frame, where `step` throws
    /// `error`. Both the raiser and the fake come back: a test asserts the outcome, then reads the
    /// calls the fake recorded.
    static func raiserWith(
        _ step: MiniScreenRaiseStep, throwing error: AccessibilityWindowingError
    ) -> (raiser: MiniScreenWindowRaiser<FakeWindowing>, windowing: FakeWindowing) {
        let windowing = FakeWindowing()
        windowing.list([FakeWindow(number: Self.targetNumber, frame: nil)])
        windowing.fail(step, with: error)
        return (Self.raiser(windowing, gate: Self.stillGate()), windowing)
    }

    /// Input: an app whose windows are number 11 with a frame of its own in front, and number 22 with
    /// another frame behind, and a raise of window number 22 of process 4242. Expected: `.raised`, and
    /// exactly the four calls of one complete raise, on the window at index 1. Why: the window number
    /// names the window, so the frame is not needed and no other window is touched.
    @Test("the window the number names is raised, and no other window is touched")
    func theNumberNamesTheWindow() {
        let windowing = FakeWindowing()
        windowing.list([
            FakeWindow(number: 11, frame: CGRect(x: 0, y: 0, width: 300, height: 200)),
            FakeWindow(number: 22, frame: CGRect(x: 900, y: 700, width: 100, height: 80))
        ])
        let raiser = Self.raiser(windowing, gate: Self.stillGate())
        #expect(Self.raiseTarget(on: raiser) == .raised)
        #expect(windowing.calls == Self.completeRaise(of: Self.ownerPID, raising: 1))
    }

    /// Input: two windows of one app with the very same frame and the numbers 11 and 22, raised once for the
    /// number 22 and once for the number 11. Expected: the raise of 22 takes the window at index 1 and the
    /// raise of 11 takes the window at index 0, both `.raised`. Why: two windows of the same size cannot be
    /// told apart by their frame, so the number decides which one is raised.
    @Test("two windows of the same size are told apart by their numbers, front and back")
    func sameSizedWindowsAreToldApartByNumber() {
        let front = FakeWindow(number: 11, frame: Self.targetBounds)
        let back = FakeWindow(number: Self.targetNumber, frame: Self.targetBounds)

        let toTheBack = FakeWindowing()
        toTheBack.list([front, back])
        let backOutcome = Self.raiser(toTheBack, gate: Self.stillGate()).raise(
            windowNumber: Self.targetNumber, bounds: Self.targetBounds, ownerPID: Self.ownerPID)
        #expect(backOutcome == .raised)
        #expect(toTheBack.calls == Self.completeRaise(of: Self.ownerPID, raising: 1))

        let toTheFront = FakeWindowing()
        toTheFront.list([front, back])
        let frontOutcome = Self.raiser(toTheFront, gate: Self.stillGate()).raise(
            windowNumber: 11, bounds: Self.targetBounds, ownerPID: Self.ownerPID)
        #expect(frontOutcome == .raised)
        #expect(toTheFront.calls == Self.completeRaise(of: Self.ownerPID, raising: 0))
    }

    /// Input: an app whose windows have no number at all, the private lookup missing, and one frame
    /// either exactly one point off the bounds or one and a half points off. Expected: the first is
    /// raised by its frame and the second gives `.noMatchingWindow` with only the list call. Why:
    /// with no number to go by the frame is the only thing to match on, and a frame a point off is the
    /// target while one further off is another window.
    @Test("with no window numbers a frame within one point of the bounds is raised")
    func withoutNumbersTheFrameDecides() {
        let close = FakeWindowing()
        close.list([FakeWindow(number: nil, frame: CGRect(x: 101, y: 200, width: 600, height: 400))])
        let closeOutcome = Self.raiser(close, gate: Self.stillGate()).raise(
            windowNumber: Self.targetNumber, bounds: Self.targetBounds, ownerPID: Self.ownerPID)
        #expect(closeOutcome == .raised)
        #expect(close.calls == Self.completeRaise(of: Self.ownerPID, raising: 0))

        let off = FakeWindowing()
        off.list([FakeWindow(number: nil, frame: CGRect(x: 101.5, y: 200, width: 600, height: 400))])
        let offOutcome = Self.raiser(off, gate: Self.stillGate()).raise(
            windowNumber: Self.targetNumber, bounds: Self.targetBounds, ownerPID: Self.ownerPID)
        #expect(offOutcome == .noMatchingWindow)
        #expect(off.calls == [.windows(Self.ownerPID)])
    }

    /// Input: two windows with no number, one with a frame exactly on the bounds and one with a frame half a
    /// point off, listed in one order and then in the other. Expected: the window listed first is raised,
    /// index 0 both times. Why: a tie goes to the window nearer the front, and the order Accessibility gives
    /// the windows is the only thing that says which of two is in front.
    @Test("two windows of unknown number with a matching frame give the one listed first")
    func aFrameTieGivesTheWindowListedFirst() {
        let exact = FakeWindow(number: nil, frame: Self.targetBounds)
        let near = FakeWindow(number: nil, frame: CGRect(x: 100.5, y: 200, width: 600, height: 400))

        let firstListed = FakeWindowing()
        firstListed.list([exact, near])
        let firstOutcome = Self.raiser(firstListed, gate: Self.stillGate()).raise(
            windowNumber: Self.targetNumber, bounds: Self.targetBounds, ownerPID: Self.ownerPID)
        #expect(firstOutcome == .raised)
        #expect(firstListed.calls == Self.completeRaise(of: Self.ownerPID, raising: 0))

        let secondListed = FakeWindowing()
        secondListed.list([near, exact])
        let secondOutcome = Self.raiser(secondListed, gate: Self.stillGate()).raise(
            windowNumber: Self.targetNumber, bounds: Self.targetBounds, ownerPID: Self.ownerPID)
        #expect(secondOutcome == .raised)
        #expect(secondListed.calls == Self.completeRaise(of: Self.ownerPID, raising: 0))
    }

    /// Input: an app with two windows, number 11 far from the target and number 33 sitting exactly on
    /// the target's bounds. Expected: `.noMatchingWindow`, and the list call alone. Why: the system says
    /// number 33 is another window, so its frame is no evidence, and raising a window because it happens
    /// to sit where the target is would raise the wrong window.
    @Test("no window matching gives no raise and only the list call")
    func noMatchingWindowRaisesNothing() {
        let windowing = FakeWindowing()
        windowing.list([
            FakeWindow(number: 11, frame: CGRect(x: 0, y: 0, width: 300, height: 200)),
            FakeWindow(number: 33, frame: Self.targetBounds)
        ])
        let raiser = Self.raiser(windowing, gate: Self.stillGate())
        #expect(Self.raiseTarget(on: raiser) == .noMatchingWindow)
        #expect(windowing.calls == [.windows(Self.ownerPID)])
    }

    /// Input: a raiser whose trust closure answers false and then true, with an app that holds the
    /// target window. Expected: the first raise is `.notTrusted` and the fake saw no call at all, the
    /// second is `.raised` with the four calls, and the closure was asked twice. Why: without the
    /// permission no Accessibility call may be made, and trust can change between two raises, so it is
    /// asked on every raise. The second raise going through also shows the first left the gate alone.
    @Test("without Accessibility permission nothing is called, and trust is asked on every raise")
    func trustIsAskedOnEveryRaise() {
        let probe = TrustProbe()
        probe.trusted = false
        let windowing = FakeWindowing()
        windowing.list([FakeWindow(number: Self.targetNumber, frame: nil)])
        let raiser = Self.raiser(windowing, gate: Self.stillGate(), isTrusted: probe.isTrusted)

        #expect(Self.raiseTarget(on: raiser) == .notTrusted)
        #expect(windowing.calls.isEmpty)
        #expect(probe.questions == 1)

        probe.trusted = true
        #expect(Self.raiseTarget(on: raiser) == .raised)
        #expect(probe.questions == 2)
        #expect(windowing.calls == Self.completeRaise(of: Self.ownerPID, raising: 0))
    }

    /// Input: a gate with a timeout of process 4242 recorded at time 0, an app holding the target
    /// window, a second app on the same gate, and then a clock moved to the pause length. Expected:
    /// the raise of 4242 is `.appPaused` with no call at all, the raise of 7777 is `.raised` on the
    /// same gate, and once the clock reaches the pause length the raise of 4242 goes through. Why:
    /// one timeout must not be paid again on every tap, the pause belongs to the app that timed out,
    /// and it ends after five seconds.
    @Test("an app that timed out is paused, another app is not, and the pause ends")
    func aPausedAppIsRaisedAgainWhenThePauseEnds() {
        let clock = TestClock()
        let gate = AccessibilityReadGate(now: { clock.now })
        gate.recordTimeout(of: Self.ownerPID)

        let windowing = FakeWindowing()
        windowing.list([FakeWindow(number: Self.targetNumber, frame: nil)])
        let raiser = Self.raiser(windowing, gate: gate)
        #expect(Self.raiseTarget(on: raiser) == .appPaused)
        #expect(windowing.calls.isEmpty)

        let other = FakeWindowing()
        other.list([FakeWindow(number: Self.targetNumber, frame: nil)])
        let otherOutcome = Self.raiser(other, gate: gate).raise(
            windowNumber: Self.targetNumber, bounds: Self.targetBounds, ownerPID: Self.otherPID)
        #expect(otherOutcome == .raised)
        #expect(other.calls == Self.completeRaise(of: Self.otherPID, raising: 0))

        clock.now = AccessibilityReadGate.pauseDuration
        #expect(Self.raiseTarget(on: raiser) == .raised)
        #expect(windowing.calls == Self.completeRaise(of: Self.ownerPID, raising: 0))
    }

    /// Input: an app holding the target window where the raise step, the make main step or the make
    /// frontmost step throws `AccessibilityWindowingError.failed`. Expected: `.failed(.raise)`,
    /// `.failed(.makeMain)` and `.failed(.makeFrontmost)`, with the calls stopping after the step
    /// that threw. Why: a step that failed leaves the window in a state the next step cannot fix, so
    /// the later steps are not tried.
    @Test("a step that fails stops the steps after it")
    func aFailedStepStopsTheLaterSteps() {
        let atRaise = Self.raiserWith(.raise, throwing: .failed)
        #expect(Self.raiseTarget(on: atRaise.raiser) == .failed(.raise))
        #expect(atRaise.windowing.calls == [.windows(Self.ownerPID), .raise(0)])

        let atMain = Self.raiserWith(.makeMain, throwing: .failed)
        #expect(Self.raiseTarget(on: atMain.raiser) == .failed(.makeMain))
        #expect(atMain.windowing.calls == [.windows(Self.ownerPID), .raise(0), .makeMain(0)])

        let atFrontmost = Self.raiserWith(.makeFrontmost, throwing: .failed)
        #expect(Self.raiseTarget(on: atFrontmost.raiser) == .failed(.makeFrontmost))
        #expect(atFrontmost.windowing.calls == Self.completeRaise(of: Self.ownerPID, raising: 0))
    }

    /// Input: an app whose window list throws `AccessibilityWindowingError.failed`. Expected:
    /// `.failed(.listWindows)` and the list call alone, no raise of any window. Why: without the
    /// windows there is no window to choose, so nothing may be raised.
    @Test("a window list that fails leaves only the list call")
    func aFailedWindowListStopsTheRaise() {
        let failing = Self.raiserWith(.listWindows, throwing: .failed)
        #expect(Self.raiseTarget(on: failing.raiser) == .failed(.listWindows))
        #expect(failing.windowing.calls == [.windows(Self.ownerPID)])
    }

    /// Input: one raise where the window list, the raise step or the make frontmost step throws
    /// `AccessibilityWindowingError.timedOut`, each followed by a second raise of the same app, and one raise
    /// that throws a plain `.failed` followed by a second raise that can then succeed. Expected: each timeout
    /// gives `.failed` of its step and the next raise of that app is `.appPaused` with no further call, while
    /// the plain failure leaves the app unpaused and the next raise completes. Why: a hung app costs one
    /// timeout and then a pause, and an ordinary failure says nothing about the app's speed.
    @Test("a timed out step pauses the app for the next raise, a plain failure does not")
    func aTimeoutPausesTheAppAndAPlainFailureDoesNot() {
        let atList = Self.raiserWith(.listWindows, throwing: .timedOut)
        #expect(Self.raiseTarget(on: atList.raiser) == .failed(.listWindows))
        #expect(Self.raiseTarget(on: atList.raiser) == .appPaused)
        #expect(atList.windowing.calls == [.windows(Self.ownerPID)])

        let atRaise = Self.raiserWith(.raise, throwing: .timedOut)
        #expect(Self.raiseTarget(on: atRaise.raiser) == .failed(.raise))
        #expect(Self.raiseTarget(on: atRaise.raiser) == .appPaused)
        #expect(atRaise.windowing.calls == [.windows(Self.ownerPID), .raise(0)])

        let atFrontmost = Self.raiserWith(.makeFrontmost, throwing: .timedOut)
        #expect(Self.raiseTarget(on: atFrontmost.raiser) == .failed(.makeFrontmost))
        #expect(Self.raiseTarget(on: atFrontmost.raiser) == .appPaused)
        #expect(atFrontmost.windowing.calls == Self.completeRaise(of: Self.ownerPID, raising: 0))

        let plain = Self.raiserWith(.raise, throwing: .failed)
        #expect(Self.raiseTarget(on: plain.raiser) == .failed(.raise))
        plain.windowing.stopFailing(.raise)
        #expect(Self.raiseTarget(on: plain.raiser) == .raised)
        // The failed first raise stops after the raise step, so the two raises are not two complete ones.
        let stoppedAfterRaise: [RecordedCall] = [.windows(Self.ownerPID), .raise(0)]
        let fullRaise = Self.completeRaise(of: Self.ownerPID, raising: 0)
        #expect(plain.windowing.calls == stoppedAfterRaise + fullRaise)
    }

    /// Input: an app with one window that holds the target number and whose frame read throws
    /// `AccessibilityWindowingError.timedOut`, then a second raise of the same app. Expected: the first raise
    /// is `.failed(.listWindows)` with the list call alone, and the second is `.appPaused` with no call after
    /// it. Why: a frame read is an Accessibility call like the window list, so an app that does not answer it
    /// in time pauses just as one whose list timed out. The number names the window here, so without the
    /// throw reaching the gate, the first raise would raise the window and no pause would be recorded.
    @Test("a frame read that times out pauses the app, like a window list that times out")
    func aFrameReadThatTimesOutPausesTheApp() {
        let windowing = FakeWindowing()
        windowing.list([FakeWindow(number: Self.targetNumber, frame: nil, frameError: .timedOut)])
        let raiser = Self.raiser(windowing, gate: Self.stillGate())
        #expect(Self.raiseTarget(on: raiser) == .failed(.listWindows))
        #expect(Self.raiseTarget(on: raiser) == .appPaused)
        #expect(windowing.calls == [.windows(Self.ownerPID)])
    }

    /// Input: an app whose first window has no number and no frame, whose second window has another
    /// number, and whose third window has the target number and a frame of its own. Expected: `.raised`
    /// on the window at index 2, counted in the list as it was listed. Why: a window the system says
    /// nothing about is skipped without shifting the others, and the index a raise names is an index in
    /// the list the app gave.
    @Test("a window the system says nothing about is skipped, and the index counts in the whole list")
    func anUnknownWindowIsSkippedWithoutShiftingTheList() {
        let windowing = FakeWindowing()
        windowing.list([
            FakeWindow(number: nil, frame: nil),
            FakeWindow(number: 11, frame: CGRect(x: 0, y: 0, width: 100, height: 100)),
            FakeWindow(number: Self.targetNumber, frame: CGRect(x: 500, y: 500, width: 200, height: 150))
        ])
        let raiser = Self.raiser(windowing, gate: Self.stillGate())
        #expect(Self.raiseTarget(on: raiser) == .raised)
        #expect(windowing.calls == Self.completeRaise(of: Self.ownerPID, raising: 2))
    }

    /// Input: an app with no windows at all. Expected: `.noMatchingWindow` and the list call alone.
    /// Why: an app with no windows has no window to raise, and the choice sees the windows in the order
    /// the fake lists them, which the tie test above shows.
    @Test("an app with no windows raises nothing")
    func anAppWithNoWindowsRaisesNothing() {
        let windowing = FakeWindowing()
        windowing.list([])
        let raiser = Self.raiser(windowing, gate: Self.stillGate())
        #expect(Self.raiseTarget(on: raiser) == .noMatchingWindow)
        #expect(windowing.calls == [.windows(Self.ownerPID)])
    }
}
