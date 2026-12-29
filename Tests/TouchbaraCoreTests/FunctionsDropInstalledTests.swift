import Testing

@testable import TouchbaraCore

/// The Functions drag of an installed app row. The payload carries the row id
/// ("installed:<bundle id or path>"). A drop of the row on Displayed shows its app at the drop row, and a
/// drop on Hidden asks for nothing.
@Suite("Functions drag payload for installed apps")
struct FunctionsDropInstalledTests {
    /// Input: an installed payload for the row id "installed:com.google.Chrome". Expected: its text is that row id
    /// itself, and reading the text back gives the same payload. Why: the drag and the drop meet on the text alone,
    /// and the text of an installed row is its row id, which is how the Hidden list finds the row again.
    @Test("an installed payload writes its row id as the text and reads it back")
    func installedPayloadRoundTrip() {
        let payload = FunctionsDragPayload.installed(id: "installed:com.google.Chrome")
        #expect(payload.text == "installed:com.google.Chrome")
        #expect(FunctionsDragPayload(text: payload.text) == payload)
    }

    /// Input: an installed payload whose path holds a colon, "installed:/Users/me/My: Apps/Tool.app". Expected:
    /// the text reads back as the whole id, colon included. Why: only the colon after the prefix separates it from
    /// its value, the same rule the displayed ids follow.
    @Test("a path with a colon in it stays whole")
    func colonsInTheIDStayWhole() {
        let id = "installed:/Users/me/My: Apps/Tool.app"
        #expect(FunctionsDragPayload(text: id) == .installed(id: id))
    }

    /// Input: the texts "installed:" (no id after the prefix), "installed" (no colon) and "Installed:com.x" (a capital
    /// I). Expected: each reads as no payload. Why: an installed row needs a value after its exact prefix, so a
    /// mangled drag drops nothing instead of guessing a row.
    @Test("an installed text with no id after the prefix is no payload")
    func emptyInstalledIDIsNoPayload() {
        for text in ["installed:", "installed", "Installed:com.x"] {
            #expect(FunctionsDragPayload(text: text) == nil)
        }
    }

    /// Input: the displayed text "displayed:installed:x", a displayed row whose item id starts with "installed:".
    /// Expected: it reads as a displayed payload with that id. Why: the displayed prefix is read first, so an item id
    /// that starts with the installed prefix stays a displayed row.
    @Test("a displayed item whose id starts with the installed prefix stays displayed")
    func displayedIDWithInstalledPrefixStaysDisplayed() {
        #expect(FunctionsDragPayload(text: "displayed:installed:x") == .displayed(id: "installed:x"))
    }

    /// Input: an installed payload dropped on the Hidden list, in the Functions model of the default config.
    /// Expected: no command. Why: Hidden holds every entry the popup offers and has no place to put a row in,
    /// so a drop on it asks for nothing, as a drop of a Hidden row does.
    @Test("an installed row dropped on Hidden asks for no command")
    func installedDropOnHiddenAsksForNothing() throws {
        let model = try installedDropModel()
        let payload = FunctionsDragPayload.installed(id: "installed:com.google.Chrome")
        #expect(FunctionsDropRule.command(for: payload, on: .hidden, row: 0, model: model) == nil)
    }

    /// Input: an installed payload dropped on Displayed above row 5 of the default config, which holds 13 items
    /// and then the pinned group switch row. Expected: the show command for the row id, at place 5. Why: a drop of
    /// an installed row on Displayed shows its app at the drop row, as Show places a Hidden entry.
    @Test("an installed row dropped on Displayed shows its app at the drop row")
    func installedDropOnDisplayedShowsAtTheDropRow() throws {
        let model = try installedDropModel()
        let payload = FunctionsDragPayload.installed(id: "installed:com.google.Chrome")
        #expect(model.displayed[13].id == FunctionsRow.pinnedID)
        #expect(
            FunctionsDropRule.command(for: payload, on: .displayed, row: 5, model: model)
                == .showInstalled(id: "installed:com.google.Chrome", at: 5))
    }

    /// Input: the same payload dropped on the pinned group switch row, which is row 13, and on a row past the end,
    /// which is row 99. Expected: both show the app at place 13, after the last item. Why: the switch row takes no
    /// place of its own, so a drop on it or past the end lands after the last item, as other drops on Displayed do.
    @Test("an installed row dropped on the switch row or past the end shows after the last item")
    func installedDropPastTheItemsShowsLast() throws {
        let model = try installedDropModel()
        let payload = FunctionsDragPayload.installed(id: "installed:com.google.Chrome")
        #expect(model.displayed[13].id == FunctionsRow.pinnedID)
        for row in [13, 99] {
            #expect(
                FunctionsDropRule.command(for: payload, on: .displayed, row: row, model: model)
                    == .showInstalled(id: "installed:com.google.Chrome", at: 13))
        }
    }
}

/// The list model of the default config on the function-key group at 1200 points, as the other Functions tests
/// build it.
private func installedDropModel() throws -> FunctionsListModel {
    let session = try EditFixtures.session(ConfigDocument.defaults, width: 1200)
    return FunctionsListModel(session: session)
}
