import Foundation
import Testing

@testable import TouchbaraCore

/// What a macro button draws and allows on the bar: whether a press may run, why it is dimmed, its tooltip and its
/// running line. The look reads the same approval and app rules a press reads, so the bar and the press agree.
@Suite("The look of a macro button on the bar")
struct MacroLookTests {
    private static let terminal = "com.apple.Terminal"
    private static let vscode = "com.microsoft.VSCode"
    private static let finder = "com.apple.finder"
    private static let names = [vscode: "Visual Studio Code", terminal: "Terminal"]
    private static let typed = BarAction.typeText("Approve", pressReturn: false)
    private static let typedReturn = BarAction.typeText("Approve", pressReturn: true)
    private static let steps = BarAction.steps([.wait(milliseconds: 300)])

    /// The look of `action` with its approval given or missing, `worksIn` apps, `front` in front, and no run. The
    /// digests are equal when approved, so the approval covers the action as it is.
    private static func look(
        _ action: BarAction, approved: Bool = true, worksIn: [String] = [], front: String? = finder
    ) -> MacroLook {
        MacroLook.make(action, approval: approval(approved), apps: apps(worksIn, front), run: nil, now: 0)
    }

    /// The look of `action` while a run that started at `startedAt` has got `fraction` of the way, read at `now`.
    private static func running(
        _ action: BarAction, startedAt: TimeInterval, fraction: Double, now: TimeInterval
    ) -> MacroLook {
        let progress = MacroRunProgress(startedAt: startedAt, fraction: fraction)
        return MacroLook.make(
            action, approval: approval(true), apps: apps([], finder), run: progress, now: now)
    }

    /// The approval of a macro: matching digests when `approved` is true, and no stored digest when it is not.
    private static func approval(_ approved: Bool) -> MacroApproval {
        MacroApproval(storedDigest: approved ? "digest" : nil, currentDigest: "digest")
    }

    /// The apps a button works in, with their names, and the app in front.
    private static func apps(_ worksIn: [String], _ front: String?) -> MacroApps {
        MacroApps(worksIn: worksIn, names: names, frontBundleID: front)
    }

    /// Input: a Type Text button with no Return, which needs no approval, with Finder in front and no list. Expected:
    /// it is enabled, its tooltip is the typed tooltip and no running line shows. Why: plain typing runs without an
    /// approval, so the button draws as ready and says what it types.
    @Test("a plain Type Text button needs no approval, so it is enabled with its tooltip")
    func plainTypedTextIsReady() {
        let look = Self.look(Self.typed, approved: false)
        #expect(look.isEnabled)
        #expect(look.tooltip == "Types “Approve”")
        #expect(!look.showsRunningLine)
    }

    /// Input: a Type Text button that presses Return, with no approval recorded. Expected: it is dimmed, and its
    /// tooltip is the approval sentence. Why: a Return press runs only after the user's OK, so the button shows why it
    /// does nothing.
    @Test("a Return press with no approval is dimmed, and its tooltip says to press OK")
    func unapprovedReturnIsDimmed() {
        let look = Self.look(Self.typedReturn, approved: false)
        #expect(!look.isEnabled)
        #expect(look.tooltip == MacroWords.notApproved)
    }

    /// Input: a Type Text button that presses Return, approved under the digest "older", while the button now has the
    /// digest "digest". Expected: it is dimmed, and its tooltip is the approval sentence. Why: a change to the action
    /// after the user's OK makes the stored approval stop matching, so an edited Return button never runs on that OK.
    @Test("a Return button approved under an older digest is dimmed")
    func staleApprovalIsDimmed() {
        let approval = MacroApproval(storedDigest: "older", currentDigest: "digest")
        let apps = MacroApps(worksIn: [], names: [:], frontBundleID: Self.finder)
        let look = MacroLook.make(Self.typedReturn, approval: approval, apps: apps, run: nil, now: 0)
        #expect(!look.isEnabled)
        #expect(look.tooltip == MacroWords.notApproved)
    }

    /// Input: a Type Text button that presses Return, with an approval that matches the action. Expected: it is
    /// enabled, and its tooltip says that Return is pressed. Why: an approved Return button runs, and the tooltip says
    /// what the press does before the user presses it.
    @Test("an approved Return button is enabled, and its tooltip says it presses Return")
    func approvedReturnIsEnabled() {
        let look = Self.look(Self.typedReturn, approved: true)
        #expect(look.isEnabled)
        #expect(look.tooltip == "Types “Approve” and presses Return")
    }

    /// Input: a Run Steps button with no approval, and then the same button approved. Expected: dimmed with the
    /// approval sentence, then enabled with the steps tooltip "Runs 1 step: Wait 0.3 s". Why: every Run Steps button
    /// runs only after the user approves it, and an approved one says what it runs.
    @Test("a Run Steps button needs its approval, and then says what it runs")
    func stepsNeedApproval() {
        let dimmed = Self.look(Self.steps, approved: false)
        #expect(!dimmed.isEnabled)
        #expect(dimmed.tooltip == MacroWords.notApproved)
        let ready = Self.look(Self.steps, approved: true)
        #expect(ready.isEnabled)
        #expect(ready.tooltip == "Runs 1 step: Wait 0.3 s")
    }

    /// Input: a Type Text button that works in VS Code, with Finder in front, and then with VS Code in front. Expected:
    /// dimmed with "Works only in Visual Studio Code.", then enabled. Why: a button made for one app is dimmed while
    /// that app is not in front, which is the same rule a press applies.
    @Test("a button that works only in one app is dimmed while another app is in front")
    func worksOnlyDimsOutsideItsApp() {
        let dimmed = Self.look(Self.typed, worksIn: [Self.vscode], front: Self.finder)
        #expect(!dimmed.isEnabled)
        #expect(dimmed.tooltip == "Works only in Visual Studio Code.")
        let ready = Self.look(Self.typed, worksIn: [Self.vscode], front: Self.vscode)
        #expect(ready.isEnabled)
    }

    /// Input: a button that works in VS Code, with no app in front, so the front app is unknown. Expected: dimmed with
    /// the same "Works only in" sentence. Why: a press refuses an unknown front app too, so the look agrees with it.
    @Test("an unknown front app dims a button that works only in some apps")
    func unknownFrontAppDims() {
        let look = Self.look(Self.typed, worksIn: [Self.vscode], front: nil)
        #expect(!look.isEnabled)
        #expect(look.tooltip == "Works only in Visual Studio Code.")
    }

    /// Input: a button that works in an app the names table does not hold, and a button that works in two apps, one of
    /// them named. Expected: the sentence names the unnamed app by its bundle id, and names the named app as the table
    /// does. Why: an app with no name is still named, so the sentence never reads as blank.
    @Test("an app with no name in the table is named by its bundle id")
    func unnamedAppUsesItsBundleID() {
        let unknown = "com.example.Notes"
        let unnamed = Self.look(Self.typed, worksIn: [unknown], front: Self.finder)
        #expect(unnamed.tooltip == "Works only in com.example.Notes.")
        let both = Self.look(Self.typed, worksIn: [Self.vscode, unknown], front: Self.finder)
        #expect(both.tooltip == "Works only in Visual Studio Code, com.example.Notes.")
    }

    /// Input: a button that works in any app, with no app in front. Expected: it is enabled. Why: a button with no list
    /// does not depend on the app in front, so an unknown front app never dims it.
    @Test("a button that works in any app stays enabled with no app in front")
    func anyAppIsEnabledWithNoFrontApp() {
        let look = Self.look(Self.typed, worksIn: [], front: nil)
        #expect(look.isEnabled)
        #expect(look.tooltip == "Types “Approve”")
    }

    /// Input: a Return button with no approval, that also works only in VS Code while Finder is in front. Expected: the
    /// approval sentence shows, not the "Works only in" sentence. Why: the approval is the first reason a press does
    /// nothing, as the look checks it first, so the sentence names that reason.
    @Test("when a button is both unapproved and out of its apps, the approval sentence shows")
    func approvalSentenceComesFirst() {
        let look = Self.look(Self.typedReturn, approved: false, worksIn: [Self.vscode], front: Self.finder)
        #expect(!look.isEnabled)
        #expect(look.tooltip == MacroWords.notApproved)
    }

    /// Input: a running Type Text button whose progress is -0.5, then 0.25, then 1.5. Expected: the running fraction is
    /// 0, then 0.25, then 1. Why: the running line cannot be drawn outside its track, so the fraction is kept in range.
    @Test("the running fraction is kept between 0 and 1")
    func fractionIsClamped() {
        let low = Self.running(Self.typed, startedAt: 0, fraction: -0.5, now: 2)
        let middle = Self.running(Self.typed, startedAt: 0, fraction: 0.25, now: 2)
        let high = Self.running(Self.typed, startedAt: 0, fraction: 1.5, now: 2)
        #expect(low.runningFraction == 0)
        #expect(middle.runningFraction == 0.25)
        #expect(high.runningFraction == 1)
    }

    /// Input: a Type Text run that started at 10 seconds, read at 10.49 seconds, at 10.5 seconds and at 12 seconds.
    /// Expected: no running line at 10.49 seconds, and a running line from 10.5 seconds on. Why: a typed run shows its
    /// line from half a second into the run, so a quick typed run shows no line at all. The clock is given, so no test
    /// waits for it.
    @Test("a Type Text run shows the running line from half a second into the run")
    func lineShowsFromHalfASecond() {
        #expect(!Self.running(Self.typed, startedAt: 10, fraction: 0.1, now: 10.49).showsRunningLine)
        #expect(Self.running(Self.typed, startedAt: 10, fraction: 0.1, now: 10.5).showsRunningLine)
        #expect(Self.running(Self.typed, startedAt: 10, fraction: 0.1, now: 12).showsRunningLine)
    }

    /// Input: a Run Steps run that started at 10 seconds, read at 10 seconds and at 10.1 seconds. Expected: the running
    /// line shows at both times. Why: a steps run shows its progress from its first moment, so it shows its line at
    /// once, unlike a typed run that finishes within half a second.
    @Test("a Run Steps run shows the running line at once, from its first moment")
    func stepsRunShowsItsLineAtOnce() {
        #expect(Self.running(Self.steps, startedAt: 10, fraction: 0.1, now: 10).showsRunningLine)
        #expect(Self.running(Self.steps, startedAt: 10, fraction: 0.1, now: 10.1).showsRunningLine)
    }

    /// Input: a button with no run in progress. Expected: no running line and a running fraction of 0. Why: a button
    /// that is not running draws no line.
    @Test("a button that is not running draws no running line")
    func notRunningDrawsNoLine() {
        let look = Self.look(Self.typed)
        #expect(!look.showsRunningLine)
        #expect(look.runningFraction == 0)
    }

    /// Input: the busy tooltip and the refusal time. Expected: the busy tooltip reads "Another macro is running." and a
    /// refusal shows for 3 seconds. Why: a press that finds another macro running says so, for the length of a refusal.
    @Test("a press that finds another macro running shows that sentence for 3 seconds")
    func busyTooltipAndTime() {
        #expect(MacroLook.busyTooltip == "Another macro is running.")
        #expect(MacroLook.refusalSeconds == 3)
    }

    /// Input: a keystroke action, which is not a macro. Expected: it is enabled with no tooltip. Why: the look draws
    /// only macros, so any other action is neither dimmed nor described here.
    @Test("an action that is not a macro is enabled with no tooltip")
    func nonMacroIsEnabledWithNoTooltip() {
        let look = Self.look(.keystroke(keyCode: 40, modifiers: []), approved: false, worksIn: [])
        #expect(look.isEnabled)
        #expect(look.tooltip == nil)
    }
}
