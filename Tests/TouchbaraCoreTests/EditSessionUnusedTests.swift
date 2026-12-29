import Testing

@testable import TouchbaraCore

/// A switch button to `group`, 64 points wide as the old mode switch was. A switch is an ordinary item
/// of its group.
private func groupSwitch(_ group: GroupID, id: String = "mode-switch") -> BarItem {
    BarItem(id: id, kind: .button(.switchGroup(group)), width: .fixed(64))
}

@Suite("Unused items when removing and resetting")
struct EditSessionUnusedTests {
    @Test("a custom item removed from a group is kept in unused")
    func customRemovalIsKept() throws {
        // Input: a function-key group of two 100 point buttons at 400 points; "a" is removed. Expected: unused holds
        // the 100 point "a". Why: a custom item that no other group holds is kept, so it can come back.
        var session = try EditFixtures.session(
            EditFixtures.config(functionKeys: EditFixtures.twoButtonLayer()), width: 400)
        #expect(session.remove("a") == .applied)
        #expect(session.resultingConfig.unused == [EditFixtures.button("a")])
    }

    @Test("a built-in item removed unchanged is not kept in unused")
    func builtInRemovalIsNotKept() throws {
        // Input: the defaults at 1200 points; the built-in "f1" is removed. Expected: "f1" is gone from the group and
        // unused is empty. Why: the built-ins come back from the defaults, so an unchanged one is never kept.
        var session = try EditFixtures.session(ConfigDocument.defaults, width: 1200)
        #expect(session.remove("f1") == .applied)
        #expect(!session.items.contains { $0.id == "f1" })
        #expect(session.resultingConfig.unused.isEmpty)
    }

    @Test("a changed built-in removed is kept in unused, and the built-in is offered next to it")
    func changedBuiltInIsKept() throws {
        // Input: the function-key group with F5 titled "Lock" at 1200 points; the stored F5 is removed. Expected:
        // unused holds "Lock", and the inventory offers the built-in F5 titled "F5" beside it. Why: a changed built-in
        // is a different item, so it is kept, and the built-in stays on offer.
        let config = EditFixtures.config(functionKeys: EditFixtures.functionKeysWithLockF5())
        var session = try EditFixtures.session(config, width: 1200)
        #expect(session.remove("f5") == .applied)
        #expect(session.resultingConfig.unused.map(\.title) == ["Lock"])
        let f5 = session.inventory.filter { $0.id == "f5" }
        #expect(f5.map(\.title) == ["Lock", "F5"])
    }

    @Test("a spacer removed from a group is not kept in unused")
    func spacerRemovalIsNotKept() throws {
        // Input: a function-key group of "a", a spacer "gap", "b" and a switch to media keys, on a 600 point bar; the
        // spacer is removed. Expected: no spacer is left and unused is empty. Why: spacers are never kept.
        let layer = [
            EditFixtures.button("a"), EditFixtures.spacer("gap"), EditFixtures.button("b"),
            groupSwitch(PrebuiltGroups.mediaKeys.id)
        ]
        var session = try EditFixtures.session(EditFixtures.config(functionKeys: layer), width: 600)
        #expect(session.remove("gap") == .applied)
        #expect(!session.items.contains { $0.kind == .spacer })
        #expect(session.resultingConfig.unused.isEmpty)
    }

    @Test("a switch item in the middle of a group is removed and kept in unused")
    func middleSwitchIsKept() throws {
        // Input: a function-key group of "a", a switch "middle" to media keys, "b" and a switch "mode-switch" to media
        // keys, on a 600 point bar; "middle" is removed. Expected: "middle" is gone and unused holds exactly that
        // switch. Why: a switch is an ordinary item, so removing it keeps it.
        let middle = groupSwitch(PrebuiltGroups.mediaKeys.id, id: "middle")
        let layer = [
            EditFixtures.button("a"), middle, EditFixtures.button("b"),
            groupSwitch(PrebuiltGroups.mediaKeys.id)
        ]
        var session = try EditFixtures.session(EditFixtures.config(functionKeys: layer), width: 600)
        #expect(session.remove("middle") == .applied)
        #expect(!session.items.contains { $0.id == "middle" })
        #expect(session.resultingConfig.unused == [middle])
    }

    @Test("an item identical to one on the other group is removed and not kept in unused")
    func identicalCopyElsewhereIsNotKept() throws {
        // Input: the function-key group and the media-keys group both hold the button "shared", and each holds a
        // switch to the other group; "shared" is removed from the function-key group on a 600 point bar. Expected: it
        // is gone and unused is empty. Why: an item that stays on another group is not kept.
        let shared = EditFixtures.button("shared")
        let config = EditFixtures.config(
            functionKeys: [shared, groupSwitch(PrebuiltGroups.mediaKeys.id)],
            controls: [shared, groupSwitch(PrebuiltGroups.functionKeys.id)])
        var session = try EditFixtures.session(config, width: 600)
        #expect(session.remove("shared") == .applied)
        #expect(!session.items.contains { $0.id == "shared" })
        #expect(session.resultingConfig.unused.isEmpty)
    }

    @Test("an item identical to one already in unused is removed and not added to unused again")
    func identicalCopyInUnusedIsNotAddedAgain() throws {
        // Input: the function-key group holds "a" and a switch to media keys, and unused already holds an identical
        // "a", on a 600 point bar; "a" is removed. Expected: it is gone from the group, and unused still holds exactly
        // one copy. Why: an identical copy is never added twice.
        let config = EditFixtures.config(
            functionKeys: [EditFixtures.button("a"), groupSwitch(PrebuiltGroups.mediaKeys.id)],
            unused: [EditFixtures.button("a")])
        var session = try EditFixtures.session(config, width: 600)
        #expect(session.remove("a") == .applied)
        #expect(!session.items.contains { $0.id == "a" })
        #expect(session.resultingConfig.unused.count == 1)
    }

    @Test("reset keeps custom and hand-set items, leaves out spacers, and restores the group")
    func resetKeepsCustomItems() throws {
        // Input: the function-key group holds a custom button "x-app", a spacer "gap" and a switch to media keys, on a
        // 1200 point bar; the group is reset. Expected: the group is the prebuilt row, and unused holds "x-app" and
        // the switch, in that order. Why: reset keeps what the user added and drops spacers. The switch is an ordinary
        // item, not a prebuilt one, so reset keeps it with the custom item.
        let custom = EditFixtures.button("x-app", title: "App")
        let handSet = groupSwitch(PrebuiltGroups.mediaKeys.id)
        let config = EditFixtures.config(functionKeys: [custom, EditFixtures.spacer("gap"), handSet])
        var session = try EditFixtures.session(config, width: 1200)
        #expect(session.reset(PrebuiltGroups.functionKeys.id) == .applied)
        #expect(session.items == PrebuiltGroups.functionKeys.items)
        #expect(session.resultingConfig.unused == [custom, handSet])
    }

    @Test("reset is not refused for width, even when the defaults drop items at that width")
    func resetIsNotRefusedForWidth() throws {
        // Input: the function-key group holds "x-app" and a switch to media keys, on a 900 point bar. The prebuilt row
        // needs 1034 points, so it drops items at 900 when the 148 point group switch is counted; the precondition
        // checks that. Expected: the precondition holds, and reset applies and restores the prebuilt row. Why: reset
        // is not refused for width.
        let config = EditFixtures.config(
            functionKeys: [EditFixtures.button("x-app"), groupSwitch(PrebuiltGroups.mediaKeys.id)])
        var session = try EditFixtures.session(config, width: 900)
        #expect(EditFixtures.droppedCount(PrebuiltGroups.functionKeys.items, width: 900) > 0)
        #expect(session.reset(PrebuiltGroups.functionKeys.id) == .applied)
        #expect(session.items == PrebuiltGroups.functionKeys.items)
    }

    @Test("reset can target a group that is not the one shown")
    func resetOtherGroup() throws {
        // Input: the function-key group is shown on a 1200 point bar; the media-keys group holds "c1" and a switch to
        // the function-key group. Expected: resetting the media-keys group applies, that group becomes its prebuilt
        // items, the function-key group is unchanged, and unused holds "c1" and the switch. Why: a reset can target
        // any group of the config.
        let controls = [EditFixtures.button("c1"), groupSwitch(PrebuiltGroups.functionKeys.id)]
        let config = EditFixtures.config(functionKeys: EditFixtures.twoButtonLayer(), controls: controls)
        var session = try EditFixtures.session(config, layer: PrebuiltGroups.functionKeys.id, width: 1200)
        #expect(session.reset(PrebuiltGroups.mediaKeys.id) == .applied)
        #expect(
            session.resultingConfig.items(for: PrebuiltGroups.mediaKeys.id) == PrebuiltGroups.mediaKeys.items)
        #expect(
            session.resultingConfig.items(for: PrebuiltGroups.functionKeys.id)
                == config.items(for: PrebuiltGroups.functionKeys.id))
        // The switch on the media-keys group is an ordinary item, not a prebuilt one, so reset keeps it with "c1".
        let expectedUnused = [EditFixtures.button("c1"), groupSwitch(PrebuiltGroups.functionKeys.id)]
        #expect(session.resultingConfig.unused == expectedUnused)
    }

    @Test("reset of a group id that is not in the config is refused, and nothing changes")
    func resetUnknownGroupIsRefused() throws {
        // Input: the defaults on a 1200 point bar, and a reset of "no-such-group", which the config does not have.
        // Expected: the reset is refused with unknownGroup, and the draft stays clean. Why: a reset can only target a
        // group of the config.
        var session = try EditFixtures.session(ConfigDocument.defaults, width: 1200)
        #expect(session.reset(GroupID("no-such-group")!) == .refused(.unknownGroup))
        #expect(!session.isDirty)
    }

    @Test("reset moves a switch that differs from the prebuilt group to unused")
    func resetMovesHandSetSwitchToUnused() throws {
        // Input: the function-key group holds a single switch to media keys, on a 1200 point bar. Expected: reset
        // applies, the group becomes the prebuilt row, and unused holds that switch. Why: a switch the prebuilt row
        // does not hold is hand-set, so it is kept.
        let handSet = groupSwitch(PrebuiltGroups.mediaKeys.id)
        let config = EditFixtures.config(functionKeys: [handSet])
        var session = try EditFixtures.session(config, layer: PrebuiltGroups.functionKeys.id, width: 1200)
        #expect(session.reset(PrebuiltGroups.functionKeys.id) == .applied)
        #expect(session.items == PrebuiltGroups.functionKeys.items)
        #expect(session.resultingConfig.unused == [handSet])
    }

    @Test("reset keeps no built-in definitions, since the defaults bring them back")
    func resetKeepsNoBuiltIns() throws {
        // Input: the defaults on a 1200 point bar, with the function-key group reset. Expected: the group is the
        // prebuilt row, and unused stays empty. Why: the built-ins come back from the defaults, so none is kept.
        var session = try EditFixtures.session(
            ConfigDocument.defaults, layer: PrebuiltGroups.functionKeys.id, width: 1200)
        #expect(session.reset(PrebuiltGroups.functionKeys.id) == .applied)
        #expect(session.items == PrebuiltGroups.functionKeys.items)
        #expect(session.resultingConfig.unused.isEmpty)
    }

    @Test("reset takes restored built-ins out of unused, so they are never on the group and in unused")
    func resetTakesRestoredCopiesOut() throws {
        // Input: unused holds the built-in F1 (index 1 of the prebuilt function-key row), and the two-button
        // function-key group is reset on a 1200 point bar. Expected: F1 is no longer in unused. Why: the reset puts F1
        // back on the group, so its copy leaves unused.
        let f1 = PrebuiltGroups.functionKeys.items[1]
        let config = EditFixtures.config(functionKeys: EditFixtures.twoButtonLayer(), unused: [f1])
        var session = try EditFixtures.session(config, layer: PrebuiltGroups.functionKeys.id, width: 1200)
        #expect(session.reset(PrebuiltGroups.functionKeys.id) == .applied)
        #expect(!session.resultingConfig.unused.contains(f1))
    }

    @Test("an edited session encodes and decodes to the same config, with unused items kept")
    func editedConfigRoundTrips() throws {
        // Input: a function-key group holding a custom "x-app" and a switch to media keys, on a 1200 point bar;
        // "x-app" is removed. Expected: unused holds "x-app", and the bytes from encoded() read back through
        // ConfigParser as the same document. Why: the writer and the reader agree on every edit, so what is saved is
        // what is read back.
        let custom = EditFixtures.button("x-app", title: "App")
        let config = EditFixtures.config(functionKeys: [custom, groupSwitch(PrebuiltGroups.mediaKeys.id)])
        var session = try EditFixtures.session(config, width: 1200)
        #expect(session.remove("x-app") == .applied)
        #expect(session.resultingConfig.unused == [custom])
        let data = try session.resultingConfig.encoded()
        #expect(ConfigParser.parse(data) == .document(session.resultingConfig))
    }

    @Test("a spacer of any width removed from a group is never kept in unused, Auto or fixed")
    func spacerOfAnyWidthIsNotKept() throws {
        // Input: a function-key group holding a button, an Auto spacer, a 60 point spacer, a 126 point spacer, a
        // hand-set 40 point spacer and a switch to media keys, on a 1200 point bar; each spacer is removed in turn.
        // Expected: unused stays empty. Why: the keep rule tests the kind and not the width, so no spacer is kept
        // whatever its width.
        let spacers = [
            EditFixtures.spacer("gap"), BarItem(id: "wide", kind: .spacer, width: .fixed(60)),
            BarItem(id: "extra", kind: .spacer, width: .fixed(126)),
            BarItem(id: "odd", kind: .spacer, width: .fixed(40))
        ]
        let config = EditFixtures.config(
            functionKeys: [EditFixtures.button("a")] + spacers + [groupSwitch(PrebuiltGroups.mediaKeys.id)])
        var session = try EditFixtures.session(config, width: 1200)
        for spacer in spacers {
            #expect(session.remove(spacer.id) == .applied)
        }
        #expect(session.resultingConfig.unused.isEmpty)
    }

    @Test("a built-in with an explicit width of 64 that is removed is not kept in unused")
    func widenedBuiltInRemovalIsNotKept() throws {
        // Input: the prebuilt function-key row with F1 given an explicit width of 64, and F1 removed. Expected: F1 is
        // gone from the group, unused stays empty, and the inventory offers the built-in F1 again. Why: a width does
        // not change which built-in an item is, so the removed F1 is an unchanged built-in, and built-ins are never
        // kept.
        let config = EditFixtures.config(
            functionKeys: EditFixtures.defaultFunctionKeys(widening: "f1", to: 64))
        var session = try EditFixtures.session(config, width: 1200)
        #expect(session.remove("f1") == .applied)
        #expect(!session.items.contains { $0.id == "f1" })
        #expect(session.resultingConfig.unused.isEmpty)
        #expect(session.inventory.contains { $0.id == "f1" })
    }

    @Test("reset does not keep a built-in with an explicit width of 64 in unused")
    func resetDoesNotKeepWidenedBuiltIn() throws {
        // Input: the prebuilt function-key row with F1 widened to 64 points, then reset on a 1200 point bar. Expected:
        // the group is the prebuilt row and unused stays empty. Why: the widened F1 is the built-in F1, which the
        // defaults bring back, so it is never kept in unused.
        let config = EditFixtures.config(
            functionKeys: EditFixtures.defaultFunctionKeys(widening: "f1", to: 64))
        var session = try EditFixtures.session(config, width: 1200)
        #expect(session.reset(PrebuiltGroups.functionKeys.id) == .applied)
        #expect(session.items == PrebuiltGroups.functionKeys.items)
        #expect(session.resultingConfig.unused.isEmpty)
    }

    @Test("reset takes out of unused a copy of a built-in that has an explicit width of 64")
    func resetClearsWidenedCopyFromUnused() throws {
        // Input: unused holds F1 with a width of 64, and the function-key group holds two custom buttons, on a 1200
        // point bar. Expected: after reset, unused holds no item with the id "f1". Why: the defaults bring F1 back, so
        // its widened copy must not stay in unused next to it.
        let f1 = try #require(PrebuiltGroups.functionKeys.items.first { $0.id == "f1" })
        let config = EditFixtures.config(
            functionKeys: EditFixtures.twoButtonLayer(), unused: [EditFixtures.withWidth(f1, 64)])
        var session = try EditFixtures.session(config, layer: PrebuiltGroups.functionKeys.id, width: 1200)
        #expect(session.reset(PrebuiltGroups.functionKeys.id) == .applied)
        #expect(!session.resultingConfig.unused.contains { $0.id == "f1" })
    }

    @Test("a custom item is kept in unused when the other group holds it at another width")
    func customRemovalKeptWhenOtherGroupHoldsAnotherWidth() throws {
        // Input: the function-key group holds "x" at 100 points, and the media-keys group holds "x" at 64 points. "x"
        // is removed from the function-key group. Expected: unused holds the 100 point "x". Why: a custom item at
        // another width is a different item, so the removed copy is not an identical copy and it is kept.
        let config = EditFixtures.config(
            functionKeys: [EditFixtures.button("x"), groupSwitch(PrebuiltGroups.mediaKeys.id)],
            controls: [EditFixtures.button("x", width: 64), groupSwitch(PrebuiltGroups.functionKeys.id)])
        var session = try EditFixtures.session(config, width: 1200)
        #expect(session.remove("x") == .applied)
        #expect(session.resultingConfig.unused == [EditFixtures.button("x")])
    }

    @Test("a custom item removed is added to unused beside a copy of it at another width")
    func customRemovalAddedBesideAnotherWidthInUnused() throws {
        // Input: the function-key group holds "x" at 100 points, and unused holds "x" at 64 points. "x" is removed.
        // Expected: unused holds both copies, the 64 point one first. Why: keeping skips only an identical copy, and a
        // copy at another width is not identical.
        let config = EditFixtures.config(
            functionKeys: [EditFixtures.button("x"), groupSwitch(PrebuiltGroups.mediaKeys.id)],
            unused: [EditFixtures.button("x", width: 64)])
        var session = try EditFixtures.session(config, width: 1200)
        #expect(session.remove("x") == .applied)
        #expect(
            session.resultingConfig.unused == [EditFixtures.button("x", width: 64), EditFixtures.button("x")])
    }
}
