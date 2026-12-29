import Foundation
import Testing

@testable import TouchbaraCore

/// The Type Text and Run Steps drafts of a button: what a macro button can be added with, the note line,
/// the fill-in title, the approval it needs and the Works in list it keeps. The entries of both kinds survive a
/// change of kind. The tests go through `ButtonDraft`, where the macro parts are wired into the button.
@Suite("Macro button draft")
struct MacroDraftTests {
    private static let terminal = "com.apple.Terminal"

    /// One row of the Type Text table: a name for the case, the text, and whether Add is allowed.
    private struct TextRow {
        let name: String
        let text: String
        let allowed: Bool
    }

    /// One row of the Run Steps table: a name for the case, the steps, and whether Add is allowed.
    private struct StepsRow {
        let name: String
        let steps: [StepDraft]
        let allowed: Bool
    }

    /// A Type Text draft with `text`, typed without Return.
    private static func typeDraft(_ text: String) -> ButtonDraft {
        var draft = ButtonDraft(type: .typeText)
        draft.setText(text)
        return draft
    }

    /// A Run Steps draft with `steps`.
    private static func stepsDraft(_ steps: [StepDraft]) -> ButtonDraft {
        var draft = ButtonDraft(type: .runSteps)
        draft.setSteps(steps)
        return draft
    }

    /// A Wait step of `milliseconds`.
    private static func wait(_ milliseconds: Int) -> StepDraft {
        var step = StepDraft(kind: .wait)
        step.milliseconds = milliseconds
        return step
    }

    /// A Type Text step with `text`.
    private static func typed(_ text: String) -> StepDraft {
        var step = StepDraft(kind: .typeText)
        step.text = text
        return step
    }

    /// Input: each Type Text row and each Run Steps row of the table. Expected: Add is allowed exactly when the
    /// row says. Why: a macro button is added only with text or steps that can run, and with a title.
    @Test("Add is allowed for a macro exactly when its text or steps can run and it has a title")
    func canAddTable() {
        let textRows = [
            TextRow(name: "a short phrase", text: "Approve", allowed: true),
            TextRow(name: "an empty text", text: "", allowed: false),
            TextRow(name: "spaces only, so no title", text: "   ", allowed: false),
            TextRow(name: "exactly 200 characters", text: String(repeating: "a", count: 200), allowed: true),
            TextRow(name: "201 characters", text: String(repeating: "a", count: 201), allowed: false),
            TextRow(name: "a line break", text: "Run\ntests", allowed: false)
        ]
        for row in textRows {
            #expect(Self.typeDraft(row.text).canAdd == row.allowed, "Type Text: \(row.name)")
        }

        let stepRows = [
            StepsRow(name: "no steps", steps: [], allowed: false),
            StepsRow(name: "one valid step", steps: [Self.typed("Run tests")], allowed: true),
            StepsRow(name: "21 steps", steps: Array(repeating: Self.typed("a"), count: 21), allowed: false),
            StepsRow(name: "a wait under the shortest", steps: [Self.wait(50)], allowed: false),
            StepsRow(
                name: "waits over 30 seconds", steps: Array(repeating: Self.wait(3_000), count: 11),
                allowed: false),
            StepsRow(name: "a step with no entry yet", steps: [StepDraft(kind: .pressKeys)], allowed: false)
        ]
        for row in stepRows {
            #expect(Self.stepsDraft(row.steps).canAdd == row.allowed, "Run Steps: \(row.name)")
        }
    }

    /// Input: three steps, a valid Type Text step, then two Wait steps of 50 and 60 milliseconds. Expected: the
    /// note names the first step that cannot run, "Step 2: a Wait step holds 100 to 5000 milliseconds", and Add
    /// is not allowed. Why: the note names the first failing step, so the user knows which one to fix.
    @Test("the note names the first step that cannot run")
    func noteNamesTheFirstInvalidStep() {
        let draft = Self.stepsDraft([Self.typed("Run tests"), Self.wait(50), Self.wait(60)])
        #expect(draft.note == "Step 2: a Wait step holds 100 to 5000 milliseconds")
        #expect(!draft.canAdd)
    }

    /// Input: a Run Steps draft with no steps. Expected: no note, and Add is not allowed. Why: an empty list asks
    /// for nothing yet, so the note line stays empty.
    @Test("no steps give no note")
    func noStepsGiveNoNote() {
        let draft = Self.stepsDraft([])
        #expect(draft.note == nil)
        #expect(!draft.canAdd)
    }

    /// Input: a Run Steps draft whose only step is a Press Keys step with no keys, and then one whose only step is
    /// a Type Text step with no text. Expected: the note line is empty in both, and Add is not allowed. Why: a
    /// step still missing its entry is not yet a wrong one, so the list names no count or text problem for it.
    @Test("a step still missing its entry gives no note on the list")
    func missingEntryGivesNoListNote() {
        let keys = Self.stepsDraft([StepDraft(kind: .pressKeys)])
        #expect(keys.note == nil)
        #expect(!keys.canAdd)

        let text = Self.stepsDraft([StepDraft(kind: .typeText)])
        #expect(text.note == nil)
        #expect(!text.canAdd)
    }

    /// Input: a Type Text draft with a text of 201 characters. Expected: the note gives the reason the text cannot
    /// be typed. Why: the user sees why Add is off, in the note line under the text.
    @Test("a text that cannot be typed gives its reason as the note")
    func typeTextNoteGivesTheReason() {
        let draft = Self.typeDraft(String(repeating: "a", count: 201))
        #expect(draft.note == "the text to type is too long, it holds at most 200 characters")
    }

    /// Input: a Type Text draft with a 30-character text and no title typed. Expected: the title is the first 24
    /// characters of the text. Why: the title fills in from the text and is cut, as the builder's fill-in does.
    @Test("a Type Text title fills in from the first 24 characters of the text")
    func typeTextTitleIsCutAt24() {
        let draft = Self.typeDraft("abcdefghijklmnopqrstuvwxyz1234")
        #expect(draft.title == "abcdefghijklmnopqrstuvwx")
    }

    /// Input: a Run Steps draft whose first step opens Safari, and one whose first step is a typed text of 30
    /// characters. Expected: the first title is "Safari", and the second is the step's summary without its verb,
    /// cut at 24 characters. Why: the title fills in from the first step, without the verb that names the kind.
    @Test("a Run Steps title fills in from the first step, without its verb, cut at 24")
    func runStepsTitleComesFromTheFirstStep() {
        var app = StepDraft(kind: .openApp)
        app.appURL = URL(fileURLWithPath: "/Applications/Safari.app")
        #expect(Self.stepsDraft([app]).title == "Safari")

        let long = Self.typed("abcdefghijklmnopqrstuvwxyz1234")
        let title = Self.stepsDraft([long]).title
        #expect(title == "“abcdefghijklmnopqrstuvw")
        #expect(title.count == 24)
    }

    /// Input: a Type Text draft with "Approve" without Return, then with Return, and a Run Steps draft with one
    /// Wait step. Expected: the first needs no approval, and the second and the third need one. Why: a press that
    /// presses Return, and every Run Steps button, runs only after the user approves it.
    @Test("Return and Run Steps need an approval, and plain typing does not")
    func returnAndStepsNeedAnApproval() throws {
        var typing = Self.typeDraft("Approve")
        #expect(!MacroApprovalRule.needsApproval(try #require(typing.targetAction)))
        typing.setPressReturn(true)
        #expect(MacroApprovalRule.needsApproval(try #require(typing.targetAction)))

        let steps = Self.stepsDraft([Self.wait(300)])
        #expect(MacroApprovalRule.needsApproval(try #require(steps.targetAction)))
    }

    /// Input: a Type Text draft with "Approve" and Return set, changed to Open App and back to Type Text. A Run
    /// Steps draft with one Wait step, changed to Open App and back. Expected: the text, the Return flag and the
    /// steps are all still there. Why: each kind keeps its entry while the sheet lives, so a change of kind loses
    /// nothing that was typed.
    @Test("a change of kind keeps the typed text, the Return flag and the steps")
    func kindChangeKeepsTheMacroEntries() {
        var typing = Self.typeDraft("Approve")
        typing.setPressReturn(true)
        typing.setType(.openApp)
        typing.setType(.typeText)
        #expect(typing.macro.text == "Approve")
        #expect(typing.macro.pressReturn)

        var steps = Self.stepsDraft([Self.wait(300)])
        steps.setType(.openApp)
        steps.setType(.runSteps)
        #expect(steps.macro.steps == [Self.wait(300)])
    }

    /// Input: a Type Text draft with "Approve" and the list Terminal, made into a button, and the same list on an
    /// Open App draft made into a button. Expected: the macro button works in Terminal only, and the app button
    /// works in any app. Why: only a macro keeps a Works in list, so an app button never carries one.
    @Test("a made macro keeps its Works in list, and a made app button keeps none")
    func worksInIsKeptOnlyByMacros() {
        var typing = Self.typeDraft("Approve")
        typing.setWorksIn([Self.terminal])
        #expect(typing.item(id: "approve")?.worksIn == [Self.terminal])

        var app = ButtonDraft(type: .openApp)
        _ = app.chooseApp(URL(fileURLWithPath: "/Applications/Safari.app"))
        app.setWorksIn([Self.terminal])
        #expect(app.item(id: "safari")?.worksIn == [])
    }

    /// Input: a Type Text draft given Terminal, a blank app, Terminal again and VS Code. Expected: the draft and the
    /// made button keep Terminal and VS Code, once each and in the order given, and no blank app. Why: a blank app
    /// is refused when the file is read and a repeat is dropped, so the draft keeps neither, and the button reads
    /// back as it was made.
    @Test("the Works in list keeps each app once, in order, and never a blank app")
    func worksInKeepsEachAppOnceAndNoBlank() {
        let vscode = "com.microsoft.VSCode"
        var typing = Self.typeDraft("Approve")
        typing.setWorksIn([Self.terminal, "", Self.terminal, vscode])
        #expect(typing.macro.worksIn == [Self.terminal, vscode])
        #expect(typing.item(id: "approve")?.worksIn == [Self.terminal, vscode])
    }

    /// Input: a Type Text draft with "Approve" and Return set, and a Run Steps draft with one Type Text step
    /// "Run tests". Expected: the made buttons hold the typed text with its Return, and the steps as they were
    /// given. Why: the button runs what the draft holds, and nothing else.
    @Test("the made buttons hold the typed text and the steps")
    func madeButtonsHoldWhatTheDraftHolds() {
        var typing = Self.typeDraft("Approve")
        typing.setPressReturn(true)
        #expect(typing.item(id: "approve")?.kind == .button(.typeText("Approve", pressReturn: true)))

        let steps = Self.stepsDraft([Self.typed("Run tests")])
        #expect(steps.item(id: "run")?.kind == .button(.steps([.typeText("Run tests")])))
    }
}
