import Foundation
import Testing

@testable import TouchbaraCore

/// The table of app commands: the fixed Herdr command each of its five command buttons runs, the tool that runs it
/// and the pins that tool must match. Touchbara owns every field, so no config file can add or change a command.
@Suite("App command table")
struct AppCommandTableTests {
    /// The five Herdr buttons that run a command, in bar order.
    private static let herdrCommandIDs = [
        "app.herdr.agents", "app.herdr.tabs", "app.herdr.sidebar", "app.herdr.split-right",
        "app.herdr.split-down"
    ]

    /// Input: the rows of the table, and the key-pressing buttons of the Herdr preset. Expected: the rows name the
    /// five Herdr buttons that press a key, in bar order, and those are the only key-pressing buttons of the preset.
    /// Why: a row belongs to a preset button, so the table and the preset must agree on which buttons run a command.
    @Test("the table has one row for each Herdr button that presses a key, in bar order")
    func rowsMatchTheHerdrKeyButtons() {
        #expect(AppCommandTable.rows.map(\.buttonID) == Self.herdrCommandIDs)
        let herdr = AppPresets.all.first { $0.bundleID == "dev.herdr.app" }
        let keyButtonIDs = herdr?.buttons.compactMap { entry -> String? in
            guard case .button(.keystroke) = entry.item.kind else { return nil }
            return entry.item.id
        }
        #expect(keyButtonIDs == Self.herdrCommandIDs)
    }

    /// Input: the rows of the table. Expected: no row for Approve, Disapprove or Elaborate. Why: those three buttons
    /// type a word and run no command, so Herdr's words never reach the tool.
    @Test("the three Herdr words have no command row")
    func wordButtonsHaveNoRow() {
        let ids = AppCommandTable.rows.map(\.buttonID)
        for word in ["approve", "disapprove", "elaborate"] {
            #expect(!ids.contains("app.herdr.\(word)"), "the \(word) word must not have a command row")
        }
    }

    /// Input: the rows of the table. Expected: the fixed argument lists "do agent.next", "do tab.next",
    /// "do layout.toggle:sidebar", "do pane.split:right" and "do pane.split:down", in row order. Why: these are the
    /// commands Herdr documents for the five buttons, and a press passes exactly these words to the tool.
    @Test("each row passes its documented Herdr command as a fixed argument list")
    func argumentListsAreTheDocumentedCommands() {
        #expect(
            AppCommandTable.rows.map(\.arguments) == [
                ["do", "agent.next"], ["do", "tab.next"], ["do", "layout.toggle:sidebar"],
                ["do", "pane.split:right"], ["do", "pane.split:down"]
            ])
    }

    /// Input: the rows of the table. Expected: every row goes to Herdr's bundle id, through the tool at
    /// ~/.local/bin/herdr-app, and pins that tool's signing identifier dev.herdr.app and its team 2W9652Q7QR.
    /// Why: the tool must be the one Herdr ships, so a copy of another program with the same name is refused.
    @Test("every row goes to Herdr through its own tool, pinned by identifier and team")
    func everyRowPinsHerdrsTool() {
        for row in AppCommandTable.rows {
            #expect(row.bundleID == "dev.herdr.app")
            #expect(row.toolPath == "~/.local/bin/herdr-app")
            #expect(row.signingIdentifier == "dev.herdr.app")
            #expect(row.teamIdentifier == "2W9652Q7QR")
        }
    }

    /// Input: the rows of the table. Expected: the key Herdr ships for each command, in row order: cmd-] for the next
    /// agent, ctrl-tab for the next tab, cmd-b for the sidebar, cmd-d for a split side by side and cmd-shift-d for a
    /// split top and bottom. Why: a user's Herdr keys file is read by these names, so each must match Herdr's own.
    @Test("each row names the key Herdr ships for its command")
    func rowsNameTheShippedKeys() {
        let keys = AppCommandTable.rows.map(\.shippedKey)
        #expect(keys == ["cmd-]", "ctrl-tab", "cmd-b", "cmd-d", "cmd-shift-d"])
    }

    /// Input: the rows as the table ships them. Expected: none is offered. Why: a row goes on the bar only after its
    /// live checks pass with Herdr running, so a build that has not been checked shows no Herdr command button.
    @Test("no row is offered before the live checks pass")
    func noRowIsOfferedYet() {
        #expect(AppCommandTable.rows.allSatisfy { !$0.offered })
    }

    /// Input: the id app.herdr.split-right. Expected: the press button of that id, with the help "Split side by side",
    /// and the preset that holds it is Herdr. Why: a reference to a button finds its words through this lookup, so it
    /// must find the right button in the right app.
    @Test("a button id finds its button and the preset that holds it")
    func lookupFindsTheButtonAndItsPreset() {
        #expect(AppPresets.button(id: "app.herdr.split-right")?.help == "Split side by side")
        #expect(AppPresets.preset(holdingButton: "app.herdr.split-right")?.name == "Herdr")
    }

    /// Input: the ids app.chrome.back and app.herdr.approve (buttons of two kinds), then app.herdr.gap1 (a spacer),
    /// app.herdr.missing (no preset holds it), "" (empty) and "Split Right" (a title, not an id). Expected: the first
    /// two are found and the other four give nil. Why: a spacer takes no press, an unknown or empty id names no button,
    /// and a title is not an id.
    @Test("the lookup finds buttons only, and gives nil for spacers, unknown, empty and titled text")
    func lookupRefusesSpacersAndUnknownIDs() {
        #expect(AppPresets.button(id: "app.chrome.back") != nil)
        #expect(AppPresets.button(id: "app.herdr.approve") != nil)
        for text in ["app.herdr.gap1", "app.herdr.missing", "", "Split Right"] {
            #expect(AppPresets.button(id: text) == nil, "'\(text)' names no button")
            #expect(AppPresets.preset(holdingButton: text) == nil, "'\(text)' is held by no preset")
        }
    }
}
