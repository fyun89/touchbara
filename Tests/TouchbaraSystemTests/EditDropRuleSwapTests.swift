import CoreGraphics
import Testing
import TouchbaraCore

@testable import TouchbaraSystem

/// A 100 point button, the width the full bar tests use, pressing key code 0.
private func button(_ id: String, width: CGFloat = 100) -> BarItem {
    BarItem(id: id, kind: .button(.keystroke(keyCode: 0, modifiers: [])), width: .fixed(width))
}

/// A spacer of `width` points under the id `id`.
private func spacer(_ id: String, width: CGFloat) -> BarItem {
    BarItem(id: id, kind: .spacer, width: .fixed(width))
}

/// A 64 point group switch button to media keys, as the old mode switch was. A switch button is an item
/// of its group, but the bar never offers it as a place a tile may take.
private func switchButton(_ id: String) -> BarItem {
    BarItem(id: id, kind: .button(.switchGroup(PrebuiltGroups.mediaKeys.id)), width: .fixed(64))
}

/// Split Right as a group holds it: the app command of its preset, under `id`.
private func splitRight(_ id: String) -> BarItem {
    BarItem(id: id, kind: .button(.appCommand(button: "app.herdr.split-right")))
}

/// Where a drop of a popup tile lands on a bar that has no room for it. The positions come from the
/// real `LayoutEngine` with the real `BarMargins` (gap 6, edge inset 14): with two groups the bar draws
/// the 148 point group switch after the items, the first item starts at x 14, and every next item
/// starts 6 points after the end of the one before. So two 100 point buttons on a 388 point bar fill it
/// exactly (100 + 6 + 100 + 6 + 148 + 28), and a third does not fit.
@Suite("Edit drop rule: swapping on a full bar")
struct EditDropRuleSwapTests {
    /// A function-keys group of `items` beside the media-keys group, with `unused`, on a bar of `width`
    /// points. The function-keys group is the shown one, and the two groups make the bar draw the group
    /// switch.
    private func session(items: [BarItem], unused: [BarItem] = [], width: CGFloat) throws -> EditSession {
        let functionKeys = BarGroup(
            id: PrebuiltGroups.functionKeys.id, name: PrebuiltGroups.functionKeys.name, items: items)
        let config = ConfigDocument(
            barHeight: 30, groups: [functionKeys, PrebuiltGroups.mediaKeys], unused: unused)
        return try #require(EditSession(config: config, layer: functionKeys.id, barWidth: width))
    }

    /// The session a swap made, or nil for any other result.
    private func swappedSession(_ result: EditDropResult) -> EditSession? {
        switch result {
        case .swapped(let landed, _):
            return landed
        case .placed, .refused:
            return nil
        }
    }

    /// The id of the button a swap replaced, or nil for any other result.
    private func swapTarget(_ result: EditDropResult) -> String? {
        switch result {
        case .swapped(_, let target):
            return target
        case .placed, .refused:
            return nil
        }
    }

    /// The session a placed insert made, or nil for any other result.
    private func placedSession(_ result: EditDropResult) -> EditSession? {
        switch result {
        case .placed(let landed):
            return landed
        case .swapped, .refused:
            return nil
        }
    }

    /// The reason a drop was refused, or nil for any result that landed.
    private func refusal(_ result: EditDropResult) -> EditRefusal? {
        switch result {
        case .refused(let reason):
            return reason
        case .placed, .swapped:
            return nil
        }
    }

    @Test("a drop inside a button of a full bar takes that button's place")
    func dropInsideTheFirstButtonSwaps() throws {
        // Input: the full 388 point bar of the 100 point buttons "a" and "b", "n" in the inventory, and
        // a drop at x 50 inside "a". Expected: a swap with the target "a", the items "n" and "b", and
        // "a" kept in unused. Why: the insert does not fit, so the tile takes the place of the button
        // it lands on and that button goes to the tile list by the keep rule.
        let start = try session(items: [button("a"), button("b")], unused: [button("n")], width: 388)
        let entry = try #require(start.inventory.firstIndex { $0.id == "n" })
        let result = EditDropRule.insert(inventoryEntry: entry, in: start, toX: 50)
        let landed = try #require(swappedSession(result))
        #expect(swapTarget(result) == "a")
        #expect(landed.items.map(\.id) == ["n", "b"])
        #expect(landed.resultingConfig.unused.map(\.id) == ["a"])
    }

    @Test("a drop inside the second button of a full bar takes that button's place")
    func dropInsideTheSecondButtonSwaps() throws {
        // Input: the full 388 point bar of "a" and "b", "n" in the inventory, and a drop at x 150
        // inside "b". Expected: a swap with the target "b", and the items "a" and "n". Why: a swap
        // takes the place of the button it lands on, so the order of the group stays.
        let start = try session(items: [button("a"), button("b")], unused: [button("n")], width: 388)
        let entry = try #require(start.inventory.firstIndex { $0.id == "n" })
        let result = EditDropRule.insert(inventoryEntry: entry, in: start, toX: 150)
        let landed = try #require(swappedSession(result))
        #expect(swapTarget(result) == "b")
        #expect(landed.items.map(\.id) == ["a", "n"])
    }

    @Test("a drop in the gap or at the edge of a full bar is still refused as a full bar")
    func dropAtAGapOrAtAnEdgeIsRefused() throws {
        // Input: the full 388 point bar of "a" and "b", a drop at x 117 in the gap between them, and a
        // drop at x 0 on the left edge. Expected: both refused with barFull. Why: no drawn button
        // covers those points, so there is no place a tile can take, and the refusal of the insert
        // stays.
        let start = try session(items: [button("a"), button("b")], unused: [button("n")], width: 388)
        let entry = try #require(start.inventory.firstIndex { $0.id == "n" })
        let inGap = EditDropRule.insert(inventoryEntry: entry, in: start, toX: 117)
        let atEdge = EditDropRule.insert(inventoryEntry: entry, in: start, toX: 0)
        #expect(refusal(inGap) == .barFull)
        #expect(swapTarget(inGap) == nil)
        #expect(refusal(atEdge) == .barFull)
        #expect(swapTarget(atEdge) == nil)
    }

    @Test("an insert that fits is placed, even where a button is drawn")
    func insertThatFitsIsPlaced() throws {
        // Input: the 100 point buttons "a" and "b" on a 1000 point bar, "n" in the inventory, and a
        // drop at x 50 inside "a". Expected: the result is placed, with the items "n", "a" and "b", and
        // no swap. Why: an insert that fits still inserts, so a swap is only for a bar that has no room
        // for it.
        let start = try session(items: [button("a"), button("b")], unused: [button("n")], width: 1000)
        let entry = try #require(start.inventory.firstIndex { $0.id == "n" })
        let result = EditDropRule.insert(inventoryEntry: entry, in: start, toX: 50)
        #expect(swapTarget(result) == nil)
        let landed = try #require(placedSession(result))
        #expect(landed.items.map(\.id) == ["n", "a", "b"])
    }

    @Test("a swap that would hide an item is refused as a full bar")
    func swapThatWouldHideAnItemIsRefused() throws {
        // Input: the full 388 point bar of "a" and "b", the 300 point button "n" in the inventory, and
        // a drop at x 50 inside "a". Expected: refused with barFull, and no swap. Why: the tile would
        // take the place of "a" and drop "b" beside it, so a swap that hides an item is refused and the
        // refusal of the insert stays.
        let start = try session(
            items: [button("a"), button("b")], unused: [button("n", width: 300)], width: 388)
        let entry = try #require(start.inventory.firstIndex { $0.id == "n" })
        let result = EditDropRule.insert(inventoryEntry: entry, in: start, toX: 50)
        #expect(refusal(result) == .barFull)
        #expect(swapTarget(result) == nil)
    }

    @Test("a drop over a spacer of a full bar is refused as a full bar")
    func dropOverASpacerIsRefused() throws {
        // Input: a 434 point bar of "a", a 40 point spacer "s" and "b", which has no room for one more
        // 100 point button, "n" in the inventory, and a drop at x 140 over the spacer. Expected:
        // refused with barFull. Why: a spacer is not a button, so the tile has no place to take there.
        let start = try session(
            items: [button("a"), spacer("s", width: 40), button("b")], unused: [button("n")], width: 434)
        let entry = try #require(start.inventory.firstIndex { $0.id == "n" })
        let result = EditDropRule.insert(inventoryEntry: entry, in: start, toX: 140)
        #expect(refusal(result) == .barFull)
        #expect(swapTarget(result) == nil)
    }

    @Test("a drop over a group switch button of a full bar is refused as a full bar")
    func dropOverASwitchButtonIsRefused() throws {
        // Input: a 352 point bar of "a" and a 64 point group switch button "sw", which has no room for
        // one more 100 point button, "n" in the inventory, and a drop at x 150 over the switch button.
        // Expected: refused with barFull. Why: a switch button is an item, but the bar never offers it
        // as a place a tile may take.
        let start = try session(
            items: [button("a"), switchButton("sw")], unused: [button("n")], width: 352)
        let entry = try #require(start.inventory.firstIndex { $0.id == "n" })
        let result = EditDropRule.insert(inventoryEntry: entry, in: start, toX: 150)
        #expect(refusal(result) == .barFull)
        #expect(swapTarget(result) == nil)
    }

    @Test("an app command button the group does not hold takes the place of the button it lands on")
    func appCommandButtonSwapsOnAFullBar() throws {
        // Input: the full 388 point bar of "a" and "b", and the Split Right tile in the inventory,
        // which the group does not hold yet, dropped at x 50 inside "a". Expected: a swap with the
        // target "a", the items the app command button and "b", and "a" kept in unused. Why: the insert
        // is refused as full, so the tile takes the place of the button it lands on. The popup offers
        // no second copy of a button a group already holds, so a copy of a held button cannot be
        // dropped on a bar at all.
        let start = try session(
            items: [button("a"), button("b")], unused: [splitRight("app.herdr.split-right")], width: 388)
        let entry = try #require(start.inventory.firstIndex { $0.id == "app.herdr.split-right" })
        let result = EditDropRule.insert(inventoryEntry: entry, in: start, toX: 50)
        let landed = try #require(swappedSession(result))
        #expect(swapTarget(result) == "a")
        #expect(landed.items.map(\.id) == ["app.herdr.split-right", "b"])
        #expect(landed.resultingConfig.unused.map(\.id) == ["a"])
    }

    @Test("a refusal that is not a full bar stays a refusal, so the rule does not swap")
    func anotherRefusalIsKept() throws {
        // Input: the full 388 point bar of "a" and "b", and an inventory entry index the inventory does
        // not hold, dropped at x 50 inside "a". Expected: refused with invalidIndex, and no swap. Why:
        // only a refusal of a full bar opens the place of a button, so any other refusal stays the
        // reason of the drop.
        let start = try session(items: [button("a"), button("b")], unused: [button("n")], width: 388)
        let result = EditDropRule.insert(inventoryEntry: 99, in: start, toX: 50)
        #expect(refusal(result) == .invalidIndex)
        #expect(swapTarget(result) == nil)
    }

    @Test("a move never swaps, so it places the item where it lands")
    func moveNeverSwaps() throws {
        // Input: the full 388 point bar of the 100 point buttons "a" and "b", and a move of "a" to x
        // 990 at the far right. Expected: placed, and the items are "b" and "a". Why: a move takes no
        // place from a drawn button, so the move rule is unchanged and keeps placing the item it moves.
        let start = try session(items: [button("a"), button("b")], width: 388)
        let landed = try #require(placedSession(EditDropRule.move("a", in: start, toX: 990)))
        #expect(landed.items.map(\.id) == ["b", "a"])
    }
}
