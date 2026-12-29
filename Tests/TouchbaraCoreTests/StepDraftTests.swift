import Foundation
import Testing

@testable import TouchbaraCore

/// One step of a Run Steps button: its summary in the steps list, the note that says why it cannot run, and
/// the step it makes. A summary names the step in a few words. A note gives the reason in the words of the
/// field it belongs to.
@Suite("Macro step draft")
struct StepDraftTests {
    /// Input: a Press Keys step with Shift, Command and the P key (key code 35). Expected: the summary
    /// "Press ⇧⌘P", and the keystroke step with the same key and modifiers. Why: the summary shows the keys
    /// as the user reads them.
    @Test("a Press Keys step is named by its shortcut")
    func pressKeysIsNamedByItsShortcut() {
        var step = StepDraft(kind: .pressKeys)
        step.shortcut = ButtonShortcut(keyCode: 35, modifiers: [.shift, .command])
        #expect(step.summary == "Press ⇧⌘P")
        #expect(step.step == .keystroke(keyCode: 35, modifiers: [.shift, .command]))
    }

    /// Input: a Press Keys step with no shortcut recorded. Expected: no step, no note, and the kind's name as
    /// the summary. Why: a missing entry is not yet a wrong one, so the note line stays empty until the user
    /// records the keys.
    @Test("a Press Keys step with no shortcut makes no step and gives no note")
    func pressKeysWithoutAShortcutIsMissing() {
        let step = StepDraft(kind: .pressKeys)
        #expect(step.step == nil)
        #expect(step.note == nil)
        #expect(step.summary == "Press Keys")
    }

    /// Input: a Type Text step with the text "Run tests". Expected: the summary "Type “Run tests”" with no
    /// ellipsis, and the Type Text step with that text. Why: a text that is not cut is shown whole, so the
    /// ellipsis only marks a cut.
    @Test("a short typed text is named whole, with no ellipsis")
    func shortTypedTextIsNamedWhole() {
        var step = StepDraft(kind: .typeText)
        step.text = "Run tests"
        #expect(step.summary == "Type “Run tests”")
        #expect(step.step == .typeText("Run tests"))
    }

    /// Input: a Type Text step with no text yet. Expected: no step and no note, and the summary is the kind's
    /// name, "Type Text", with no empty quotes. Why: an empty text is a missing entry, not a wrong one, so the
    /// step reads as its kind until the text is typed, as a Press Keys step does.
    @Test("an empty Type Text step makes no step, gives no note, and is named by its kind")
    func emptyTypedTextIsMissing() {
        let step = StepDraft(kind: .typeText)
        #expect(step.step == nil)
        #expect(step.note == nil)
        #expect(step.summary == "Type Text")
    }

    /// Input: a Type Text step with a 30-character text. Expected: the summary holds the first 24 characters,
    /// then an ellipsis and the closing quote. Why: a long text is named by its start, and the ellipsis shows
    /// that it was cut.
    @Test("a long typed text is named by its first 24 characters, with an ellipsis")
    func longTypedTextIsCutAt24() {
        var step = StepDraft(kind: .typeText)
        step.text = "abcdefghijklmnopqrstuvwxyz1234"
        #expect(step.summary == "Type “abcdefghijklmnopqrstuvwx…”")
    }

    /// Input: an Open App step with the app Safari. Expected: the summary "Open Safari", and the step that opens
    /// the app. Why: an app is named by its file name without the .app extension, as the builder names it.
    @Test("an Open App step is named by its app")
    func openAppIsNamedByItsApp() {
        let app = URL(fileURLWithPath: "/Applications/Safari.app")
        var step = StepDraft(kind: .openApp)
        step.appURL = app
        #expect(step.summary == "Open Safari")
        #expect(step.step == .openURL(app))
    }

    /// Input: an Open Website step with the address "https://www.github.com". Expected: the summary
    /// "Open github.com", and the step that opens the address. Why: a web address is named by its host,
    /// without "www.".
    @Test("an Open Website step is named by its host")
    func openWebsiteIsNamedByItsHost() throws {
        var step = StepDraft(kind: .openWebsite)
        step.websiteText = "https://www.github.com"
        let address = try #require(URL(string: "https://www.github.com"))
        #expect(step.summary == "Open github.com")
        #expect(step.step == .openURL(address))
    }

    /// Input: a Wait step of the default wait, and a Wait step of 1500 milliseconds. Expected: "Wait 0.3 s"
    /// and "Wait 1.5 s". Why: a wait is shown in seconds, to one decimal place, as the steps list shows it.
    @Test("a Wait step is named in seconds")
    func waitIsNamedInSeconds() {
        let normal = StepDraft(kind: .wait)
        var long = StepDraft(kind: .wait)
        long.milliseconds = 1_500
        #expect(normal.summary == "Wait 0.3 s")
        #expect(long.summary == "Wait 1.5 s")
    }

    /// Input: an empty Type Text step, then a Type Text step of 201 characters. Expected: the first gives no
    /// note, and the second gives the reason the text cannot be typed. Why: an empty entry names nothing yet,
    /// while a text that cannot be typed says why.
    @Test("a typed text names why it cannot be typed, and an empty one names nothing")
    func typeTextNotes() {
        let empty = StepDraft(kind: .typeText)
        #expect(empty.note == nil)
        var long = StepDraft(kind: .typeText)
        long.text = String(repeating: "a", count: BarAction.typeTextLimit + 1)
        #expect(long.note == "the text to type is too long, it holds at most 200 characters")
    }

    /// Input: a Wait step of 50 milliseconds, under the shortest wait. Expected: the step is still made, and
    /// its note gives the range of a Wait step. Why: the step is judged by its note, so the user sees the range,
    /// and the step is refused until the wait is in range.
    @Test("a Wait step outside the range gives the range as its note")
    func waitOutsideTheRangeGivesANote() {
        var step = StepDraft(kind: .wait)
        step.milliseconds = 50
        #expect(step.step == .wait(milliseconds: 50))
        #expect(step.note == "a Wait step holds 100 to 5000 milliseconds")
    }

    /// Input: an Open Website step with the text "not an address", then one with "example.com" (an address
    /// with no scheme), then one with nothing typed. Expected: the first gives the web address note and no
    /// step, the second gives a step and no note, and the empty one gives neither. Why: the note line names
    /// what is wrong with the typed address, and an address not yet typed is missing, not wrong.
    @Test("an Open Website step names a bad address, and an empty one is missing")
    func openWebsiteNotes() {
        var bad = StepDraft(kind: .openWebsite)
        bad.websiteText = "not an address"
        #expect(bad.step == nil)
        #expect(bad.note == ButtonDraft.websiteNote)

        var withoutScheme = StepDraft(kind: .openWebsite)
        withoutScheme.websiteText = "example.com"
        #expect(withoutScheme.step != nil)
        #expect(withoutScheme.note == nil)

        let empty = StepDraft(kind: .openWebsite)
        #expect(empty.step == nil)
        #expect(empty.note == nil)
    }

    /// Input: an Open App step with a text file, which is not an app. Expected: the note says what a step may
    /// open. Why: a step opens an app or a web address only, so any other file names its reason.
    @Test("an Open App step with a file that is not an app names what a step may open")
    func openAppNotAnAppNamesTheRule() {
        var step = StepDraft(kind: .openApp)
        step.appURL = URL(fileURLWithPath: "/Users/someone/notes.txt")
        #expect(
            step.note
                == "a step opens an app or a web address that starts with http or https, and nothing else")
    }

    /// Input: a Type Text step with the text "Approve", changed to Wait and back, and a Wait step of 900
    /// milliseconds changed to Type Text and back. Expected: the text and the wait are still there after each
    /// round trip. Why: each kind keeps its entry while the sheet lives, so a change of kind loses nothing that
    /// was typed.
    @Test("a change of kind keeps each kind's entry")
    func kindChangeKeepsTheEntries() {
        var text = StepDraft(kind: .typeText)
        text.text = "Approve"
        text.kind = .wait
        text.kind = .typeText
        #expect(text.text == "Approve")

        var wait = StepDraft(kind: .wait)
        wait.milliseconds = 900
        wait.kind = .typeText
        wait.kind = .wait
        #expect(wait.milliseconds == 900)
    }
}
