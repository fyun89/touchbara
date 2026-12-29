import CoreGraphics
import Testing

@testable import TouchbaraCore

/// A group switch button to `group`, 64 points wide as the old mode switch was. A switch button is an
/// ordinary item of its group, but the bar never offers it as a place a tile may take.
private func switchButton(_ id: String, to group: GroupID = PrebuiltGroups.mediaKeys.id) -> BarItem {
    BarItem(id: id, kind: .button(.switchGroup(group)), width: .fixed(64))
}

/// Split Right as a group holds it: the app command of its preset, under `id`.
private func splitRight(_ id: String = "app.herdr.split-right") -> BarItem {
    BarItem(id: id, kind: .button(.appCommand(button: "app.herdr.split-right")))
}

/// Swapping a tile of the popup inventory with a drawn item of the edit session.
///
/// Every test here builds its config with `EditFixtures`, so every group is a plain prebuilt group of
/// the plain function-keys and media-keys pair, no session carries the tiles of an app in front
/// (`EditSession.appCommandOffers` is empty) and no session reserves the app switch. So no app copy is
/// involved in any test of this suite, and no separate test is needed for one.
///
/// The positions each test relies on come from the real `LayoutEngine` with the real `BarMargins` (gap 6,
/// edge inset 14), the 148 point group switch and no pin: the first item starts at x 14, and every next
/// item starts 6 points after the end of the one before.
@Suite("Swapping an item of the edit session")
struct EditSessionSwapTests {
    @Test("the place a tile takes is the drawn button whose place covers x")
    func targetIsTheButtonThatCoversX() throws {
        // Input: two 100 point buttons "a" and "b" at 388 points, where a covers 14..<114, b covers
        // 120..<220 and the group switch covers 226..<374. Expected: x 50 answers "a" and x 150 answers
        // "b", the first covered point 14 answers "a", and 114, the end of a, answers nil. Why: a place
        // covers x from its own x up to but not including its end, so a tile takes the place of the
        // button it lands on.
        let session = try EditFixtures.session(
            EditFixtures.config(functionKeys: EditFixtures.twoButtonLayer()), width: 388)
        #expect(session.swapTargetID(atX: 50) == "a")
        #expect(session.swapTargetID(atX: 150) == "b")
        #expect(session.swapTargetID(atX: 14) == "a")
        #expect(session.swapTargetID(atX: 114) == nil)
    }

    @Test("a place answers nil over a gap, at an edge, over the group switch and past the end")
    func targetIsNilWhereNoButtonIsDrawn() throws {
        // Input: two 100 point buttons "a" and "b" at 388 points, where the gap between them is
        // 114..<120 and the group switch covers 226..<374. Expected: x 117, x 0, x 300 and x 1000 all
        // answer nil. Why: a tile takes the place of a drawn button only, and neither a gap, nor an
        // edge, nor the group switch, nor the space past the bar is a drawn item of the group.
        let session = try EditFixtures.session(
            EditFixtures.config(functionKeys: EditFixtures.twoButtonLayer()), width: 388)
        #expect(session.swapTargetID(atX: 117) == nil)
        #expect(session.swapTargetID(atX: 0) == nil)
        #expect(session.swapTargetID(atX: 300) == nil)
        #expect(session.swapTargetID(atX: 1000) == nil)
    }

    @Test("a place answers nil over a spacer")
    func targetIsNilOverASpacer() throws {
        // Input: a, a 40 point spacer "s" and b at 434 points, where a covers 14..<114, s covers
        // 120..<160, b covers 166..<266 and the group switch covers 272..<420. Expected: x 140 over the
        // spacer answers nil. Why: a spacer is not a button, so a tile has no place to take there.
        let layer = [
            EditFixtures.button("a"), BarItem(id: "s", kind: .spacer, width: .fixed(40)),
            EditFixtures.button("b")
        ]
        let session = try EditFixtures.session(EditFixtures.config(functionKeys: layer), width: 434)
        #expect(session.swapTargetID(atX: 140) == nil)
    }

    @Test("a place answers nil over a group switch button")
    func targetIsNilOverASwitchButton() throws {
        // Input: a and a 64 point group switch button "sw" at 352 points, where a covers 14..<114 and
        // sw covers 120..<184. Expected: x 150 over the switch button answers nil. Why: a switch button
        // is an item, but the bar never offers it as a place a tile may take.
        let session = try EditFixtures.session(
            EditFixtures.config(functionKeys: [EditFixtures.button("a"), switchButton("sw")]),
            width: 352)
        #expect(session.swapTargetID(atX: 150) == nil)
    }

    @Test("a place answers nil for an item the bar drops")
    func targetIsNilForADroppedItem() throws {
        // Input: four 100 point buttons at 388 points, where the bar draws a and b beside the group
        // switch and drops c and d. Expected: no x of 0 up to 399 answers "c" or "d". Why: the bar
        // cannot draw a hidden item, so it has no place for a tile to take.
        let session = try EditFixtures.session(
            EditFixtures.config(functionKeys: EditFixtures.fourButtonLayer()), width: 388)
        let answers = stride(from: 0, to: 400, by: 1).map { session.swapTargetID(atX: CGFloat($0)) }
        #expect(!answers.contains("c"))
        #expect(!answers.contains("d"))
    }

    @Test("swapping a button takes its place, and the button it replaces is kept")
    func swapTakesThePlaceOfTheButton() throws {
        // Input: two 100 point buttons "a" and "b" at 388 points, a bar that is exactly full, and the
        // custom button "n" swapped for "a". Expected: applied, the items are "n" and "b" in the same
        // places, "a" is in `unused`, the media keys group is as it was, and the draft is dirty. Why: a
        // swap takes the place of a drawn button, and the button it replaces goes to the tile list by
        // the keep rule, since "a" is a custom item.
        var session = try EditFixtures.session(
            EditFixtures.config(functionKeys: EditFixtures.twoButtonLayer()), width: 388)
        #expect(session.swap("a", with: EditFixtures.button("n")) == .applied)
        #expect(session.items.map(\.id) == ["n", "b"])
        #expect(session.resultingConfig.unused.map(\.id) == ["a"])
        let mediaKeys = session.resultingConfig.items(for: PrebuiltGroups.mediaKeys.id)
        #expect(mediaKeys == PrebuiltGroups.mediaKeys.items)
        #expect(session.isDirty)
    }

    @Test("a swap keeps the index of the item it replaces")
    func swapKeepsTheIndex() throws {
        // Input: two 100 point buttons "a" and "b" at 388 points, and "n" swapped for "b". Expected:
        // applied, and the items are "a" and "n". Why: a swap takes the place of the item it replaces,
        // so the order of the group stays.
        var session = try EditFixtures.session(
            EditFixtures.config(functionKeys: EditFixtures.twoButtonLayer()), width: 388)
        #expect(session.swap("b", with: EditFixtures.button("n")) == .applied)
        #expect(session.items.map(\.id) == ["a", "n"])
    }

    @Test("the tile that takes a place leaves unused")
    func tileLeavesUnused() throws {
        // Input: a full bar of "a" and "b" with the 100 point button "n" in `unused`, and "n" swapped
        // for "a". Expected: applied, the items are "n" and "b", and `unused` holds "a" only. Why: the
        // tile is on the group now, so every copy of it leaves `unused`, and the button it replaced is
        // kept there by the keep rule.
        let config = EditFixtures.config(
            functionKeys: EditFixtures.twoButtonLayer(), unused: [EditFixtures.button("n")])
        var session = try EditFixtures.session(config, width: 388)
        #expect(session.swap("a", with: EditFixtures.button("n")) == .applied)
        #expect(session.items.map(\.id) == ["n", "b"])
        #expect(session.resultingConfig.unused.map(\.id) == ["a"])
    }

    @Test("a built-in that a swap replaces is not kept, since the inventory offers the built-ins")
    func swappedBuiltInIsNotKept() throws {
        // Input: the prebuilt function-key row at 1034 points, the width it fills exactly (780 + 78 +
        // 148 + 28), and the custom 60 point button "n" swapped for "f1". Expected: applied, "n" is on
        // the group at the place "f1" had, and "f1" is not in `unused`. Why: a built-in is never kept,
        // whatever its width, so the inventory offers it again and only the custom tile is new to the
        // draft.
        var session = try EditFixtures.session(
            EditFixtures.config(functionKeys: PrebuiltGroups.functionKeys.items),
            width: EditFixtures.fullFunctionKeysWidth)
        #expect(session.swap("f1", with: EditFixtures.button("n", width: 60)) == .applied)
        #expect(session.items.count == 13)
        #expect(session.items[1].id == "n")
        #expect(!session.resultingConfig.unused.contains { $0.id == "f1" })
    }

    @Test("a tile whose id the group already uses takes the next free suffix")
    func clashingIDTakesTheNextFreeSuffix() throws {
        // Input: two 100 point buttons "a" and "b" at 388 points, and another 100 point button "b"
        // swapped for "a". Expected: applied, and the items are "b-2" and "b". Why: an id the group
        // already uses gets the next free "-N" suffix, as an insert does.
        var session = try EditFixtures.session(
            EditFixtures.config(functionKeys: EditFixtures.twoButtonLayer()), width: 388)
        #expect(session.swap("a", with: EditFixtures.button("b")) == .applied)
        #expect(session.items.map(\.id) == ["b-2", "b"])
    }

    @Test("swapping an id the shown group does not hold is refused, and the draft does not change")
    func swapOfAnUnknownIDIsRefused() throws {
        // Input: two 100 point buttons "a" and "b" at 388 points, and a swap of "zzz" for the 100 point
        // button "n". Expected: refused with unknownItem, the items and the config as they were. Why:
        // only an item of the shown group can take a tile, and a refusal leaves the draft as it was.
        let config = EditFixtures.config(functionKeys: EditFixtures.twoButtonLayer())
        var session = try EditFixtures.session(config, width: 388)
        #expect(session.swap("zzz", with: EditFixtures.button("n")) == .refused(.unknownItem))
        #expect(session.items == EditFixtures.twoButtonLayer())
        #expect(session.resultingConfig == config)
        #expect(!session.isDirty)
    }

    @Test("a spacer and a group switch button are never a place a tile takes")
    func spacerAndSwitchButtonAreNoPlace() throws {
        // Input: a 434 point bar of "a", a 40 point spacer "s" and "b", and a 352 point bar of "a" and
        // a 64 point switch button "sw", each swapped for a 16 point button, a width small enough that
        // only the rule about the place can refuse. Expected: both refused with unknownItem, and both
        // drafts as they were. Why: neither a spacer nor a group switch button is a button the bar lets
        // a tile take its place.
        let spacerLayer = [
            EditFixtures.button("a"), BarItem(id: "s", kind: .spacer, width: .fixed(40)),
            EditFixtures.button("b")
        ]
        var spacerBar = try EditFixtures.session(
            EditFixtures.config(functionKeys: spacerLayer), width: 434)
        #expect(spacerBar.swap("s", with: EditFixtures.button("n", width: 16)) == .refused(.unknownItem))
        #expect(spacerBar.items == spacerLayer)
        #expect(!spacerBar.isDirty)

        var switchBar = try EditFixtures.session(
            EditFixtures.config(functionKeys: [EditFixtures.button("a"), switchButton("sw")]),
            width: 352)
        #expect(switchBar.swap("sw", with: EditFixtures.button("n", width: 16)) == .refused(.unknownItem))
        #expect(switchBar.items.map(\.id) == ["a", "sw"])
        #expect(!switchBar.isDirty)
    }

    @Test("a swap that would hide a drawn item, or that would not be drawn, is refused")
    func swapThatHidesAnItemIsRefused() throws {
        // Input: two 100 point buttons "a" and "b" at 388 points, a bar that is exactly full, and the
        // 300 point button "n". Expected: the swap of "a" for it would drop "b", and the swap of "b"
        // for it would drop both, so both are refused with barFull and both drafts stay as they were.
        // Why: a swap hides no item the bar draws now and leaves its own tile drawn, as an insert is
        // checked.
        var session = try EditFixtures.session(
            EditFixtures.config(functionKeys: EditFixtures.twoButtonLayer()), width: 388)
        let wide = EditFixtures.button("n", width: 300)
        #expect(session.swap("a", with: wide) == .refused(.barFull))
        #expect(session.items == EditFixtures.twoButtonLayer())
        #expect(session.swap("b", with: wide) == .refused(.barFull))
        #expect(session.items == EditFixtures.twoButtonLayer())
        #expect(!session.isDirty)
    }

    @Test("a wider swap that hides nothing is applied")
    func widerSwapThatHidesNothingIsApplied() throws {
        // Input: three 60 point buttons "a", "b" and "c" at 388 points, which the bar holds exactly
        // (180 + 18 + 148 + 28 = 374), and the 70 point button "n" swapped for "b". Expected: applied,
        // and the items are "a", "n" and "c". Why: the wider tile needs 384 points, which the bar has,
        // so it hides nothing.
        let layer = [
            EditFixtures.button("a", width: 60), EditFixtures.button("b", width: 60),
            EditFixtures.button("c", width: 60)
        ]
        #expect(EditFixtures.droppedCount(layer, width: 388) == 0)
        var session = try EditFixtures.session(EditFixtures.config(functionKeys: layer), width: 388)
        #expect(session.swap("b", with: EditFixtures.button("n", width: 70)) == .applied)
        #expect(session.items.map(\.id) == ["a", "n", "c"])
    }

    @Test("a tile whose app command another item of the group holds is refused")
    func appCommandAnotherItemHoldsIsRefused() throws {
        // Input: a function-key group holding the 100 point button "a" and Split Right, on a 1200 point
        // bar, and another Split Right under the id "app.herdr.split-right-2" swapped for "a".
        // Expected: refused with appCommandAlreadyPlaced, and the items as they were. Why: a group
        // keeps one copy of each app command, so a tile may not put a second copy of the button on the
        // group.
        var session = try EditFixtures.session(
            EditFixtures.config(functionKeys: [EditFixtures.button("a"), splitRight()]), width: 1200)
        let before = session.items
        let outcome = session.swap("a", with: splitRight("app.herdr.split-right-2"))
        #expect(outcome == .refused(.appCommandAlreadyPlaced))
        #expect(session.items == before)
        #expect(!session.isDirty)
    }

    @Test("swapping the item that holds an app command for another copy of it is applied")
    func swapOfTheItemThatHoldsTheCommandIsApplied() throws {
        // Input: a function-key group holding the 100 point button "a" and Split Right, on a 1200 point
        // bar, and Split Right under the id "x" swapped for "app.herdr.split-right". Expected: applied,
        // and the items are "a" and "x". Why: the item being replaced is not a second copy, so the
        // group holds one copy of the button.
        var session = try EditFixtures.session(
            EditFixtures.config(functionKeys: [EditFixtures.button("a"), splitRight()]), width: 1200)
        #expect(session.swap("app.herdr.split-right", with: splitRight("x")) == .applied)
        #expect(session.items.map(\.id) == ["a", "x"])
    }

    @Test("swapping a button for an identical copy of itself leaves the draft as it was")
    func swappingAButtonForAnIdenticalCopyLeavesTheDraftAsItWas() throws {
        // Input: a function-key group holding the 100 point buttons "a" and "b" on a 388 point bar, and
        // an identical button "a" swapped for "a". Expected: applied, the items are still "a" and "b", the
        // tile list is empty and the draft is not dirty. Why: the tile is the button it replaces, so nothing
        // leaves the group and no copy goes to the tile list.
        var session = try EditFixtures.session(
            EditFixtures.config(functionKeys: EditFixtures.twoButtonLayer()), width: 388)
        #expect(session.swap("a", with: EditFixtures.button("a")) == .applied)
        #expect(session.items.map(\.id) == ["a", "b"])
        #expect(session.resultingConfig.unused.isEmpty)
        #expect(!session.isDirty)
    }

    @Test("swapping an app command for an identical copy of itself leaves the draft as it was")
    func swappingAnAppCommandForAnIdenticalCopyLeavesTheDraftAsItWas() throws {
        // Input: a function-key group holding the 100 point button "a" and Split Right, on a 1200 point bar,
        // and Split Right under its own id swapped for itself. Expected: applied, the tile list is empty and
        // the draft is not dirty. Why: same as above, for an app command.
        var session = try EditFixtures.session(
            EditFixtures.config(functionKeys: [EditFixtures.button("a"), splitRight()]), width: 1200)
        #expect(session.swap("app.herdr.split-right", with: splitRight()) == .applied)
        #expect(session.items.map(\.id) == ["a", "app.herdr.split-right"])
        #expect(session.resultingConfig.unused.isEmpty)
        #expect(!session.isDirty)
    }
}
