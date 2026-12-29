import Testing

@testable import TouchbaraCore

/// The Functions rows of the default config with the function-key group shown on a 1200 point
/// bar: Displayed holds "Esc" and "F1" to "F12" in rows 0 to 12 and the pinned group switch row
/// in row 13, and Hidden starts with the three spacer entries. Input: the default config on the
/// function-key group at width 1200. Expected: 14 Displayed rows, the last of them pinned, and
/// Hidden entries from index 0 on. Why: every drop test needs the same lists, and a drop rule
/// reads the model it is handed, so the model comes from the real session as the other Functions
/// tests build it.
private func dropModel() throws -> FunctionsListModel {
    let session = try EditFixtures.session(
        ConfigDocument.defaults, layer: PrebuiltGroups.functionKeys.id, width: 1200)
    return FunctionsListModel(session: session)
}

/// What a drag carries between the two lists of the Functions tab: one row of one of them. A drag
/// leaves the tab as text on the pasteboard and comes back as one of these values, so that text is
/// the whole contract between the list a row is dragged from and the list it is dropped on.
@Suite("Functions drag payload")
struct FunctionsDragPayloadTests {
    /// The texts that are no payload: an empty text, both forms cut short, a Hidden index that is
    /// no non-negative whole number, a text with no colon, a prefix the rule does not know, and a
    /// Hidden text with a trailing space. Each of them fails the read on purpose, so a drag that
    /// lost its payload on the way drops nothing instead of guessing a row.
    static let malformedTexts: [String] = [
        "", "displayed:", "hidden:", "hidden:-1", "hidden:x",
        "hidden:1.5", "nothing", "other:3", "hidden:3 "
    ]

    /// Input: a Displayed payload for "F5" and a Hidden payload for entry 3. Expected: each
    /// writes the text of its form, "displayed:f5" and "hidden:3", and reading that text back gives
    /// the payload it was written from. Why: the drag and the drop meet on this text alone, so both
    /// directions have to agree, and the two forms are all the pasteboard carries.
    @Test("a payload writes the text the drop reads back")
    func payloadTextRoundTrip() {
        let displayed = FunctionsDragPayload.displayed(id: "f5")
        #expect(displayed.text == "displayed:f5")
        #expect(FunctionsDragPayload(text: displayed.text) == displayed)
        let hidden = FunctionsDragPayload.hidden(index: 3)
        #expect(hidden.text == "hidden:3")
        #expect(FunctionsDragPayload(text: hidden.text) == hidden)
    }

    /// Input: a Displayed payload whose id holds two colons, "a:b". Expected: the text
    /// "displayed:a:b", and reading it back gives the id "a:b" whole. Why: only the first colon
    /// separates the prefix from the id, so an id that holds a colon survives the round trip and the
    /// drop acts on the item the drag carried.
    @Test("an id that holds colons survives the text")
    func idWithColonsSurvives() {
        let payload = FunctionsDragPayload.displayed(id: "a:b")
        #expect(payload.text == "displayed:a:b")
        let parsed = FunctionsDragPayload(text: "displayed:a:b")
        #expect(parsed == FunctionsDragPayload.displayed(id: "a:b"))
    }

    /// Input: each text in `malformedTexts`. Expected: no payload. Why: the read refuses any text
    /// that is not exactly one of the two forms, an unknown prefix, a short form, a Hidden index
    /// that is no non-negative whole number and no colon included, so a drag whose text was mangled
    /// drops nothing.
    @Test(
        "a text that is not one of the two forms is no payload",
        arguments: FunctionsDragPayloadTests.malformedTexts)
    func malformedTextIsNoPayload(_ text: String) {
        #expect(FunctionsDragPayload(text: text) == nil, "'\(text)' is no payload")
    }
}

/// What a drop asks the draft to do: move a Displayed item to a place, show a Hidden entry at a
/// place, or hide a Displayed item. The drop rule answers here and nowhere else, so the view only
/// hands over the row the table reports and the draft only does the command it is given.
@Suite("Functions drop rule")
struct FunctionsDropRuleTests {
    /// Input: "F1" of row 1 dragged above row 5, the row of "F5". Expected: `.move(id: "f1", to:
    /// 4)`. Why: the row lifts out of the list first, so every row between the old and the new place
    /// takes one place back, and the target counts the places the other items leave.
    @Test("a Displayed row dropped below where it stands lands one place higher")
    func displayedDropBelowLiftsTheRowOut() throws {
        let model = try dropModel()
        #expect(model.displayed[1].id == "f1")
        let command = FunctionsDropRule.command(
            for: .displayed(id: "f1"), on: .displayed, row: 5, model: model)
        #expect(command == FunctionsDropCommand.move(id: "f1", to: 4))
    }

    /// Input: "F5" of row 5 dragged above row 1, the row above "F1". Expected: `.move(id: "f5", to:
    /// 1)`. Why: the row lifts out above its target, so the rows below the target move up and the
    /// target keeps its own place.
    @Test("a Displayed row dropped above where it stands keeps the row it is dropped on")
    func displayedDropAboveKeepsTheTarget() throws {
        let model = try dropModel()
        #expect(model.displayed[5].id == "f5")
        let command = FunctionsDropRule.command(
            for: .displayed(id: "f5"), on: .displayed, row: 1, model: model)
        #expect(command == FunctionsDropCommand.move(id: "f5", to: 1))
    }

    /// Input: "F1" of row 1 dropped above row 1 and above row 2, and "Esc" of row 0 dropped above
    /// row 0. Expected: nil for each. Why: row 1 is the row's own place, and above row 2 the row lifts
    /// out first so the target comes back to row 1; a drop that leaves the list as it was asks the
    /// draft for nothing.
    @Test("a Displayed row dropped on its own place does nothing")
    func displayedDropOnItsOwnPlaceDoesNothing() throws {
        let model = try dropModel()
        let onItsOwnRow = FunctionsDropRule.command(
            for: .displayed(id: "f1"), on: .displayed, row: 1, model: model)
        let aboveItsOwnRow = FunctionsDropRule.command(
            for: .displayed(id: "f1"), on: .displayed, row: 2, model: model)
        let firstRowOnTop = FunctionsDropRule.command(
            for: .displayed(id: "esc"), on: .displayed, row: 0, model: model)
        #expect(onItsOwnRow == nil)
        #expect(aboveItsOwnRow == nil)
        #expect(firstRowOnTop == nil)
    }

    /// Input: "Esc" of row 0 dropped on the pinned row 13, on row 14 and on row 99. Expected:
    /// `.move(id: "esc", to: 12)` for each. Why: the pinned group switch row is not an item and
    /// nothing may move onto it, so a drop at or past it lands after the 13 items, and the dragged row
    /// lifts out, which takes the target back to row 12, the place of the last item.
    @Test("a drop on the pinned row or past the end lands after the last item")
    func dropAtThePinnedRowLandsAfterTheLastItem() throws {
        let model = try dropModel()
        #expect(model.displayed.count == 14)
        #expect(model.displayed[13].isPinned == true)
        let onPinnedRow = FunctionsDropRule.command(
            for: .displayed(id: "esc"), on: .displayed, row: 13, model: model)
        let pastTheEnd = FunctionsDropRule.command(
            for: .displayed(id: "esc"), on: .displayed, row: 14, model: model)
        let farPastTheEnd = FunctionsDropRule.command(
            for: .displayed(id: "esc"), on: .displayed, row: 99, model: model)
        #expect(onPinnedRow == FunctionsDropCommand.move(id: "esc", to: 12))
        #expect(pastTheEnd == FunctionsDropCommand.move(id: "esc", to: 12))
        #expect(farPastTheEnd == FunctionsDropCommand.move(id: "esc", to: 12))
    }

    /// Input: "F12" of row 12, the last item, dropped on row 13, on row 14 and on row 99. Expected:
    /// nil for each. Why: all three rows land on the 13 items of the list, the dragged row lifts out,
    /// so the target comes back to row 12 where the item already stands, and a drop that changes
    /// nothing asks the draft for nothing.
    @Test("the last item dropped at or past the pinned row does nothing")
    func lastItemDroppedAtThePinnedRowDoesNothing() throws {
        let model = try dropModel()
        #expect(model.displayed[12].id == "f12")
        let onPinnedRow = FunctionsDropRule.command(
            for: .displayed(id: "f12"), on: .displayed, row: 13, model: model)
        let pastTheEnd = FunctionsDropRule.command(
            for: .displayed(id: "f12"), on: .displayed, row: 14, model: model)
        let farPastTheEnd = FunctionsDropRule.command(
            for: .displayed(id: "f12"), on: .displayed, row: 99, model: model)
        #expect(onPinnedRow == nil)
        #expect(pastTheEnd == nil)
        #expect(farPastTheEnd == nil)
    }

    /// Input: "F5" of row 5 dropped above row -1 and "Esc" of row 0 dropped above row -3. Expected:
    /// `.move(id: "f5", to: 0)` and nil. Why: a negative row is no row of the table, so it counts as
    /// the top of the list; the top moves "F5" to the front, while "Esc" already stands on row 0, so it
    /// lifts out and lands back on row 0, which changes nothing.
    @Test("a negative row counts as the top of the list")
    func negativeRowCountsAsTheTop() throws {
        let model = try dropModel()
        let negativeRow = FunctionsDropRule.command(
            for: .displayed(id: "f5"), on: .displayed, row: -1, model: model)
        let firstRowFromAbove = FunctionsDropRule.command(
            for: .displayed(id: "esc"), on: .displayed, row: -3, model: model)
        #expect(negativeRow == FunctionsDropCommand.move(id: "f5", to: 0))
        #expect(firstRowFromAbove == nil)
    }

    /// Input: Hidden entry 0, the plain spacer, dropped above row 3 of Displayed. Expected:
    /// `.show(inventoryIndex: 0, at: 3)`. Why: the entry is placed at the row the drop reports, above
    /// the row that stands there, and the draft puts it there and takes it out of the inventory.
    @Test("a Hidden entry dropped on Displayed is shown at that row")
    func hiddenDropOnDisplayedIsShownAtTheRow() throws {
        let model = try dropModel()
        #expect(model.hidden.first?.detail == "Always")
        let command = FunctionsDropRule.command(
            for: .hidden(index: 0), on: .displayed, row: 3, model: model)
        #expect(command == FunctionsDropCommand.show(inventoryIndex: 0, at: 3))
    }

    /// Input: Hidden entry 1 dropped on the pinned row 13 and on row 99. Expected:
    /// `.show(inventoryIndex: 1, at: 13)` for each. Why: no row stands under the pinned switch row, so
    /// a drop there or past the end of the list places the entry after the last of the 13 items,
    /// exactly as a Displayed drop there does.
    @Test("a Hidden entry dropped at or past the pinned row lands after the last item")
    func hiddenDropAtThePinnedRowLandsAfterTheLastItem() throws {
        let model = try dropModel()
        let onPinnedRow = FunctionsDropRule.command(
            for: .hidden(index: 1), on: .displayed, row: 13, model: model)
        let farPastTheEnd = FunctionsDropRule.command(
            for: .hidden(index: 1), on: .displayed, row: 99, model: model)
        #expect(onPinnedRow == FunctionsDropCommand.show(inventoryIndex: 1, at: 13))
        #expect(farPastTheEnd == FunctionsDropCommand.show(inventoryIndex: 1, at: 13))
    }

    /// Input: an index one past the last Hidden entry, an index two past it, and a negative index.
    /// Expected: nil for each. Why: none of them is an entry of the inventory, so the drop places
    /// nothing rather than the last entry or none by accident; a negative index cannot come from a
    /// text, but a stale one must not place anything either.
    @Test("a Hidden index the list does not hold shows nothing")
    func hiddenIndexTheListDoesNotHoldShowsNothing() throws {
        let model = try dropModel()
        let onePastTheEnd = FunctionsDropRule.command(
            for: .hidden(index: model.hidden.count), on: .displayed, row: 3, model: model)
        let twoPastTheEnd = FunctionsDropRule.command(
            for: .hidden(index: model.hidden.count + 1), on: .displayed, row: 3, model: model)
        let negativeIndex = FunctionsDropRule.command(
            for: .hidden(index: -1), on: .displayed, row: 3, model: model)
        #expect(onePastTheEnd == nil)
        #expect(twoPastTheEnd == nil)
        #expect(negativeIndex == nil)
    }

    /// Input: "F2" dropped on Hidden at row 0, at row 2 and at row 99. Expected: `.hide(id: "f2")`
    /// for each. Why: Hidden holds every entry the popup can offer and has no order to place it in, so
    /// the row of the drop says nothing and the command only takes the item out of the bar.
    @Test("a Displayed item dropped on Hidden is hidden, whatever the row")
    func displayedDropOnHiddenIsHidden() throws {
        let model = try dropModel()
        #expect(model.displayed[2].id == "f2")
        let onTopRow = FunctionsDropRule.command(
            for: .displayed(id: "f2"), on: .hidden, row: 0, model: model)
        let onSecondRow = FunctionsDropRule.command(
            for: .displayed(id: "f2"), on: .hidden, row: 2, model: model)
        let pastTheEnd = FunctionsDropRule.command(
            for: .displayed(id: "f2"), on: .hidden, row: 99, model: model)
        #expect(onTopRow == FunctionsDropCommand.hide(id: "f2"))
        #expect(onSecondRow == FunctionsDropCommand.hide(id: "f2"))
        #expect(pastTheEnd == FunctionsDropCommand.hide(id: "f2"))
    }

    /// Input: a payload carrying the id of the pinned group switch row, on Displayed and on Hidden.
    /// Expected: nil on each. Why: the switch row stands for no item, so it can neither move, be hidden
    /// nor be shown; a drag of it asks the draft for nothing.
    @Test("the pinned group switch row can be dragged nowhere")
    func pinnedRowCannotBeDragged() throws {
        let model = try dropModel()
        #expect(model.displayed[13].id == FunctionsRow.pinnedID)
        let payload = FunctionsDragPayload.displayed(id: FunctionsRow.pinnedID)
        let onDisplayed = FunctionsDropRule.command(for: payload, on: .displayed, row: 3, model: model)
        let onHidden = FunctionsDropRule.command(for: payload, on: .hidden, row: 3, model: model)
        #expect(onDisplayed == nil)
        #expect(onHidden == nil)
    }

    /// Input: a Displayed payload holding the id of a Hidden entry, "previous", and an id on no list
    /// at all, "missing", on both lists. Expected: nil for each. Why: the payload says which list the
    /// row comes from, so an id that list does not hold is no drag of it, and the drop refuses instead
    /// of hiding what is already hidden or moving a row that is not there.
    @Test("an id the list does not hold is no drag of that list")
    func idTheListDoesNotHoldIsNoDrag() throws {
        let model = try dropModel()
        #expect(model.displayed.allSatisfy { $0.id != "previous" })
        let hiddenEntryOnDisplayed = FunctionsDropRule.command(
            for: .displayed(id: "previous"), on: .displayed, row: 3, model: model)
        let unknownOnDisplayed = FunctionsDropRule.command(
            for: .displayed(id: "missing"), on: .displayed, row: 3, model: model)
        let hiddenEntryOnHidden = FunctionsDropRule.command(
            for: .displayed(id: "previous"), on: .hidden, row: 3, model: model)
        let unknownOnHidden = FunctionsDropRule.command(
            for: .displayed(id: "missing"), on: .hidden, row: 3, model: model)
        #expect(hiddenEntryOnDisplayed == nil)
        #expect(unknownOnDisplayed == nil)
        #expect(hiddenEntryOnHidden == nil)
        #expect(unknownOnHidden == nil)
    }

    /// Input: Hidden entry 0 dropped on Hidden at row 0, at row 2 and at row 99. Expected: nil for
    /// each. Why: Hidden has no order of its own to place an entry in, so a drop inside it does
    /// nothing at all.
    @Test("a drop inside Hidden does nothing")
    func dropInsideHiddenDoesNothing() throws {
        let model = try dropModel()
        let onTopRow = FunctionsDropRule.command(
            for: .hidden(index: 0), on: .hidden, row: 0, model: model)
        let onSecondRow = FunctionsDropRule.command(
            for: .hidden(index: 0), on: .hidden, row: 2, model: model)
        let pastTheEnd = FunctionsDropRule.command(
            for: .hidden(index: 0), on: .hidden, row: 99, model: model)
        #expect(onTopRow == nil)
        #expect(onSecondRow == nil)
        #expect(pastTheEnd == nil)
    }
}
