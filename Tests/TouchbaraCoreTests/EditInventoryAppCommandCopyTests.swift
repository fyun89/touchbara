import Testing

@testable import TouchbaraCore

/// The app command button of `item`, or nil for any other item. The tests compare buttons, not ids, since a copy can
/// hold any id.
private func appButton(_ item: BarItem) -> String? {
    if case .button(.appCommand(let button)) = item.kind {
        return button
    }
    return nil
}

/// Split Right as a group holds it: the app command of the preset `app.herdr.split-right`, under `id`, at `width`.
private func splitRight(id: String = "app.herdr.split-right", width: ItemWidth? = nil) -> BarItem {
    BarItem(id: id, kind: .button(.appCommand(button: "app.herdr.split-right")), width: width)
}

/// Next agent as a group holds it, so a test can show that another app command is still offered.
private func agents() -> BarItem {
    BarItem(id: "app.herdr.agents", kind: .button(.appCommand(button: "app.herdr.agents")))
}

@Suite("The edit popup offers one copy of each app command per group")
struct EditInventoryAppCommandCopyTests {
    /// The group that is shown, and the group that holds the other copy.
    private let shown = PrebuiltGroups.functionKeys.id
    private let other = PrebuiltGroups.mediaKeys.id

    @Test("a copy of an app command that another group holds at another width is not offered")
    func copyInAnotherGroupIsNotOffered() {
        // Input: the shown group holds Split Right at its preset width, and the media-keys group holds the same
        // button at 120 points. Expected: no offer is Split Right. Why: a second copy would share the preset id with
        // the first, so the two would collide on the bar.
        var config = ConfigDocument.defaults
        config.setItems([splitRight()], for: shown)
        config.setItems([splitRight(width: .fixed(120))], for: other)
        let buttons = EditInventory.offers(in: config, on: shown).compactMap(appButton)
        #expect(!buttons.contains("app.herdr.split-right"))
    }

    @Test("a copy in another group is not offered when the shown group holds the button under another id")
    func copyInAnotherGroupIsNotOfferedUnderAnotherID() {
        // Input: the shown group holds Split Right under the id "app.herdr.split-right-2", and the
        // media-keys group holds the same button at 120 points. Expected: no offer is Split Right.
        // Why: the rule counts a held button by the button, not the id, so a copy from another group
        // is not offered.
        var config = ConfigDocument.defaults
        config.setItems([splitRight(id: "app.herdr.split-right-2")], for: shown)
        config.setItems([splitRight(width: .fixed(120))], for: other)
        let buttons = EditInventory.offers(in: config, on: shown).compactMap(appButton)
        #expect(!buttons.contains("app.herdr.split-right"))
    }

    @Test("a tile of an app command the shown group holds is not offered, and the other tiles still are")
    func tileOfHeldButtonIsNotOffered() {
        // Input: the shown group holds Split Right, and the app in front offers the
        // tiles of Split Right and Next agent. Expected: the Next agent tile is offered
        // and the Split Right tile is not. Why: the tile of a held button would be a second copy.
        var config = ConfigDocument.defaults
        config.setItems([splitRight()], for: shown)
        let offers = EditInventory.offers(in: config, on: shown, appCommands: [splitRight(), agents()])
        let buttons = offers.compactMap(appButton)
        #expect(!buttons.contains("app.herdr.split-right"))
        #expect(buttons.contains("app.herdr.agents"))
    }

    @Test("a copy the shown group holds under another id is still counted as held")
    func heldButtonUnderAnotherIDIsNotOffered() {
        // Input: the shown group holds Split Right under the id "app.herdr.split-right-2", and the
        // app in front offers the tile of Split Right under its own id. Expected: no Split Right is
        // offered. Why: the rule is the button and not the id, so a hand-edited id cannot put a
        // second copy on the bar.
        var config = ConfigDocument.defaults
        config.setItems([splitRight(id: "app.herdr.split-right-2")], for: shown)
        let offers = EditInventory.offers(in: config, on: shown, appCommands: [splitRight()])
        #expect(!offers.compactMap(appButton).contains("app.herdr.split-right"))
    }

    @Test("a copy of an app command is offered once when the shown group does not hold that button")
    func copyIsOfferedWhenShownGroupLacksIt() {
        // Input: the media-keys group holds Split Right at 120 points, and the shown group holds no app command.
        // Expected: one Split Right is offered. Why: the rule takes away only a copy the shown group already holds, so
        // an app command that can still be placed is still offered.
        var config = ConfigDocument.defaults
        config.setItems([splitRight(width: .fixed(120))], for: other)
        let buttons = EditInventory.offers(in: config, on: shown).compactMap(appButton)
        #expect(buttons.filter { $0 == "app.herdr.split-right" }.count == 1)
    }
}
