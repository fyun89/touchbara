import Foundation
import Testing

@testable import TouchbaraCore

/// A stored step opened in the editor: the step draft of each kind makes the same step again, and it opens with the
/// kind and the words of that step, so the steps list shows what was stored.
@Suite("Step draft made from a stored step")
struct StepDraftFromStepTests {
    /// Input: one stored step of each kind: a shortcut, a typed text, an app, a web address and a wait. Expected: the
    /// draft of each makes the stored step again. Why: an edit that opens a step and saves it must not change the step.
    @Test("each kind of stored step is made again from its own draft")
    func eachKindRoundTrips() throws {
        let safari = URL(fileURLWithPath: "/Applications/Safari.app")
        let github = try #require(URL(string: "https://www.github.com"))
        let steps: [MacroStep] = [
            .keystroke(keyCode: 35, modifiers: [.shift, .command]), .typeText("Run tests"),
            .openURL(safari), .openURL(github), .wait(milliseconds: 1_500)
        ]
        for step in steps {
            #expect(StepDraft(step: step).step == step)
        }
    }

    /// Input: a stored app step, a stored web step, a stored app step whose file name ends in capitals, and a stored
    /// wait. Expected: the drafts open on Open App, Open Website, Open App and Wait, and read "Open Safari" and "Wait
    /// 1.5 s" as their summaries. Why: the kind follows what the step opens, so an app is never shown as a website.
    @Test("a stored step opens on its own kind, and shows its own words")
    func kindAndSummaryFollowTheStep() throws {
        let github = try #require(URL(string: "https://www.github.com"))
        let safari = URL(fileURLWithPath: "/Applications/Safari.app")
        let caps = URL(fileURLWithPath: "/Applications/NOTES.APP")
        #expect(StepDraft(step: .openURL(safari)).kind == .openApp)
        #expect(StepDraft(step: .openURL(github)).kind == .openWebsite)
        #expect(StepDraft(step: .openURL(caps)).kind == .openApp)
        #expect(StepDraft(step: .wait(milliseconds: 1_500)).kind == .wait)
        #expect(StepDraft(step: .openURL(safari)).summary == "Open Safari")
        #expect(StepDraft(step: .wait(milliseconds: 1_500)).summary == "Wait 1.5 s")
    }

    /// Input: a stored wait of 50 milliseconds, under the shortest wait. Expected: the draft still makes the step, and
    /// its note gives the range. Why: a stored step that is out of range is shown with its reason, not dropped.
    @Test("a stored wait out of range is still made, and its note gives the range")
    func outOfRangeWaitKeepsItsNote() {
        let draft = StepDraft(step: .wait(milliseconds: 50))
        #expect(draft.step == .wait(milliseconds: 50))
        #expect(draft.note == "a Wait step holds 100 to 5000 milliseconds")
    }
}
