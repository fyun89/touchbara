import Foundation
import Testing

@testable import TouchbaraCore

/// Editing a stored macro: a Type Text or Run Steps button opens in the builder draft with its text, its Return flag,
/// its Works in list and its steps, and the item the draft makes holds the same action and list again.
@Suite("Editing a stored macro button")
struct ButtonDraftMacroEditingTests {
    private static let terminal = "com.apple.Terminal"
    private static let steps: [MacroStep] = [
        .typeText("Run tests"), .wait(milliseconds: 300),
        .keystroke(keyCode: 35, modifiers: [.shift, .command])
    ]

    /// Input: a stored Type Text button "Approve" with Return pressed, that works in Terminal. Expected: the draft is a
    /// Type Text draft with the same text, the Return flag and the Terminal list, and the item it makes is the stored
    /// action with that list and title. Why: an edit starts from what is stored and saves it again unchanged.
    @Test("a stored Type Text button opens with its text, Return flag and Works in list")
    func typedTextOpensWithItsEntries() throws {
        let stored = BarItem(
            id: "approve", kind: .button(.typeText("Approve", pressReturn: true)), title: "Approve",
            worksIn: [Self.terminal])
        let draft = try #require(ButtonDraft(editing: stored))
        #expect(draft.type == .typeText)
        #expect(draft.macro.text == "Approve")
        #expect(draft.macro.pressReturn)
        #expect(draft.macro.worksIn == [Self.terminal])
        let made = try #require(draft.item(id: "approve"))
        #expect(made.kind == stored.kind)
        #expect(made.worksIn == [Self.terminal])
        #expect(made.title == "Approve")
    }

    /// Input: a stored Run Steps button with three steps, a typed text, a wait and a shortcut, and no list. Expected:
    /// the draft is a Run Steps draft whose steps are those three, in order, and the item it makes holds them again.
    /// Why: the steps are the action, so an edit keeps every one of them in its place.
    @Test("a stored Run Steps button opens with its steps, in order")
    func runStepsOpensWithItsSteps() throws {
        let stored = BarItem(id: "run", kind: .button(.steps(Self.steps)), title: "Run tests")
        let draft = try #require(ButtonDraft(editing: stored))
        #expect(draft.type == .runSteps)
        #expect(draft.macro.steps.compactMap(\.step) == Self.steps)
        #expect(draft.item(id: "run")?.kind == stored.kind)
    }

    /// Input: a stored Run Steps button with one wait step that works in Terminal, opened in the builder. Expected: the
    /// item the draft makes works in Terminal, as the stored button did. Why: a Run Steps button saved for one app must
    /// not come back from its draft for every app, since an approval of that button would then cover every app while
    /// the sheet still shows Terminal.
    @Test("a stored Run Steps button keeps its Works in list through the draft")
    func runStepsKeepsItsWorksInList() throws {
        let wait = MacroStep.wait(milliseconds: 300)
        let stored = BarItem(id: "run", kind: .button(.steps([wait])), title: "Run", worksIn: [Self.terminal])
        let draft = try #require(ButtonDraft(editing: stored))
        #expect(draft.item(id: "run")?.worksIn == [Self.terminal])
    }

    /// Input: a stored Type Text button and a stored Run Steps button, each opened in the builder. Expected: each
    /// draft's target is the stored action itself. Why: a draft that changed the action on open would make a saved
    /// approval stop matching the button.
    @Test("the draft's target is the stored macro action")
    func targetIsTheStoredAction() throws {
        let typed = BarItem(id: "approve", kind: .button(.typeText("Approve")), title: "Approve")
        let steps = BarItem(id: "run", kind: .button(.steps(Self.steps)), title: "Run")
        #expect(try #require(ButtonDraft(editing: typed)).targetAction == .typeText("Approve"))
        #expect(try #require(ButtonDraft(editing: steps)).targetAction == .steps(Self.steps))
    }

    /// Input: a stored Type Text button whose title the user typed, opened in the builder. Expected: the draft keeps
    /// the user's title and does not take a title from the text. Why: a title the user set is kept on edit, as the
    /// builder keeps the title of any other kind.
    @Test("a stored macro keeps the title the user typed")
    func storedTitleIsKept() throws {
        let stored = BarItem(id: "approve", kind: .button(.typeText("Approve")), title: "Sign off")
        let draft = try #require(ButtonDraft(editing: stored))
        #expect(draft.title == "Sign off")
    }
}
