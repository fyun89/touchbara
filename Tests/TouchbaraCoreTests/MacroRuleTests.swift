import Foundation
import Testing

@testable import TouchbaraCore

/// The limits of a macro, as `MacroRule` and `BarAction.typeTextProblem` judge them: one to twenty steps, a wait of
/// 100 to 5,000 milliseconds with a default of 300, at most 30,000 milliseconds of waiting in one run, text that
/// passes the typeText rule, and step addresses that open only an app bundle or a web address. The rules are pure,
/// so no test needs a clock, a window or a running app.
@Suite("macro limits")
struct MacroRuleTests {
    /// The list of `count` waits of 300 milliseconds, each a step of its own.
    private func waitSteps(count: Int) -> [MacroStep] {
        Array(repeating: MacroStep.wait(milliseconds: 300), count: count)
    }

    /// The URL of `text`, which every sample in this suite holds as a valid address.
    private func url(_ text: String) throws -> URL {
        try #require(URL(string: text))
    }

    /// Input: the limits as the rule holds them. Expected: one to twenty steps, a wait of 100 to 5,000 milliseconds,
    /// a default wait of 300, a total wait of 30,000 milliseconds and a typed text of 200 characters. Why: these are
    /// the numbers a user is told about, so changing one must be a deliberate change that this test shows.
    @Test("the macro limits are the ones the builder states")
    func limitsAreTheStatedOnes() {
        #expect(MacroRule.stepCountRange == 1...20)
        #expect(MacroRule.waitRange == 100...5_000)
        #expect(MacroRule.defaultWaitMilliseconds == 300)
        #expect(MacroRule.totalWaitLimit == 30_000)
        #expect(BarAction.typeTextLimit == 200)
    }

    /// Input: lists of one and of twenty wait steps, the two ends of the step count. Expected: both are accepted.
    /// Why: a Run Steps button holds at least one step and at most twenty.
    @Test("1 and 20 steps are accepted", arguments: [1, 20])
    func stepCountAtTheEndsIsAccepted(count: Int) {
        #expect(MacroRule.stepsProblem(waitSteps(count: count)) == nil, "\(count) steps")
    }

    /// Input: lists of zero and of twenty-one wait steps, just outside the step count. Expected: both are refused.
    /// Why: an empty button does nothing, and a button over twenty steps would run longer than the builder shows.
    @Test("zero steps and 21 steps are refused", arguments: [0, 21])
    func stepCountOutsideTheRangeIsRefused(count: Int) {
        #expect(MacroRule.stepsProblem(waitSteps(count: count)) != nil, "\(count) steps")
    }

    /// Input: six waits of 5,000 milliseconds, which add up to exactly 30,000. Expected: the list is accepted.
    /// Why: the total of the waits is inclusive, so a run may wait the whole 30 seconds.
    @Test("a total wait of exactly 30,000 milliseconds is accepted")
    func totalWaitAtTheLimitIsAccepted() {
        let steps = Array(repeating: MacroStep.wait(milliseconds: 5_000), count: 6)
        #expect(MacroRule.stepsProblem(steps) == nil)
    }

    /// Input: six waits of 5,000 milliseconds and one of 100, which add up to 30,100. Expected: the list is refused.
    /// Why: one run never waits longer than 30 seconds in all, however the waits are split.
    @Test("a total wait of 30,100 milliseconds is refused")
    func totalWaitOverTheLimitIsRefused() {
        var steps = Array(repeating: MacroStep.wait(milliseconds: 5_000), count: 6)
        steps.append(.wait(milliseconds: 100))
        #expect(MacroRule.stepsProblem(steps) != nil)
    }

    /// Input: the waits of 100 and 5,000 milliseconds, the two ends of the range, and the waits of 99 and 5,001 just
    /// outside it. Expected: the first two are accepted and the last two are refused. Why: a single wait follows the
    /// same inclusive range as the file reader.
    @Test("a single wait is accepted from 100 to 5000 milliseconds and refused just outside")
    func singleWaitFollowsTheRange() {
        #expect(MacroRule.waitProblem(100) == nil)
        #expect(MacroRule.waitProblem(5_000) == nil)
        #expect(MacroRule.waitProblem(99) != nil)
        #expect(MacroRule.waitProblem(5_001) != nil)
    }

    /// Input: a typed step text of 200 characters, which is the limit. Expected: it is accepted. Why: a step text
    /// follows the same limit as a typed text.
    @Test("a step text of exactly 200 characters is accepted")
    func stepTextAtTheLimitIsAccepted() {
        let text = String(repeating: "a", count: 200)
        #expect(MacroRule.stepsProblem([.typeText(text)]) == nil)
    }

    /// Input: a typed step text of 201 characters, one over the limit. Expected: it is refused. Why: no text longer
    /// than the limit can be typed in one step.
    @Test("a step text of 201 characters is refused")
    func stepTextOverTheLimitIsRefused() {
        let text = String(repeating: "a", count: 201)
        #expect(MacroRule.stepsProblem([.typeText(text)]) != nil)
    }

    /// Input: a typed step text that is empty, and one that holds U+F728, the forward delete key. Expected: each is
    /// refused. Why: an empty text types nothing, and a function-key character presses a key of its own.
    @Test("an empty step text and a step text with a function-key character are refused")
    func emptyAndFunctionKeyTextsAreRefused() {
        #expect(MacroRule.stepsProblem([.typeText("")]) != nil)
        #expect(MacroRule.stepsProblem([.typeText("fn\u{F728}key")]) != nil)
    }

    /// Input: a typed step text that holds a bell character and the word "secret". Expected: the list is refused and
    /// the reason does not repeat the text. Why: a phrase may be private, so no message shows it.
    @Test("a refused step text is named by its rule and does not echo the text")
    func refusedStepTextIsNotEchoed() {
        let problem = MacroRule.stepsProblem([.typeText("secret\u{7}phrase")])
        #expect(problem != nil)
        #expect(problem?.contains("secret") == false, "the refusal echoed the text: \(problem ?? "")")
    }

    /// Input: a keystroke step, which types no text and waits for nothing. Expected: a list holding one is accepted.
    /// Why: a press of keys is always a valid step, so the list rule never refuses it.
    @Test("a keystroke step is accepted by the list rule")
    func keystrokeStepIsAccepted() {
        #expect(MacroRule.stepsProblem([.keystroke(keyCode: 36, modifiers: [])]) == nil)
    }

    /// Input: step addresses to an app bundle, matched in any case as the Apps heading matches them, and to http and
    /// https web addresses. Expected: each is accepted. Why: a step may open an app or a web page, and only those.
    @Test(
        "a step address to an app bundle or a web address is accepted",
        arguments: [
            "file:///Applications/Safari.app", "file:///Applications/Old.APP", "https://github.com",
            "http://example.com"
        ])
    func allowedStepURLsAreAccepted(text: String) throws {
        #expect(MacroRule.stepURLProblem(try url(text)) == nil, "\(text)")
    }

    /// Input: the step address to a file named `..app`, which starts with two dots and ends in .app. Expected: it is
    /// accepted. Why: the Apps heading and the Hidden list read such a name as an app bundle (`AppBundleName`), and a
    /// step address follows that same rule, so the macro rule and the Apps heading cannot disagree.
    @Test("a step address to a file named ..app is accepted, as the Apps heading reads it")
    func dotDotAppNameIsAnAppBundle() throws {
        #expect(MacroRule.stepURLProblem(try url("file:///Applications/..app")) == nil)
    }

    /// Input: step addresses to a script ending in `.command` or `.sh`, a mail link, a custom app scheme and a plain
    /// document. Expected: each is refused. Why: a step must not run a script, start another app's scheme or open a
    /// document.
    @Test(
        "a step address that is a script, a mail link, a custom scheme or a document is refused",
        arguments: [
            "file:///Users/me/bin/deploy.command",
            "file:///Users/me/bin/deploy.sh",
            "mailto:someone@example.com",
            "x-custom://run",
            "file:///Users/me/notes.txt"
        ])
    func refusedStepURLsAreRefused(text: String) throws {
        #expect(MacroRule.stepURLProblem(try url(text)) != nil, "\(text)")
    }

    /// Input: six waits of 5,000 milliseconds, which add up to 30,000, with four keystrokes between them. Expected:
    /// the list is accepted. Why: the total counts the waits alone, so a press of keys uses none of the waiting budget.
    @Test("the total counts only the waits, not the keystrokes")
    func totalCountsOnlyWaits() {
        var steps = Array(repeating: MacroStep.wait(milliseconds: 5_000), count: 6)
        steps += Array(repeating: MacroStep.keystroke(keyCode: 36, modifiers: []), count: 4)
        #expect(MacroRule.stepsProblem(steps) == nil)
    }
}
