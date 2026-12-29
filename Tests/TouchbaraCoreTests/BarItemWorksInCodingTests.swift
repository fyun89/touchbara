import Testing

@testable import TouchbaraCore

/// The Works in list of a macro button in its JSON form. The list is read for Type Text and Run Steps only.
/// Any other action reads it as nothing, so a hand edit there never refuses the file.
@Suite("Works in list JSON")
struct BarItemWorksInCodingTests {
    private static let terminal = "com.apple.Terminal"
    private static let vscode = "com.microsoft.VSCode"
    private static let keystroke = BarAction.keystroke(keyCode: 36, modifiers: [])

    /// Input: a Type Text button whose file holds the list Terminal, then VS Code. Expected: the item holds the same
    /// two ids in that order. Why: the list is the app restriction the press checks, so it must read as written.
    @Test("a Type Text button reads its Works in list in file order")
    func typeTextReadsTheListInFileOrder() throws {
        let json =
            #"{"type":"button","id":"approve","title":"Approve","action":{"type":"typeText","text":"Approve"}"#
            + #","worksIn":["com.apple.Terminal","com.microsoft.VSCode"]}"#
        let item = try decodeJSON(BarItem.self, json)
        #expect(item.worksIn == [Self.terminal, Self.vscode])
    }

    /// Input: a file whose list names Terminal, VS Code and Terminal again. Expected: the item holds Terminal and VS
    /// Code, each once, in the order they first appear. Why: a repeated id names no new app, so it is read once.
    @Test("a repeated app id in the list is read once, where it first appears")
    func repeatedIdsAreReadOnce() throws {
        let json =
            #"{"type":"button","id":"approve","title":"Approve","action":{"type":"typeText","text":"Approve"}"#
            + #","worksIn":["com.apple.Terminal","com.microsoft.VSCode","com.apple.Terminal"]}"#
        let item = try decodeJSON(BarItem.self, json)
        #expect(item.worksIn == [Self.terminal, Self.vscode])
    }

    /// Input: a Type Text button with no list key. Expected: the item works in any app, so its list is empty. Why: a
    /// file written before this key existed must read as an any-app button, as it did before.
    @Test("a button with no list key works in any app")
    func missingListIsAnyApp() throws {
        let json =
            #"{"type":"button","id":"approve","title":"Approve","action":{"type":"typeText","text":"Approve"}}"#
        let item = try decodeJSON(BarItem.self, json)
        #expect(item.worksIn.isEmpty)
    }

    /// Input: a Type Text button with an empty list, and the same button with one app. Expected: the empty list writes
    /// no key, and the one-app list writes its key as a list of text. Why: an any-app button keeps the file it had, so
    /// existing files do not change on the next save.
    @Test("an empty list is not written, and a list is written as a list of text")
    func onlyANonEmptyListIsWritten() throws {
        let anyApp = BarItem(id: "approve", kind: .button(.typeText("Approve")), title: "Approve")
        let oneApp = BarItem(
            id: "approve", kind: .button(.typeText("Approve")), title: "Approve", worksIn: [Self.terminal])
        #expect(!(try encodeJSON(anyApp)).contains("worksIn"))
        #expect((try encodeJSON(oneApp)).contains(#""worksIn":["com.apple.Terminal"]"#))
    }

    /// Input: a Type Text button with Return and two apps, saved and read back. Expected: the read item equals the
    /// original, list and all. Why: a save must keep the approved restriction exactly.
    @Test("a Type Text button keeps its list through a save and a read")
    func typeTextRoundTripsTheList() throws {
        let item = BarItem(
            id: "approve", kind: .button(.typeText("Approve", pressReturn: true)), title: "Approve",
            worksIn: [Self.terminal, Self.vscode])
        #expect(try decodeJSON(BarItem.self, encodeJSON(item)) == item)
    }

    /// Input: a Run Steps button with one Wait step and the list Terminal, saved and read back. Expected: the read
    /// item equals the original, list and all. Why: a Run Steps button is restricted by the same list as Type Text.
    @Test("a Run Steps button keeps its list through a save and a read")
    func runStepsRoundTripsTheList() throws {
        let item = BarItem(
            id: "run", kind: .button(.steps([.wait(milliseconds: 300)])), title: "Run",
            worksIn: [Self.terminal])
        #expect(try decodeJSON(BarItem.self, encodeJSON(item)) == item)
    }

    /// Input: a Type Text button whose list holds the number 1. Expected: the file is refused. Why: a list that is not
    /// text is a damaged value, and a damaged value refuses the file, as every other value does.
    @Test("a list that holds a value which is not text refuses the button")
    func aNonTextIdRefusesTheButton() {
        let json =
            #"{"type":"button","id":"approve","title":"Approve","action":{"type":"typeText","text":"Approve"}"#
            + #","worksIn":[1]}"#
        #expect(decodingProblem(BarItem.self, json) != nil)
    }

    /// Input: a Type Text button whose list holds an empty text. Expected: the file is refused. Why: an empty id names
    /// no app, so it can never be a valid restriction.
    @Test("a list that holds an empty id refuses the button")
    func anEmptyIdRefusesTheButton() {
        let json =
            #"{"type":"button","id":"approve","title":"Approve","action":{"type":"typeText","text":"Approve"}"#
            + #","worksIn":[""]}"#
        #expect(decodingProblem(BarItem.self, json) != nil)
    }

    /// Input: a Type Text button whose `worksIn` is one text, not a list. Expected: the file is refused. Why: the key
    /// has one shape, a list, and a single text is not a list.
    @Test("a Works in value that is one text, not a list, refuses the button")
    func aSingleTextRefusesTheButton() {
        let json =
            #"{"type":"button","id":"approve","title":"Approve","action":{"type":"typeText","text":"Approve"}"#
            + #","worksIn":"com.apple.Terminal"}"#
        #expect(decodingProblem(BarItem.self, json) != nil)
    }

    /// Input: a keystroke button with a valid list, and the same button with a malformed list. Expected: both read
    /// with an empty list and neither is refused. Why: a keystroke does not use the list, so the list is ignored and
    /// never a reason to refuse the file.
    @Test("a keystroke button reads its list as nothing, even a malformed one")
    func keystrokeIgnoresTheList() throws {
        let action = #""action":{"type":"keystroke","keyCode":36,"modifiers":[]}"#
        let valid =
            #"{"type":"button","id":"enter","title":"Enter",\#(action),"worksIn":["com.apple.Terminal"]}"#
        let malformed = #"{"type":"button","id":"enter","title":"Enter",\#(action),"worksIn":[1]}"#
        #expect(try decodeJSON(BarItem.self, valid).worksIn.isEmpty)
        #expect(try decodeJSON(BarItem.self, malformed).worksIn.isEmpty)
    }

    /// Input: a macro button and a copy of it with a new title and no width. Expected: the copy keeps the same list.
    /// Why: every copy keeps every field, so a rename can never drop the restriction (the copy rule of the item model).
    @Test("a copy of a macro button keeps its list")
    func aCopyKeepsTheList() {
        let item = BarItem(
            id: "approve", kind: .button(.typeText("Approve")), title: "Approve", worksIn: [Self.terminal])
        let renamed = item.copy(title: "Approve again", explicitWidth: nil)
        #expect(renamed.worksIn == [Self.terminal])
        #expect(renamed.title == "Approve again")
    }

    /// Input: a keystroke button, which is not a macro, built with a list in code. Expected: it saves without the
    /// key. Why: only a macro writes its list, so a file never holds a key that the reader would ignore.
    @Test("a list on an action that is not a macro is not written")
    func aListOnAKeystrokeIsNotWritten() throws {
        let item = BarItem(
            id: "enter", kind: .button(Self.keystroke), title: "Enter", worksIn: [Self.terminal])
        #expect(!(try encodeJSON(item)).contains("worksIn"))
    }
}
