import Foundation
import Testing

@testable import TouchbaraCore

/// What the Edit... button and the right-click entries say about the row a list has selected. The selected
/// row is read from the session, and the answer is Core's.
@Suite("Button row rule")
struct ButtonRowRuleTests {
    private static let safariURL = URL(fileURLWithPath: "/Applications/Safari.app")
    private static let musicURL = URL(string: "music://play")!

    /// A button the user built: an app file under its id, titled "Safari".
    private static func userButton() -> BarItem {
        BarItem(id: "button-safari", kind: .button(.openURL(safariURL)), title: "Safari", symbol: "macwindow")
    }

    /// A button a hand-edited file holds, with a custom URL scheme the builder does not make.
    private static func fileOnlyButton() -> BarItem {
        BarItem(id: "button-music", kind: .button(.openURL(musicURL)), title: "Music")
    }

    /// A button the user built that is held in Hidden, as an unused item.
    private static func hiddenButton() -> BarItem {
        BarItem(
            id: "button-github", kind: .button(.openURL(URL(string: "https://github.com")!)), title: "GitHub")
    }

    /// The session on the function keys: the user's button and a file-only button on the group, and the user's
    /// GitHub button in Hidden.
    private static func session() throws -> EditSession {
        let config = EditFixtures.config(
            functionKeys: [userButton(), fileOnlyButton()], unused: [hiddenButton()])
        return try EditFixtures.session(config, width: EditFixtures.fullFunctionKeysWidth)
    }

    /// Input: index 0 on Displayed, where the user's button is. Expected: that item. Why: the selected row is the item
    /// Edit... acts on.
    @Test("a Displayed row stands for the item at its index")
    func displayedRowStandsForItsItem() throws {
        let item = ButtonRowRule.selectedItem(in: .displayed, index: 0, session: try Self.session())
        #expect(item == Self.userButton())
    }

    /// Input: the pinned group switch row (the index past the items), no selection, and an index past the list.
    /// Expected:
    /// no item. Why: the switch is no item, so there is nothing for Edit... to change.
    @Test("the pinned switch row, no selection and an index past the list name no item")
    func noItemWithoutAnItemRow() throws {
        let session = try Self.session()
        #expect(
            ButtonRowRule.selectedItem(in: .displayed, index: session.items.count, session: session) == nil)
        #expect(ButtonRowRule.selectedItem(in: .displayed, index: nil, session: session) == nil)
        #expect(ButtonRowRule.selectedItem(in: .hidden, index: 99, session: session) == nil)
    }

    /// Input: the Hidden row of the GitHub button, found at its place in the inventory. Expected: that item. Why: a
    /// Hidden row stands for its inventory entry, as the Hidden list draws it.
    @Test("a Hidden row stands for the inventory entry at its index")
    func hiddenRowStandsForItsEntry() throws {
        let session = try Self.session()
        let index = try #require(session.inventory.firstIndex { $0.id == "button-github" })
        #expect(
            ButtonRowRule.selectedItem(in: .hidden, index: index, session: session)?.id == "button-github")
    }

    /// Input: the user's button, the tab not read-only. Expected: Edit... enabled, with the tooltip "Edit “Safari”",
    /// and
    /// the menu entries shown. Why: a user's button can be edited and says so by its title.
    @Test("a user's button enables Edit and shows the menu entries with its title")
    func userButtonCanBeEdited() {
        let answer = ButtonRowRule.answer(for: Self.userButton(), isReadOnly: false)
        #expect(answer == ButtonRowAnswer(canEdit: true, editTooltip: "Edit “Safari”", showsEntries: true))
    }

    /// Input: a built-in button, the first function key. Expected: Edit... disabled with the built-in words and no menu
    /// entries. Why: a built-in button cannot be changed.
    @Test("a built-in button disables Edit with the built-in words and shows no entries")
    func builtInButtonCannotBeEdited() throws {
        let builtIn = try #require(PrebuiltGroups.functionKeys.items.first)
        let answer = ButtonRowRule.answer(for: builtIn, isReadOnly: false)
        #expect(
            answer
                == ButtonRowAnswer(
                    canEdit: false, editTooltip: "Built-in buttons cannot be changed.", showsEntries: false))
    }

    /// Input: a button a hand-edited file holds with a custom URL scheme. Expected: Edit... disabled with the
    /// config.json
    /// words and no menu entries. Why: a file-only item is not editable and the tooltip says where it can be
    /// changed.
    @Test("a file-only button disables Edit and names config.json")
    func fileOnlyButtonNamesTheConfigFile() {
        let answer = ButtonRowRule.answer(for: Self.fileOnlyButton(), isReadOnly: false)
        #expect(
            answer
                == ButtonRowAnswer(
                    canEdit: false, editTooltip: "This button can only be changed in config.json.",
                    showsEntries: false))
    }

    /// Input: an app preset button, whose id starts with "app.". Expected: the built-in words and no menu entries.
    /// Why: a preset the app owns is built in, so it says it cannot be changed rather than naming the config file.
    @Test("an app preset button reads as built in")
    func appPresetReadsAsBuiltIn() {
        let preset = BarItem(id: "app.safari", kind: .button(.openURL(Self.safariURL)), title: "Safari")
        let answer = ButtonRowRule.answer(for: preset, isReadOnly: false)
        #expect(
            answer
                == ButtonRowAnswer(
                    canEdit: false, editTooltip: "Built-in buttons cannot be changed.", showsEntries: false))
    }

    /// Input: the user's button while Edit Bar holds the file or the config cannot be used (read-only). Expected:
    /// Edit...
    /// disabled with no tooltip and no menu entries. Why: Edit... is disabled with the lists and the menu
    /// has no entries then.
    @Test("a read-only tab disables Edit, names nothing and shows no entries")
    func readOnlyTabDisablesEdit() {
        let answer = ButtonRowRule.answer(for: Self.userButton(), isReadOnly: true)
        #expect(answer == ButtonRowAnswer(canEdit: false, editTooltip: nil, showsEntries: false))
    }

    /// Input: a built-in button while read-only. Expected: the built-in words still stand. Why: the reason a built-in
    /// cannot change does not depend on the lock.
    @Test("a built-in keeps its words while the tab is read-only")
    func builtInKeepsItsWordsWhenReadOnly() throws {
        let builtIn = try #require(PrebuiltGroups.functionKeys.items.first)
        let answer = ButtonRowRule.answer(for: builtIn, isReadOnly: true)
        #expect(answer.editTooltip == "Built-in buttons cannot be changed.")
        #expect(!answer.canEdit)
    }

    /// Input: no selected item. Expected: Edit... disabled with no tooltip and no entries. Why: Edit... needs a row.
    @Test("no selected row disables Edit with no tooltip")
    func noRowDisablesEdit() {
        #expect(
            ButtonRowRule.answer(for: nil, isReadOnly: false)
                == ButtonRowAnswer(canEdit: false, editTooltip: nil, showsEntries: false))
    }

    /// Input: a Run Script button that a config holds, not read-only. Expected: Edit... enabled with the button's title
    /// in its words, and the entries shown. Why: the Type pop-up lists Run Script, so the sheet can show the
    /// button and the builder may change it.
    @Test("a Run Script button opens in the sheet for editing")
    func runScriptButtonIsEditable() {
        let script = BarItem(
            id: "button-deploy", kind: .button(.runScript(path: "/Scripts/deploy.sh")), title: "deploy")
        let answer = ButtonRowRule.answer(for: script, isReadOnly: false)
        #expect(answer.canEdit)
        #expect(answer.editTooltip == ButtonSheetWords.editTooltip(title: "deploy"))
        #expect(answer.showsEntries)
    }
}
