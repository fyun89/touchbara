import Testing

@testable import TouchbaraCore

/// The Functions drag of an app button row, the app buttons offered in the Hidden list. The payload carries the
/// button id ("appcommand:<button id>"), and a drop of it on Displayed shows that button at the drop row, the way a
/// Hidden entry is shown. A drop on Hidden asks for nothing, since Hidden has no place to put a row in.
@Suite("Functions drag payload for app buttons")
struct FunctionsDropAppCommandTests {
    /// Input: an app button payload for the button id "app.herdr.split-right". Expected: its text is
    /// "appcommand:app.herdr.split-right", and reading that text back gives the same payload. Why: the drag and the
    /// drop meet on the text alone, so the text has to carry the button id whole.
    @Test("an app button payload writes its prefix and id as the text and reads it back")
    func appCommandPayloadRoundTrip() {
        let payload = FunctionsDragPayload.appCommand(id: "app.herdr.split-right")
        #expect(payload.text == "appcommand:app.herdr.split-right")
        #expect(FunctionsDragPayload(text: payload.text) == payload)
    }

    /// Input: the texts "appcommand:" (no id after the prefix), "appcommand" (no colon) and
    /// "AppCommand:app.herdr.split-right" (a capital letter in the prefix). Expected: each reads as no payload. Why:
    /// an app button payload needs a value after its exact prefix, so a mangled text drops nothing instead of
    /// guessing a button.
    @Test(
        "a malformed app button text reads as no payload",
        arguments: ["appcommand:", "appcommand", "AppCommand:app.herdr.split-right"])
    func malformedAppCommandTextIsNoPayload(_ text: String) {
        #expect(FunctionsDragPayload(text: text) == nil, "'\(text)' is no payload")
    }

    /// Input: an app button payload whose button id holds a colon, "appcommand:app.x:split". Expected: the text
    /// reads back as the whole id, colon included. Why: only the colon after the prefix separates the prefix from
    /// its value, the same rule the other ids follow.
    @Test("an app button id with a colon in it stays whole")
    func colonsInTheButtonIDStayWhole() {
        let id = "app.x:split"
        #expect(FunctionsDragPayload(text: "appcommand:" + id) == .appCommand(id: id))
    }

    /// Input: an app button payload for "app.herdr.split-right" dropped on Displayed above row 5 of the default
    /// config, which holds 13 items and then the pinned group switch row. Expected: the show command for the id, at
    /// place 5. Why: a drop of an app button row on Displayed shows its button at the drop row, as a Hidden entry is
    /// shown.
    @Test("an app button row dropped on Displayed shows its button at the drop row")
    func appCommandDropOnDisplayedShowsAtTheDropRow() throws {
        let model = try appCommandDropModel()
        let payload = FunctionsDragPayload.appCommand(id: "app.herdr.split-right")
        #expect(model.displayed[13].id == FunctionsRow.pinnedID)
        #expect(
            FunctionsDropRule.command(for: payload, on: .displayed, row: 5, model: model)
                == .showAppCommand(id: "app.herdr.split-right", at: 5))
    }

    /// Input: the same payload dropped on the pinned group switch row, which is row 13, and on a row past the end,
    /// which is row 99. Expected: both show the button at place 13, after the last item. Why: the switch row takes no
    /// place of its own, so a drop on it or past the end lands after the last item.
    @Test("an app button row dropped on the switch row or past the end shows after the last item")
    func appCommandDropPastTheItemsShowsLast() throws {
        let model = try appCommandDropModel()
        let payload = FunctionsDragPayload.appCommand(id: "app.herdr.split-right")
        #expect(model.displayed[13].id == FunctionsRow.pinnedID)
        for row in [13, 99] {
            #expect(
                FunctionsDropRule.command(for: payload, on: .displayed, row: row, model: model)
                    == .showAppCommand(id: "app.herdr.split-right", at: 13))
        }
    }

    /// Input: the same payload dropped on Hidden, in the Functions model of the default config. Expected: no command.
    /// Why: Hidden holds every entry the popup offers and has no place to put a row in, so a drop on it asks for
    /// nothing.
    @Test("an app button row dropped on Hidden asks for no command")
    func appCommandDropOnHiddenAsksForNothing() throws {
        let model = try appCommandDropModel()
        let payload = FunctionsDragPayload.appCommand(id: "app.herdr.split-right")
        #expect(FunctionsDropRule.command(for: payload, on: .hidden, row: 0, model: model) == nil)
    }
}

/// The Show enablement of the Functions tab for an app button row of Hidden, which is no row of the model and is
/// named to the tab by its own flag, as an installed app is.
@Suite("Functions actions for a selected app button")
struct FunctionsActionsAppCommandTests {
    /// Input: the default config with no Displayed row selected, no Hidden row selected, and an app button row of
    /// Hidden selected (the app button flag set). Expected: Show is enabled and Hide stays off. Why: Show places an
    /// app button the way it places any entry the popup offers, and Hide needs a Displayed row.
    @Test("Show is enabled for a selected app button row of Hidden")
    func showIsEnabledForASelectedAppButton() throws {
        let model = try appCommandDropModel()
        let actions = FunctionsActions(
            model: model, displayedSelection: nil, hiddenSelection: nil, isDirty: false, isReadOnly: false,
            appCommandSelected: true)
        #expect(actions.canShow)
        #expect(actions.canHide == false)
    }

    /// Input: the default config with no row selected and the app button flag left at its default. Expected: Show
    /// stays off. Why: naming no app button must not enable Show, so the new flag changes nothing for a tab that
    /// selects no row.
    @Test("Show stays off when no row and no app button is selected")
    func showStaysOffWithoutASelection() throws {
        let model = try appCommandDropModel()
        let actions = FunctionsActions(
            model: model, displayedSelection: nil, hiddenSelection: nil, isDirty: false, isReadOnly: false)
        #expect(actions.canShow == false)
    }
}

/// The list model of the default config on the function-key group at 1200 points, as the other Functions tests
/// build it.
private func appCommandDropModel() throws -> FunctionsListModel {
    let session = try EditFixtures.session(ConfigDocument.defaults, width: 1200)
    return FunctionsListModel(session: session)
}
