import CoreGraphics
import Testing

@testable import TouchbaraCore

/// A switch button to `group`, 64 points wide as the old mode switch was. A switch is an ordinary item
/// of its group.
private func groupSwitch(_ group: GroupID, id: String = "mode-switch") -> BarItem {
    BarItem(id: id, kind: .button(.switchGroup(group)), width: .fixed(64))
}

@Suite("Adding items in the edit session")
struct EditSessionInsertTests {
    @Test("an item is inserted at the index it was dropped on")
    func insertsAtIndex() throws {
        // Input: a function-key group of two 100 point buttons at 600 points, and a 100 point button "n" inserted at
        // index 1. Expected: the items are a, n, b. Why: an insert lands at the index it was dropped on.
        var session = try EditFixtures.session(
            EditFixtures.config(functionKeys: EditFixtures.twoButtonLayer()), width: 600)
        #expect(session.insert(EditFixtures.button("n"), at: 1) == .applied)
        #expect(session.items.map(\.id) == ["a", "n", "b"])
    }

    @Test("an insert that would drop an item on a full bar is refused and the group does not change")
    func insertOnFullBarIsRefused() throws {
        // Input: the prebuilt function-key row at 1034 points, the width the row fills exactly: 13 buttons of 60
        // points (780), 13 gaps of 6 (78, twelve between the buttons and one before the group switch), the 148 point
        // group switch and two 14 point insets (28), so 780 + 78 + 148 + 28 = 1034. Expected: a 64 point button in
        // front is refused with barFull, and the items stay the prebuilt row. Why: the button and its gap need 64 + 6
        // = 70 more points, so it would hide a drawn item. The same insert fits at 1104 points (insertOnWiderBar).
        let width: CGFloat = 1034
        #expect(EditFixtures.droppedCount(PrebuiltGroups.functionKeys.items, width: width) == 0)
        var session = try EditFixtures.session(ConfigDocument.defaults, width: width)
        #expect(session.insert(EditFixtures.button("n", width: 64), at: 0) == .refused(.barFull))
        #expect(session.items == PrebuiltGroups.functionKeys.items)
    }

    @Test("a 64 point insert in front of the full function-key row would drop an item at 1034 points")
    func insertOnFullBarWouldDropAnItem() {
        // Input: a 64 point button in front of the prebuilt function-key row, at 1034 points, the width the row fills
        // exactly (780 + 78 + 148 + 28). Expected: the layout with the button drops at least one item. Why: that drop
        // is why insertOnFullBarIsRefused refuses the insert, so the fact is pinned here on its own.
        let withInsert = [EditFixtures.button("n", width: 64)] + PrebuiltGroups.functionKeys.items
        #expect(EditFixtures.droppedCount(withInsert, width: EditFixtures.fullFunctionKeysWidth) > 0)
    }

    @Test(
        "each spacer variant is refused on a full bar, and the row does not change",
        arguments: SpacerVariant.allCases
    )
    func spacerVariantIsRefusedOnFullBar(_ variant: SpacerVariant) throws {
        // Input: one spacer entry (Spacer, Wide Spacer or Extra Wide Spacer), as the inventory offers it, placed at
        // the front of the prebuilt function-key row at 1034 points, the width the row fills exactly (780 + 78 + 148 +
        // 28). Expected: the insert is refused with .barFull and the items stay the prebuilt row. Why: a spacer takes
        // room like a button, so the full-bar check must cover every variant, not only buttons.
        var session = try EditFixtures.session(
            ConfigDocument.defaults, width: EditFixtures.fullFunctionKeysWidth)
        let spacer = try #require(session.inventory.first { $0.id == variant.id })
        #expect(session.insert(spacer, at: 0) == .refused(.barFull))
        #expect(session.items == PrebuiltGroups.functionKeys.items)
    }

    @Test("the same insert is applied on a wider bar, where nothing is dropped")
    func insertOnWiderBar() throws {
        // Input: the prebuilt function-key row on a 1104 point bar, and a 64 point button inserted at the front.
        // Expected: the insert applies and leads the items. Why: the row needs 1034 points (780 + 78 + 148 + 28), and
        // the insert with its gap needs 70 more, so 1104 is the narrowest bar that takes the insert with nothing
        // dropped. insertOnFullBarIsRefused sits at 1034, one step below that edge.
        var session = try EditFixtures.session(ConfigDocument.defaults, width: 1104)
        #expect(session.insert(EditFixtures.button("n", width: 64), at: 0) == .applied)
        #expect(session.items.first?.id == "n")
    }

    @Test("an insert is refused on a bar that already drops items when it drops one more")
    func insertRaisingDroppedCountIsRefused() throws {
        // Input: four 100 point buttons at 328 points. Only one fits beside the 148 point group switch and the insets
        // (100 + 6 + 148 + 28 = 282, and two would need 388), so three are dropped. A 100 point button "n" is inserted
        // at the front. Expected: refused with barFull, and the items do not change. Why: "n" would take the one drawn
        // place and hide "a".
        var session = try EditFixtures.session(
            EditFixtures.config(functionKeys: EditFixtures.fourButtonLayer()), width: 328)
        #expect(session.insert(EditFixtures.button("n"), at: 0) == .refused(.barFull))
        #expect(session.items.map(\.id) == ["a", "b", "c", "d"])
    }

    @Test("an inserted item whose id is already on the group gets a new id")
    func duplicateIDGetsNewID() throws {
        // Input: a function-key group of two 100 point buttons at 600 points, and a button titled "Other" with the id
        // "a" inserted at index 1. Expected: three items, the copy takes a free suffix, the ids are unique, and "b" is
        // last. Why: a clashing id takes the next free suffix, and "b" stays last, since the group no longer
        // ends in a switch item.
        var session = try EditFixtures.session(
            EditFixtures.config(functionKeys: EditFixtures.twoButtonLayer()), width: 600)
        #expect(session.insert(EditFixtures.button("a", title: "Other"), at: 1) == .applied)
        let ids = session.items.map(\.id)
        #expect(ids.count == 3)
        #expect(Set(ids).count == ids.count)
        #expect(ids.last == "b")
        #expect(ids.filter { $0 == "a" }.count == 1)
    }

    @Test("each spacer that is inserted gets its own id")
    func spacersGetUniqueIDs() throws {
        // Input: a function-key group of two 100 point buttons at 600 points, and the plain spacer inserted twice at
        // index 1. Expected: four items with unique ids, two of them spacers. Why: each inserted spacer gets its own
        // id.
        var session = try EditFixtures.session(
            EditFixtures.config(functionKeys: EditFixtures.twoButtonLayer()), width: 600)
        #expect(session.insert(EditFixtures.spacer("spacer"), at: 1) == .applied)
        #expect(session.insert(EditFixtures.spacer("spacer"), at: 1) == .applied)
        let ids = session.items.map(\.id)
        #expect(ids.count == 4)
        #expect(Set(ids).count == ids.count)
        #expect(session.items.filter { $0.kind == .spacer }.count == 2)
    }

    @Test("an item taken from unused leaves unused when it is placed on a group")
    func unusedItemLeavesUnused() throws {
        // Input: unused holds a 100 point button "u", which is inserted at the front of a group of two buttons at 600
        // points. Expected: "u" leads the items and unused is empty. Why: placing an item takes it out of unused.
        let config = EditFixtures.config(
            functionKeys: EditFixtures.twoButtonLayer(), unused: [EditFixtures.button("u")])
        var session = try EditFixtures.session(config, width: 600)
        #expect(session.insert(EditFixtures.button("u"), at: 0) == .applied)
        #expect(session.items.first?.id == "u")
        #expect(session.resultingConfig.unused.isEmpty)
    }

    @Test("an item copied from the other group stays there too")
    func copyFromOtherGroupKeepsSource() throws {
        // Input: the media-keys group holds "c1" and a switch to the function-key group; "c1" is inserted at the front
        // of the function-key group at 600 points. Expected: "c1" leads the function-key group, and the media-keys
        // group is unchanged. Why: placing a copy on one group does not take the item off another.
        let controls = [EditFixtures.button("c1"), groupSwitch(PrebuiltGroups.functionKeys.id)]
        let config = EditFixtures.config(functionKeys: EditFixtures.twoButtonLayer(), controls: controls)
        var session = try EditFixtures.session(config, width: 600)
        #expect(session.insert(EditFixtures.button("c1"), at: 0) == .applied)
        #expect(session.items.first?.id == "c1")
        #expect(session.resultingConfig.items(for: PrebuiltGroups.mediaKeys.id) == controls)
    }

    @Test("a built-in inserted while the group holds its id is placed with a new id")
    func insertBuiltInWithClashingIDTakesSuffix() throws {
        // Input: the function-key group holds F5 titled "Lock", and the built-in F5 is inserted at the front at 1200
        // points. Expected: the built-in is placed as "f5-2" titled "F5", and "Lock" keeps the id "f5". Why: a
        // clashing id takes the next free suffix, and the stored item is left as it was.
        let builtIn = try #require(PrebuiltGroups.functionKeys.items.first { $0.id == "f5" })
        let config = EditFixtures.config(functionKeys: EditFixtures.functionKeysWithLockF5())
        var session = try EditFixtures.session(config, layer: PrebuiltGroups.functionKeys.id, width: 1200)
        #expect(session.insert(builtIn, at: 0) == .applied)
        #expect(session.items.first?.id == "f5-2")
        #expect(session.items.first?.title == "F5")
        #expect(session.items.filter { $0.id == "f5" }.map(\.title) == ["Lock"])
    }

    @Test("an unused item inserted under a clashing id gets its id with -N and leaves unused")
    func insertUnusedWithClashingIDTakesSuffix() throws {
        // Input: unused holds "a" titled "Unused", and that item is inserted into a group that already has an "a", at
        // 1200 points. Expected: it is placed as "a-2" and unused is empty. Why: a clashing id takes the next free
        // suffix, and placing the item takes it out of unused.
        let unusedItem = EditFixtures.button("a", title: "Unused")
        let config = EditFixtures.config(functionKeys: EditFixtures.twoButtonLayer(), unused: [unusedItem])
        var session = try EditFixtures.session(config, layer: PrebuiltGroups.functionKeys.id, width: 1200)
        #expect(session.insert(unusedItem, at: 0) == .applied)
        #expect(session.items.first?.id == "a-2")
        #expect(session.items.first?.title == "Unused")
        #expect(session.resultingConfig.unused.isEmpty)
    }

    @Test(
        "placing a built-in takes out of unused its copy with an explicit width of 64, since it is the same built-in"
    )
    func placingBuiltInTakesWidenedCopyOutOfUnused() throws {
        // Input: unused holds F1 with a width of 64. The built-in F1 (Auto) is placed at the front of a group with
        // room. Expected: the placement applies and unused is empty. Why: the widened copy is the same built-in, since
        // identity ignores the width, so it leaves unused the way an identical copy does.
        let f1 = try #require(PrebuiltGroups.functionKeys.items.first { $0.id == "f1" })
        let config = EditFixtures.config(
            functionKeys: EditFixtures.twoButtonLayer(), unused: [EditFixtures.withWidth(f1, 64)])
        var session = try EditFixtures.session(config, layer: PrebuiltGroups.functionKeys.id, width: 600)
        #expect(session.insert(f1, at: 0) == .applied)
        #expect(session.items.first?.id == "f1")
        #expect(session.resultingConfig.unused.isEmpty)
    }

    @Test("a copy made because its id is taken stays Auto, with no explicit width")
    func copyOfAutoItemStaysAuto() throws {
        // Input: a function-key group that holds an Auto spacer with the id "spacer", then the same Auto spacer is
        // inserted. Expected: the copy has the id "spacer-2", no explicit width, and the resolved width of 16 points.
        // Why: a copy keeps the item's own width setting, so an Auto item is saved without a width key and takes its
        // kind's width.
        let spacer = BarItem(id: "spacer", kind: .spacer)
        var session = try EditFixtures.session(
            EditFixtures.config(functionKeys: [spacer] + EditFixtures.twoButtonLayer()), width: 600)
        #expect(session.insert(spacer, at: 1) == .applied)
        let copy = try #require(session.items.first { $0.id == "spacer-2" })
        #expect(copy.explicitWidth == nil)
        #expect(copy.width == .fixed(16))
    }

    @Test("each spacer variant inserted twice gets its own id, and the wide widths are kept")
    func spacerVariantsGetUniqueIDs() throws {
        // Input: the three spacer entries (Spacer, Wide Spacer, Extra Wide Spacer), each inserted twice on a 1200
        // point bar. Expected: six spacers with the ids spacer, spacer-2, spacer-wide, spacer-wide-2,
        // spacer-extra-wide and spacer-extra-wide-2, and the wide copies keep 60 and 126 points. Why: each insert
        // takes the next free -N suffix, so no two items on a group share an id (wider spacers).
        let entries = [
            BarItem(id: "spacer", kind: .spacer),
            BarItem(id: "spacer-wide", kind: .spacer, width: .fixed(60)),
            BarItem(id: "spacer-extra-wide", kind: .spacer, width: .fixed(126))
        ]
        var session = try EditFixtures.session(
            EditFixtures.config(functionKeys: EditFixtures.twoButtonLayer()), width: 1200)
        for entry in entries {
            #expect(session.insert(entry, at: 1) == .applied)
            #expect(session.insert(entry, at: 1) == .applied)
        }
        let spacers = session.items.filter { $0.kind == .spacer }
        #expect(
            spacers.map(\.id).sorted()
                == [
                    "spacer", "spacer-2", "spacer-extra-wide", "spacer-extra-wide-2", "spacer-wide",
                    "spacer-wide-2"
                ])
        #expect(spacers.filter { $0.id.hasPrefix("spacer-wide") }.map(\.width) == [.fixed(60), .fixed(60)])
        let extraWide = spacers.filter { $0.id.hasPrefix("spacer-extra-wide") }
        #expect(extraWide.map(\.width) == [.fixed(126), .fixed(126)])
    }

    @Test("placing a custom item leaves its copy at another width in unused")
    func placingCustomItemKeepsAnotherWidthInUnused() throws {
        // Input: unused holds "x" at 64 points, and "x" at 100 points is placed on a group with room. Expected: the
        // placement applies, and unused still holds the 64 point "x". Why: placing takes out only an identical copy,
        // and a custom item at another width is a different item.
        let config = EditFixtures.config(
            functionKeys: EditFixtures.twoButtonLayer(), unused: [EditFixtures.button("x", width: 64)])
        var session = try EditFixtures.session(config, layer: PrebuiltGroups.functionKeys.id, width: 600)
        #expect(session.insert(EditFixtures.button("x"), at: 0) == .applied)
        #expect(session.resultingConfig.unused == [EditFixtures.button("x", width: 64)])
    }

    @Test("placing a built-in takes out every copy of it in unused, at any width")
    func placingBuiltInTakesOutEveryWidthFromUnused() throws {
        // Input: unused holds the built-in F1 at 64 points and the built-in F1 at its default width, and the built-in
        // F1 is placed. Expected: the placement applies and unused is empty. Why: both copies are the same built-in,
        // so neither may stay in unused once it is on the group.
        let f1 = try #require(PrebuiltGroups.functionKeys.items.first { $0.id == "f1" })
        let config = EditFixtures.config(
            functionKeys: EditFixtures.twoButtonLayer(), unused: [EditFixtures.withWidth(f1, 64), f1])
        var session = try EditFixtures.session(config, layer: PrebuiltGroups.functionKeys.id, width: 600)
        #expect(session.insert(f1, at: 0) == .applied)
        #expect(session.resultingConfig.unused.isEmpty)
    }
}
