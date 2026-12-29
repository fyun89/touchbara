import CoreGraphics
import Testing

@testable import TouchbaraCore

/// A switch button to `group`, 64 points wide as the old mode switch was. A switch is an ordinary item
/// of its group.
private func groupSwitch(_ group: GroupID, id: String = "mode-switch") -> BarItem {
    BarItem(id: id, kind: .button(.switchGroup(group)), width: .fixed(64))
}

@Suite("Moving and removing items in the edit session")
struct EditSessionMoveTests {
    @Test("removing an item takes it off the group and keeps the rest in order")
    func removeTakesItemOff() throws {
        // Input: a function-key group of two 100 point buttons "a" and "b" at 400 points; "b" is removed. Expected:
        // "a" is left. Why: a removal takes the item off and keeps the others in order.
        var session = try EditFixtures.session(
            EditFixtures.config(functionKeys: EditFixtures.twoButtonLayer()), width: 400)
        #expect(session.remove("b") == .applied)
        #expect(session.items.map(\.id) == ["a"])
    }

    @Test("removing or moving an id that is not on the shown group is refused")
    func unknownIDIsRefused() throws {
        // Input: a function-key group of two buttons at 400 points; "zzz" is removed and moved. Expected: both are
        // refused with unknownItem. Why: only an item on the shown group can be removed or moved.
        var session = try EditFixtures.session(
            EditFixtures.config(functionKeys: EditFixtures.twoButtonLayer()), width: 400)
        #expect(session.remove("zzz") == .refused(.unknownItem))
        #expect(session.move("zzz", to: 0) == .refused(.unknownItem))
    }

    @Test("an item can move to any place in the group")
    func movesToAnyPlace() throws {
        // Input: a function-key group of two 100 point buttons at 400 points; "a" is moved to index 1. Expected:
        // applied, and the order is b, a. Why: every place in the group is open, since the group switch is not an
        // item.
        var session = try EditFixtures.session(
            EditFixtures.config(functionKeys: EditFixtures.twoButtonLayer()), width: 400)
        #expect(session.move("a", to: 1) == .applied)
        #expect(session.items.map(\.id) == ["b", "a"])
    }

    @Test("a negative move index is refused, and the group does not change")
    func negativeMoveIndexIsRefused() throws {
        // Input: a function-key group of two 100 point buttons at 1200 points; "a" is moved to index -1. Expected:
        // refused with invalidIndex, and the items stay a, b. Why: an index before the first place is not a place the
        // item may go.
        var session = try EditFixtures.session(
            EditFixtures.config(functionKeys: EditFixtures.twoButtonLayer()), width: 1200)
        #expect(session.move("a", to: -1) == .refused(.invalidIndex))
        #expect(session.items.map(\.id) == ["a", "b"])
    }

    @Test("a move that would leave the moved item hidden is refused and the group does not change")
    func moveThatHidesItemIsRefused() throws {
        // Input: four 100 point buttons at 388 points. Two fit beside the 148 point group switch and the insets (100 +
        // 6 + 100 + 6 + 148 + 28 = 388), so c and d are dropped. Expected: moving "a" to index 2 would leave it
        // hidden, so the move is refused with barFull and the items do not change. Why: a move that leaves the moved
        // item hidden is refused.
        var session = try EditFixtures.session(
            EditFixtures.config(functionKeys: EditFixtures.fourButtonLayer()), width: 388)
        #expect(EditFixtures.droppedCount(EditFixtures.fourButtonLayer(), width: 388) == 2)
        #expect(session.move("a", to: 2) == .refused(.barFull))
        #expect(session.items.map(\.id) == ["a", "b", "c", "d"])
    }

    @Test("a move that hides a drawn item is refused, even when the hidden count stays the same")
    func moveThatHidesAnotherDrawnItemIsRefused() throws {
        // Input: three 64 point buttons a, b and c at 316 points. Two fit beside the 148 point group switch and the
        // insets (64 + 6 + 64 + 6 + 148 + 28 = 316), and three would need 386, so c is dropped. Expected: moving c to
        // the front draws c and a, so b is hidden; the move is refused with barFull and the items do not change. Why:
        // the count of hidden items stays at one, so only the ids show that a drawn item would be hidden.
        let layer = [
            EditFixtures.button("a", width: 64), EditFixtures.button("b", width: 64),
            EditFixtures.button("c", width: 64)
        ]
        var session = try EditFixtures.session(EditFixtures.config(functionKeys: layer), width: 316)
        #expect(EditFixtures.droppedCount(layer, width: 316) == 1)
        // Moving c to the front draws c and a. The count stays at one hidden item, but b is now hidden.
        #expect(session.move("c", to: 0) == .refused(.barFull))
        #expect(session.items.map(\.id) == ["a", "b", "c"])
    }

    @Test("a drop position counts only the items that are drawn")
    func dropPositionCountsOnlyDrawnItems() throws {
        // Input: four 100 point buttons at 388 points, so two are drawn. Expected: a drop at x 1000 lands after both
        // drawn items, at index 2. Why: the drop position counts drawn items only, so hidden items are never counted.
        let session = try EditFixtures.session(
            EditFixtures.config(functionKeys: EditFixtures.fourButtonLayer()), width: 388)
        #expect(session.dropIndex(atX: 1000) == 2)
    }

    @Test("drop positions follow the midpoints of the drawn items")
    func dropPositionsFollowMidpoints() throws {
        // Input: two 100 point buttons at 400 points, with midpoints at x 64 and x 170. Expected: drops at x 50, 100
        // and 300 land at indices 0, 1 and 2. Why: a drop lands after every drawn item whose midpoint is left of it.
        let session = try EditFixtures.session(
            EditFixtures.config(functionKeys: EditFixtures.twoButtonLayer()), width: 400)
        #expect(session.dropIndex(atX: 50) == 0)
        #expect(session.dropIndex(atX: 100) == 1)
        #expect(session.dropIndex(atX: 300) == 2)
    }

    @Test("a drop position can ignore the item being dragged")
    func dropPositionIgnoresDraggedItem() throws {
        // Input: four 100 point buttons at 388 points, two of them drawn; the drop at x 300 excludes "a". Expected:
        // index 1. Why: the dragged item is not counted, so only "b", whose midpoint is at x 170, is left of the drop.
        let session = try EditFixtures.session(
            EditFixtures.config(functionKeys: EditFixtures.fourButtonLayer()), width: 388)
        #expect(session.dropIndex(atX: 300, excluding: "a") == 1)
    }

    @Test("a drawn item dragged past the drawn items lands before the hidden ones")
    func draggedItemLandsBeforeHiddenItems() throws {
        // Input: four 100 point buttons at 388 points; "a" is dragged to the drop index for x 300, which is 1.
        // Expected: the move applies and the order is b, a, c, d. Why: moving a drawn item among the drawn ones hides
        // nothing.
        var session = try EditFixtures.session(
            EditFixtures.config(functionKeys: EditFixtures.fourButtonLayer()), width: 388)
        let index = session.dropIndex(atX: 300, excluding: "a")
        #expect(session.move("a", to: index) == .applied)
        #expect(session.items.map(\.id) == ["b", "a", "c", "d"])
    }

    @Test("removing an item works when the bar already drops items")
    func removeWorksOnFullBar() throws {
        // Input: four 100 point buttons at 328 points, where only one is drawn; "a" is removed. Expected: applied, and
        // the items are b, c, d. Why: a removal takes an item off the group and needs no room.
        var session = try EditFixtures.session(
            EditFixtures.config(functionKeys: EditFixtures.fourButtonLayer()), width: 328)
        #expect(session.remove("a") == .applied)
        #expect(session.items.map(\.id) == ["b", "c", "d"])
    }

    @Test("reordering works when the bar already drops items")
    func reorderWorksOnFullBar() throws {
        // Input: four 100 point buttons at 388 points, two of them drawn; "b" is moved to the front. Expected:
        // applied, and the items are b, a, c, d. Why: both drawn items stay drawn. At 328 points the same move would
        // hide "a" and be refused.
        var session = try EditFixtures.session(
            EditFixtures.config(functionKeys: EditFixtures.fourButtonLayer()), width: 388)
        #expect(session.move("b", to: 0) == .applied)
        #expect(session.items.map(\.id) == ["b", "a", "c", "d"])
    }

    @Test("reordering at the full function-key width is applied, since no item is dropped")
    func reorderAtFullWidth() throws {
        // Input: the prebuilt function-key row at 1034 points, the width it fills exactly (780 + 78 + 148 + 28).
        // Expected: no item is dropped, and "f12" moved to the front is applied. Why: the row fits, so a reorder that
        // hides nothing is applied.
        let width = EditFixtures.fullFunctionKeysWidth
        #expect(EditFixtures.droppedCount(PrebuiltGroups.functionKeys.items, width: width) == 0)
        var session = try EditFixtures.session(ConfigDocument.defaults, width: width)
        #expect(session.move("f12", to: 0) == .applied)
        #expect(session.items.first?.id == "f12")
    }

    @Test("a group switch in the middle of a group can be moved like any other item")
    func middleSwitchCanMove() throws {
        // Input: a group holding a, a switch "middle" to media keys, b and a switch "mode-switch" to media keys, on a
        // 600 point bar; "middle" is moved to index 2. Expected: applied, and the order is a, b, middle, mode-switch.
        // Why: a switch is an ordinary item, so it moves like the others.
        let layer = [
            EditFixtures.button("a"), groupSwitch(PrebuiltGroups.mediaKeys.id, id: "middle"),
            EditFixtures.button("b"), groupSwitch(PrebuiltGroups.mediaKeys.id)
        ]
        var session = try EditFixtures.session(EditFixtures.config(functionKeys: layer), width: 600)
        #expect(session.move("middle", to: 2) == .applied)
        #expect(session.items.map(\.id) == ["a", "b", "middle", "mode-switch"])
    }
}
