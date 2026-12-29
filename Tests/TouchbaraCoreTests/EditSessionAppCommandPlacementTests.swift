import Testing

@testable import TouchbaraCore

/// The Herdr Split Right button as a group holds it: the kind of its preset, under `id`, with the width given.
private func splitRight(id: String = "app.herdr.split-right", width: ItemWidth? = nil) -> BarItem {
    BarItem(id: id, kind: .button(.appCommand(button: "app.herdr.split-right")), width: width)
}

/// The Herdr Agents button, another app command that a group may hold beside Split Right.
private func agents() -> BarItem {
    BarItem(id: "app.herdr.agents", kind: .button(.appCommand(button: "app.herdr.agents")))
}

@Suite("App command buttons in the edit session: one copy per group, and the preset width")
struct EditSessionAppCommandPlacementTests {
    @Test("a second copy of a button the group holds is refused, and the group does not change")
    func secondCopyIsRefused() throws {
        // Input: a function-key group of buttons a and b that also holds Split Right, and a second Split Right at 120
        // points inserted at index 0. Expected: refused with appCommandAlreadyPlaced, and the items are as they were.
        // Why: two copies would share their preset id on the bar, so a group keeps one copy.
        var session = try EditFixtures.session(
            EditFixtures.config(functionKeys: EditFixtures.twoButtonLayer() + [splitRight()]), width: 1200)
        let before = session.items
        #expect(session.insert(splitRight(width: .fixed(120)), at: 0) == .refused(.appCommandAlreadyPlaced))
        #expect(session.items == before)
    }

    @Test("a copy of a button the group holds under another id is refused too")
    func copyUnderAnotherIDIsRefused() throws {
        // Input: a function-key group that holds Split Right under the id "app.herdr.split-right-2", and a Split Right
        // under the preset id inserted at index 0. Expected: refused with appCommandAlreadyPlaced. Why: the rule is the
        // button, not the id, since both copies would draw the same preset on the bar.
        var session = try EditFixtures.session(
            EditFixtures.config(
                functionKeys: EditFixtures.twoButtonLayer() + [splitRight(id: "app.herdr.split-right-2")]),
            width: 1200)
        #expect(session.insert(splitRight(), at: 0) == .refused(.appCommandAlreadyPlaced))
    }

    @Test("a different app command is placed beside the one the group holds")
    func differentCommandIsPlaced() throws {
        // Input: a function-key group that holds Split Right, and the Agents button inserted at index 0.
        // Expected: applied, and the group holds both buttons. Why: only a second copy of the same button is refused.
        var session = try EditFixtures.session(
            EditFixtures.config(functionKeys: EditFixtures.twoButtonLayer() + [splitRight()]), width: 1200)
        #expect(session.insert(agents(), at: 0) == .applied)
        #expect(session.items.map(\.id).contains("app.herdr.agents"))
        #expect(session.items.map(\.id).contains("app.herdr.split-right"))
    }

    @Test("a button is placed when the shown group lacks it, even though another group holds it")
    func placedWhenShownGroupLacksIt() throws {
        // Input: a function-key group of buttons a and b, and Split Right in the media-keys group, with Split Right
        // inserted into the function-key group. Expected: applied. Why: the rule is one copy per group, so another
        // group's copy does not block the insert.
        var session = try EditFixtures.session(
            EditFixtures.config(functionKeys: EditFixtures.twoButtonLayer(), controls: [splitRight()]),
            width: 1200)
        #expect(session.insert(splitRight(width: .fixed(120)), at: 0) == .applied)
    }

    @Test("a move of a button the group holds is still applied, since a move adds no copy")
    func moveOfHeldButtonIsApplied() throws {
        // Input: a function-key group of buttons a and b that holds Split Right, which is moved to index 0.
        // Expected: applied, and Split Right is first. Why: the refusal is for a second copy, so the user can still
        // reorder the button already on the group.
        var session = try EditFixtures.session(
            EditFixtures.config(functionKeys: EditFixtures.twoButtonLayer() + [splitRight()]), width: 1200)
        #expect(session.move("app.herdr.split-right", to: 0) == .applied)
        #expect(session.items.first?.id == "app.herdr.split-right")
    }

    @Test("a resize of an app command button is applied, and the width it writes is the one asked for")
    func resizeOfAppCommandIsApplied() throws {
        // Input: a function-key group that holds Split Right with no width of its own, and a resize of it to 3 units.
        // Expected: applied, and Split Right holds 3 units (60 points) as its explicit width. Why: every button is
        // resizable, and the bar draws the width the config holds, so the written width is the one shown.
        var session = try EditFixtures.session(
            EditFixtures.config(functionKeys: EditFixtures.twoButtonLayer() + [splitRight()]), width: 1200)
        #expect(session.resize("app.herdr.split-right", units: 3) == .applied)
        let resized = try #require(session.items.first { $0.id == "app.herdr.split-right" })
        #expect(resized.explicitWidth == ItemWidth.fixed(WidthUnits.width(units: 3)))
    }

    @Test("an app command button whose preset is not known takes a resize, since the bar draws its own width")
    func unknownPresetButtonIsResized() throws {
        // Input: an app command button for an id no preset holds, at 90 points, and a resize of it to Auto (nil).
        // Expected: applied, and the button has no explicit width. Why: the bar draws such a button at its own width,
        // so a resize shows; the refusal is only for a button whose preset sets its width.
        let unknown = BarItem(
            id: "app.herdr.no-such", kind: .button(.appCommand(button: "app.herdr.no-such")),
            width: .fixed(90))
        var session = try EditFixtures.session(
            EditFixtures.config(functionKeys: EditFixtures.twoButtonLayer() + [unknown]), width: 1200)
        #expect(session.resize("app.herdr.no-such", units: nil) == .applied)
        let resized = try #require(session.items.first { $0.id == "app.herdr.no-such" })
        #expect(resized.explicitWidth == nil)
    }

    @Test("a resize of an id the group does not hold is still unknown, not kept-width")
    func resizeOfMissingIDIsUnknown() throws {
        // Input: a function-key group of buttons a and b, and a resize of Split Right, which the group does not hold.
        // Expected: refused with unknownItem. Why: the missing id is the first reason, so the note names the fault.
        var session = try EditFixtures.session(
            EditFixtures.config(functionKeys: EditFixtures.twoButtonLayer()), width: 1200)
        #expect(session.resize("app.herdr.split-right", units: 3) == .refused(.unknownItem))
    }
}
