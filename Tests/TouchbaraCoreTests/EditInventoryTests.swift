import Testing

@testable import TouchbaraCore

/// A switch button to `group`, 64 points wide as the old mode switch was. A switch is an ordinary item
/// of its group.
private func groupSwitch(_ group: GroupID, id: String = "mode-switch") -> BarItem {
    BarItem(id: id, kind: .button(.switchGroup(group)), width: .fixed(64))
}

@Suite("What the edit popup offers")
struct EditInventoryTests {
    @Test("the function-key group offers the media-keys items, after the three spacers")
    func functionKeysOffersMediaKeysItems() throws {
        // Input: the defaults, with the function-key group shown on a 1200 point bar. Expected: the first three
        // entries are the spacers, and the eight media-keys items follow them. Why: the other group's items are
        // offered after the spacers.
        let session = try EditFixtures.session(
            ConfigDocument.defaults, layer: PrebuiltGroups.functionKeys.id, width: 1200)
        let ids = session.inventory.dropFirst(3).map(\.id)
        #expect(ids == ["previous", "play", "next", "volume", "mute", "keep-awake", "safari", "calculator"])
        #expect(session.inventory.prefix(3).map(\.kind) == [.spacer, .spacer, .spacer])
    }

    @Test("the media-keys group offers the function-key items, after the three spacers")
    func mediaKeysOffersFunctionKeyItems() throws {
        // Input: the defaults, with the media-keys group shown on a 1200 point bar. Expected: after the three spacers,
        // Esc and F1 to F12 are offered, in that order. Why: the other group's items are offered after the spacers.
        let session = try EditFixtures.session(
            ConfigDocument.defaults, layer: PrebuiltGroups.mediaKeys.id, width: 1200)
        let expected = ["esc"] + (1...12).map { "f\($0)" }
        #expect(session.inventory.dropFirst(3).map(\.id) == expected)
        #expect(session.inventory.prefix(3).map(\.kind) == [.spacer, .spacer, .spacer])
    }

    @Test("an item already on the shown group is not offered")
    func shownGroupItemsAreNotOffered() throws {
        // Input: the defaults, with the function-key group shown. Expected: neither Esc nor F1 is offered, since the
        // group holds them, and the spacers still lead. Why: an item on the shown group is not offered again.
        let session = try EditFixtures.session(
            ConfigDocument.defaults, layer: PrebuiltGroups.functionKeys.id, width: 1200)
        #expect(!session.inventory.contains { $0.id == "esc" || $0.id == "f1" })
        #expect(session.inventory.prefix(3).map(\.kind) == [.spacer, .spacer, .spacer])
    }

    @Test("the implicit switch is not an item, and the other group's switch items are offered like any item")
    func implicitSwitchIsNotAnItem() throws {
        // Input: the function-key group holds a, a switch "middle" to media keys, b and a switch "mode-switch" to
        // media keys; the media-keys group is shown. Expected: both switch items are offered, in order, and the shown
        // group's items are the prebuilt media keys with no switch added. Why: a switch is an ordinary item;
        // the implicit switch the bar draws at the right end belongs to no group, so it cannot be offered.
        let functionKeys = [
            EditFixtures.button("a"), groupSwitch(PrebuiltGroups.mediaKeys.id, id: "middle"),
            EditFixtures.button("b"), groupSwitch(PrebuiltGroups.mediaKeys.id)
        ]
        let config = EditFixtures.config(functionKeys: functionKeys)
        let session = try EditFixtures.session(config, layer: PrebuiltGroups.mediaKeys.id, width: 1200)
        let switches = session.inventory.filter {
            $0.kind == .button(.switchGroup(PrebuiltGroups.mediaKeys.id))
        }
        #expect(switches.map(\.id) == ["middle", "mode-switch"])
        #expect(session.items == PrebuiltGroups.mediaKeys.items)
    }

    @Test("a custom item stored on the other group is offered")
    func otherGroupCustomItemIsOffered() throws {
        // Input: the media-keys group holds a custom button "c1" and a switch to the function-key group; the
        // function-key group is shown on a 1200 point bar. Expected: "c1" is offered, and the spacers lead. Why: an
        // item on another group is offered.
        let controls = [EditFixtures.button("c1", title: "One"), groupSwitch(PrebuiltGroups.functionKeys.id)]
        let config = EditFixtures.config(functionKeys: EditFixtures.twoButtonLayer(), controls: controls)
        let session = try EditFixtures.session(config, layer: PrebuiltGroups.functionKeys.id, width: 1200)
        #expect(session.inventory.map(\.id).contains("c1"))
        #expect(session.inventory.prefix(3).map(\.kind) == [.spacer, .spacer, .spacer])
    }

    @Test("a stored item and the built-in with the same id are both offered, stored first")
    func storedAndBuiltInWithSameIDAreBothOffered() throws {
        // Input: the function-key group holds F5 titled "Lock" in place of the built-in F5; the media-keys group is
        // shown. Expected: two entries have the id "f5", titled "Lock" and then "F5". Why: a stored item and the
        // built-in with the same id are different items, so both are offered, the stored one first.
        let config = EditFixtures.config(functionKeys: EditFixtures.functionKeysWithLockF5())
        let session = try EditFixtures.session(config, layer: PrebuiltGroups.mediaKeys.id, width: 1200)
        let f5 = session.inventory.filter { $0.id == "f5" }
        #expect(f5.map(\.title) == ["Lock", "F5"])
    }

    @Test("a built-in is still offered when a different item on the shown group has its id")
    func builtInIsOfferedWhenShownGroupHasItsID() throws {
        // Input: the function-key group holds F5 titled "Lock" and is shown. Expected: the built-in F5 is offered, and
        // the spacers lead. Why: the group's own F5 is a different item, so the built-in is not on the group.
        let config = EditFixtures.config(functionKeys: EditFixtures.functionKeysWithLockF5())
        let session = try EditFixtures.session(config, layer: PrebuiltGroups.functionKeys.id, width: 1200)
        let f5 = session.inventory.filter { $0.id == "f5" }
        #expect(f5.map(\.title) == ["F5"])
        #expect(session.inventory.prefix(3).map(\.kind) == [.spacer, .spacer, .spacer])
    }

    @Test("unused items are offered, but an unused item identical to one on the shown group is not")
    func unusedItemsAreOffered() throws {
        // Input: unused holds "u" and a copy of the function-key group's "a"; the function-key group is shown.
        // Expected: "u" is offered and "a" is not. Why: an unused item that is the same as one on the shown group is
        // left out.
        let config = EditFixtures.config(
            functionKeys: EditFixtures.twoButtonLayer(),
            controls: [groupSwitch(PrebuiltGroups.functionKeys.id)],
            unused: [EditFixtures.button("u", title: "U"), EditFixtures.button("a")])
        let session = try EditFixtures.session(config, layer: PrebuiltGroups.functionKeys.id, width: 1200)
        let ids = session.inventory.map(\.id)
        #expect(ids.contains("u"))
        #expect(!ids.contains("a"))
        #expect(session.inventory.prefix(3).map(\.kind) == [.spacer, .spacer, .spacer])
    }

    @Test("identical copies in unused are offered once")
    func identicalUnusedCopiesOfferedOnce() throws {
        // Input: unused holds two identical copies of "u"; the function-key group is shown. Expected: one "u" is
        // offered. Why: identical copies are one item in the popup.
        let item = EditFixtures.button("u", title: "U")
        let config = EditFixtures.config(
            functionKeys: EditFixtures.twoButtonLayer(),
            controls: [groupSwitch(PrebuiltGroups.functionKeys.id)],
            unused: [item, item])
        let session = try EditFixtures.session(config, layer: PrebuiltGroups.functionKeys.id, width: 1200)
        #expect(session.inventory.filter { $0.id == "u" }.count == 1)
    }

    @Test("two definitions with the same id that differ are both offered")
    func differingSameIDsAreBothOffered() throws {
        // Input: unused holds two items with the id "x", titled "One" and "Two"; the function-key group is shown.
        // Expected: both are offered. Why: items that differ are different items, even when their ids match.
        let config = EditFixtures.config(
            functionKeys: EditFixtures.twoButtonLayer(),
            controls: [groupSwitch(PrebuiltGroups.functionKeys.id)],
            unused: [EditFixtures.button("x", title: "One"), EditFixtures.button("x", title: "Two")])
        let session = try EditFixtures.session(config, layer: PrebuiltGroups.functionKeys.id, width: 1200)
        let titles = session.inventory.filter { $0.id == "x" }.map(\.title)
        #expect(titles.sorted() == ["One", "Two"])
    }

    @Test("stored spacers are not offered on their own, only the three spacer entries are")
    func storedSpacersAreNotOffered() throws {
        // Input: the media-keys group holds a spacer "gap" and a switch to the function-key group; the function-key
        // group is shown. Expected: the spacers offered are "spacer", "spacer-wide" and "spacer-extra-wide". Why: a
        // stored spacer is never offered, since the three spacer entries stand for every spacer.
        let config = EditFixtures.config(
            functionKeys: EditFixtures.twoButtonLayer(),
            controls: [EditFixtures.spacer("gap"), groupSwitch(PrebuiltGroups.functionKeys.id)])
        let session = try EditFixtures.session(config, layer: PrebuiltGroups.functionKeys.id, width: 1200)
        #expect(
            session.inventory.filter { $0.kind == .spacer }.map(\.id) == [
                "spacer", "spacer-wide", "spacer-extra-wide"
            ])
    }

    @Test("the three spacers are offered even when the bar is full")
    func spacerIsOfferedOnFullBar() throws {
        // Input: the defaults, with the function-key group shown at 1034 points, the width the row fills exactly (13
        // buttons of 60, 13 gaps of 6, the 148 point group switch and two 14 point insets). Expected: the first three
        // entries are the spacers. Why: the spacers are offered whether or not there is room for them.
        let session = try EditFixtures.session(
            ConfigDocument.defaults, layer: PrebuiltGroups.functionKeys.id,
            width: EditFixtures.fullFunctionKeysWidth)
        #expect(session.inventory.prefix(3).map(\.kind) == [.spacer, .spacer, .spacer])
    }

    @Test("the three spacer entries lead the inventory: Spacer, Wide Spacer, then Extra Wide Spacer")
    func spacerEntriesLeadTheInventory() throws {
        // Input: the default function-key layer on a 1200 point bar. Expected: the first three entries have the ids
        // "spacer", "spacer-wide" and "spacer-extra-wide", in that order, with the widths 16, 60 and 126 points.
        // Why: the popup and the Functions rows list the three spacers first, with the plain Spacer first.
        let session = try EditFixtures.session(
            ConfigDocument.defaults, layer: PrebuiltGroups.functionKeys.id, width: 1200)
        #expect(session.inventory.prefix(3).map(\.id) == ["spacer", "spacer-wide", "spacer-extra-wide"])
        #expect(session.inventory.prefix(3).map(\.width) == [.fixed(16), .fixed(60), .fixed(126)])
    }

    @Test("a built-in with an explicit width of 64 is not offered next to its own copy on the shown layer")
    func widenedBuiltInIsNotOfferedBesideItself() throws {
        // Input: the default function-key layer with F1 given an explicit width of 64 points, and that layer shown.
        // Expected: no entry has the id "f1". Why: a width does not change which built-in an item is, so the built-in
        // F1 is already on the layer and the popup must not offer it again (built-in identity ignores the width).
        let config = EditFixtures.config(
            functionKeys: EditFixtures.defaultFunctionKeys(widening: "f1", to: 64))
        let session = try EditFixtures.session(config, layer: PrebuiltGroups.functionKeys.id, width: 1200)
        #expect(!session.inventory.contains { $0.id == "f1" })
    }

    @Test("a built-in with an explicit width of 64 in unused is offered once, not as two copies")
    func widenedBuiltInInUnusedIsOfferedOnce() throws {
        // Input: unused holds F1 with a width of 64, and the function-key layer does not show F1. Expected: exactly
        // one entry with the id "f1". Why: the widened F1 is the built-in F1, so the built-in definition and the
        // unused copy are one item, and identical copies are offered once.
        let f1 = try #require(PrebuiltGroups.functionKeys.items.first { $0.id == "f1" })
        let config = EditFixtures.config(
            functionKeys: EditFixtures.twoButtonLayer(),
            controls: [groupSwitch(PrebuiltGroups.functionKeys.id)],
            unused: [EditFixtures.withWidth(f1, 64)])
        let session = try EditFixtures.session(config, layer: PrebuiltGroups.functionKeys.id, width: 1200)
        #expect(session.inventory.filter { $0.id == "f1" }.count == 1)
    }

    @Test(
        "a stored item with a built-in's id and another symbol is not that built-in, so the built-in is offered"
    )
    func changedSymbolIsNotTheBuiltIn() throws {
        // Input: the function-key group with F5 given the symbol "star", and that group shown. Expected: the built-in
        // F5, which has no symbol, is offered. Why: built-in identity compares the id, kind, title and symbol, so a
        // changed symbol makes a different item (the title case is in storedAndBuiltInWithSameIDAreBothOffered).
        let f5 = try #require(PrebuiltGroups.functionKeys.items.first { $0.id == "f5" })
        let starred = BarItem(id: f5.id, kind: f5.kind, title: f5.title, symbol: "star")
        let layer = PrebuiltGroups.functionKeys.items.map { $0.id == "f5" ? starred : $0 }
        let session = try EditFixtures.session(
            EditFixtures.config(functionKeys: layer), layer: PrebuiltGroups.functionKeys.id, width: 1200)
        #expect(session.inventory.filter { $0.id == "f5" }.map(\.symbol) == [nil])
    }

    @Test("a custom item on the shown layer does not hide an unused copy of it at another width")
    func customItemAtAnotherWidthDoesNotHideUnusedCopy() throws {
        // Input: the function-key layer shows a custom button "x" at 64 points, and unused holds "x" at 100 points.
        // Expected: the inventory offers the unused "x" at 100 points. Why: a custom item is the same item only when
        // it is equal, so a different width makes a different item. Only a built-in matches at any width.
        let layer = [
            EditFixtures.button("a"), EditFixtures.button("x", width: 64),
            groupSwitch(PrebuiltGroups.mediaKeys.id)
        ]
        let config = EditFixtures.config(
            functionKeys: layer, controls: [groupSwitch(PrebuiltGroups.functionKeys.id)],
            unused: [EditFixtures.button("x")])
        let session = try EditFixtures.session(config, layer: PrebuiltGroups.functionKeys.id, width: 1200)
        #expect(session.inventory.filter { $0.id == "x" }.map(\.width) == [.fixed(100)])
    }

    @Test("two widths of one custom item in unused are offered as two items")
    func customItemWidthsAreOfferedSeparately() throws {
        // Input: unused holds "x" at 64 points and "x" at 100 points, and neither is on the shown layer. Expected:
        // both are offered, in that order. Why: identical copies are offered once, but a custom item at another width
        // is another item.
        let config = EditFixtures.config(
            functionKeys: EditFixtures.twoButtonLayer(),
            controls: [groupSwitch(PrebuiltGroups.functionKeys.id)],
            unused: [EditFixtures.button("x", width: 64), EditFixtures.button("x")])
        let session = try EditFixtures.session(config, layer: PrebuiltGroups.functionKeys.id, width: 1200)
        #expect(session.inventory.filter { $0.id == "x" }.map(\.width) == [.fixed(64), .fixed(100)])
    }
}
