import Testing

@testable import TouchbaraCore

/// A user group with the id `id`, the name `name` and `items`, which holds no item unless a test
/// gives one. A force unwrap is fine in a test: every id given here is valid by construction.
private func userGroup(_ id: String, _ name: String, items: [BarItem] = []) -> BarGroup {
    BarGroup(id: GroupID(id)!, name: name, items: items)
}

/// The full list: user groups `g1` up to the most a config holds (`GroupLimits.countRange`), named "G1" and up,
/// and holding no item.
private func fullList() -> [BarGroup] {
    (1...GroupLimits.countRange.upperBound).map { userGroup("g\($0)", "G\($0)") }
}

/// A session on the group `layer`, or on the first group of `groups` when no layer is given,
/// on a 1200 point bar. The test fails, and does not crash, when `groups` is empty or the
/// session cannot be made.
private func session(_ groups: [BarGroup], layer: GroupID? = nil) throws -> EditSession {
    let first = try #require(groups.first, "the session needs a group")
    return try EditFixtures.session(ConfigDocument(groups: groups), layer: layer ?? first.id, width: 1200)
}

/// The group controls of `groups`, shown on `layer` when one is given and on the first group otherwise.
private func controls(
    _ groups: [BarGroup], layer: GroupID? = nil, isReadOnly: Bool = false
) throws -> GroupControls {
    let shown = try session(groups, layer: layer)
    return GroupControls(session: shown, isReadOnly: isReadOnly)
}

/// The command the group list makes of `keyCode` with the Command and Option keys held as given.
private func answer(_ keyCode: UInt16, command: Bool = false, option: Bool = false) -> GroupListCommand? {
    GroupListKeyRule.command(keyCode: keyCode, command: command, option: option)
}

/// Mac virtual key codes (HIToolbox Events.h) that the tests press.
private let returnKey: UInt16 = 36
private let keypadEnterKey: UInt16 = 76
private let deleteKey: UInt16 = 51
private let forwardDeleteKey: UInt16 = 117
private let upArrowKey: UInt16 = 126
private let downArrowKey: UInt16 = 125
private let leftArrowKey: UInt16 = 123
private let rightArrowKey: UInt16 = 124
private let escapeKey: UInt16 = 53
private let tabKey: UInt16 = 48

/// The group controls of the Functions tab: which of the add, remove and reset controls are enabled,
/// the restore entries for the missing prebuilt groups, the sentences the controls show, and the
/// removal question.
@Suite("Group controls")
struct GroupControlsTests {
    /// Input: seven groups, the shown group the first. Expected: add is enabled and shows no tooltip.
    /// Why: a list of seven has room for another group.
    @Test("add is enabled below the full list and shows no tooltip")
    func addIsEnabledBelowTheFullList() throws {
        let controls = try controls(Array(fullList().prefix(7)))
        #expect(controls.canAdd)
        #expect(controls.addTooltip == nil)
    }

    /// Input: sixteen groups, the full list. Expected: add is disabled with the tooltip "Up to 16 groups.".
    /// Why: the list holds at most sixteen groups (`GroupLimits.countRange`), so a seventeenth would be refused by
    /// `addGroup`.
    @Test("add is disabled at sixteen groups with the full-list tooltip")
    func addIsDisabledAtSixteenGroups() throws {
        let controls = try controls(fullList())
        #expect(controls.canAdd == false)
        #expect(controls.addTooltip == "Up to 16 groups.")
    }

    /// Input: the full list, shown read-only. Expected: add is disabled and still shows "Up to 16 groups.".
    /// Why: read-only is a reason to disable a control, not a reason to hide the count that disables add
    /// on its own.
    @Test("read-only keeps the full-list tooltip on add")
    func readOnlyKeepsTheFullListTooltip() throws {
        let controls = try controls(fullList(), isReadOnly: true)
        #expect(controls.canAdd == false)
        #expect(controls.addTooltip == "Up to 16 groups.")
    }

    /// Input: two groups, the prebuilt Media Keys missing, shown read-only. Expected: add, remove and reset
    /// are disabled, and the missing group is listed disabled. Why: the tab is read-only while the Edit Bar
    /// is open, and read-only enables nothing.
    @Test("read-only enables nothing: add, remove, reset or restore")
    func readOnlyEnablesNothing() throws {
        let groups = [PrebuiltGroups.functionKeys, userGroup("coding", "Coding")]
        let controls = try controls(groups, isReadOnly: true)
        #expect(controls.canAdd == false)
        #expect(controls.canRemove == false)
        #expect(controls.canReset == false)
        #expect(controls.restorable.map(\.isEnabled) == [false])
    }

    /// Input: Function Keys and the user group "Coding", shown on Function Keys, on a tab that is not read-only.
    /// Expected: the reset control is enabled. Why: Reset Group runs on an editable tab, so a read-only check that
    /// disabled it there would leave the reset button dead while the tab is open for editing
    /// (`GroupControls.canReset`).
    @Test("reset is enabled when the tab is not read-only")
    func resetIsEnabledWhenTheTabIsNotReadOnly() throws {
        let controls = try controls([PrebuiltGroups.functionKeys, userGroup("coding", "Coding")])
        #expect(controls.canReset)
    }

    /// Input: one group. Expected: remove is disabled with the tooltip "The bar needs at least one group.".
    /// Why: a config keeps at least one group, so the last one may not be taken away
    /// (`EditSession.canRemoveGroup`).
    @Test("remove is disabled with one group and says why")
    func removeIsDisabledWithOneGroup() throws {
        let controls = try controls([PrebuiltGroups.functionKeys])
        #expect(controls.canRemove == false)
        #expect(controls.removeTooltip == "The bar needs at least one group.")
    }

    /// Input: two groups. Expected: remove is enabled and shows no tooltip. Why: a second group may be
    /// taken away.
    @Test("remove is enabled with two groups and shows no tooltip")
    func removeIsEnabledWithTwoGroups() throws {
        let controls = try controls([PrebuiltGroups.functionKeys, PrebuiltGroups.mediaKeys])
        #expect(controls.canRemove)
        #expect(controls.removeTooltip == nil)
    }

    /// Input: one user group "Coding", so both prebuilt groups are missing. Expected: the restore list holds
    /// Function Keys then Media Keys, both enabled with no tooltip. Why: the menu lists the missing groups
    /// in the order the app ships them (`PrebuiltGroups.all`).
    @Test("restore lists the missing prebuilt groups in menu order, enabled")
    func restoreListsTheMissingGroupsInMenuOrder() throws {
        let controls = try controls([userGroup("coding", "Coding")])
        let expected = [
            RestorableGroup(group: PrebuiltGroups.functionKeys, isEnabled: true, tooltip: nil),
            RestorableGroup(group: PrebuiltGroups.mediaKeys, isEnabled: true, tooltip: nil)
        ]
        #expect(controls.restorable == expected)
    }

    /// Input: both prebuilt groups held. Expected: the restore list is empty. Why: a group the draft holds
    /// is not missing, so there is nothing to restore.
    @Test("restore lists nothing when both prebuilt groups are held")
    func restoreListsNothingWhenBothAreHeld() throws {
        let controls = try controls([PrebuiltGroups.functionKeys, PrebuiltGroups.mediaKeys])
        #expect(controls.restorable.isEmpty)
    }

    /// Input: Function Keys held, and a user group "Coding" named "media keys" in lowercase. Expected: Media
    /// Keys is listed disabled with the tooltip "A group named “Media Keys” already exists.", in the restored
    /// group's own name. Why: a restore refuses a name another group uses in any case
    /// (`GroupNaming.problem`), and the reason shows before the click, so the generic name note never
    /// appears for a name the user did not type.
    @Test("restore is disabled with the name note when another group has the name in another case")
    func restoreIsDisabledWhenTheNameIsTaken() throws {
        let controls = try controls([PrebuiltGroups.functionKeys, userGroup("coding", "media keys")])
        let expected = [
            RestorableGroup(
                group: PrebuiltGroups.mediaKeys, isEnabled: false,
                tooltip: "A group named “Media Keys” already exists.")
        ]
        #expect(controls.restorable == expected)
    }

    /// Input: the full list, with Function Keys and Media Keys both missing. Expected: both are listed
    /// disabled with the tooltip "Up to 16 groups.". Why: a restore needs a free place in the list, which
    /// the full list does not have.
    @Test("restore is disabled with the full-list tooltip when the list is full")
    func restoreIsDisabledWhenTheListIsFull() throws {
        let controls = try controls(fullList())
        #expect(controls.restorable.map(\.isEnabled) == [false, false])
        #expect(controls.restorable.map(\.tooltip) == ["Up to 16 groups.", "Up to 16 groups."])
    }

    /// Input: the full list whose first group is named "Media Keys". Expected: Media Keys shows
    /// "Up to 16 groups.", not the name note. Why: a restore answers a full list before a taken name
    /// (`restoreGroup`), so the sentence matches the reason the restore would give.
    @Test("the full-list tooltip wins over the name tooltip, as the restore refusal orders them")
    func fullListTooltipWinsOverTheNameTooltip() throws {
        var groups = fullList()
        groups[0] = userGroup("g1", "Media Keys")
        let controls = try controls(groups)
        #expect(controls.restorable.map(\.tooltip) == ["Up to 16 groups.", "Up to 16 groups."])
    }

    /// Input: one user group "Coding", shown read-only. Expected: both prebuilt groups are listed disabled
    /// with no tooltip. Why: read-only is not one of the restore's reasons, so it adds no sentence the user
    /// has to read.
    @Test("read-only lists the missing groups disabled and gives no tooltip")
    func readOnlyDisablesRestoreWithoutATooltip() throws {
        let controls = try controls([userGroup("coding", "Coding")], isReadOnly: true)
        #expect(controls.restorable.map(\.isEnabled) == [false, false])
        #expect(controls.restorable.map(\.tooltip) == [nil, nil])
    }

    /// Input: the shown group is Function Keys, a prebuilt group. Expected: the reset control reads
    /// "Reset Group". Why: a prebuilt group goes back to its default items (`EditSession.resetOrClear`).
    @Test("the reset control reads Reset Group for a prebuilt group")
    func resetTitleForAPrebuiltGroup() throws {
        let controls = try controls([PrebuiltGroups.functionKeys, userGroup("coding", "Coding")])
        #expect(controls.resetTitle == "Reset Group")
    }

    /// Input: the shown group is the user group "Coding". Expected: the reset control reads "Clear Group".
    /// Why: a user group is emptied, not reset, since it has no default items to go back to.
    @Test("the reset control reads Clear Group for a user group")
    func resetTitleForAUserGroup() throws {
        let controls = try controls(
            [PrebuiltGroups.functionKeys, userGroup("coding", "Coding")], layer: GroupID("coding")!)
        #expect(controls.resetTitle == "Clear Group")
    }

    /// Input: the shown group is the user group "Coding", which holds no item. Expected: the line
    /// "This group is empty. Drag items here from Hidden." Why: an empty group has to tell the user how to
    /// fill it.
    @Test("the empty-group note shows when the shown group holds no item")
    func emptyNoteShowsForAnEmptyGroup() throws {
        let controls = try controls(
            [PrebuiltGroups.functionKeys, userGroup("coding", "Coding")], layer: GroupID("coding")!)
        #expect(controls.emptyGroupNote == "This group is empty. Drag items here from Hidden.")
    }

    /// Input: Function Keys, which holds items, is shown while the user group "Coding" is empty.
    /// Expected: no note. Why: the note describes the shown group only, so an empty group that is not on
    /// screen shows none.
    @Test("the empty-group note is nil when the shown group holds items")
    func emptyNoteIsNilForAGroupWithItems() throws {
        let controls = try controls([PrebuiltGroups.functionKeys, userGroup("coding", "Coding")])
        #expect(controls.emptyGroupNote == nil)
    }

    /// Input: the group name "Coding". Expected: "Remove the group “Coding”? Its items move to Hidden.",
    /// with the name in curly quotes.
    @Test("the removal question names the group in curly quotes")
    func removalQuestionNamesTheGroupInCurlyQuotes() {
        let question = GroupControls.removalQuestion(name: "Coding")
        #expect(question == "Remove the group “Coding”? Its items move to Hidden.")
    }
}

/// The keys the group list answers: Return and Enter rename, Delete and Forward Delete remove, and
/// Option-Command with Up or Down moves the group. Every other key does nothing here.
@Suite("Group list keys")
struct GroupListKeyRuleTests {
    /// Input: Return (36) and keypad Enter (76), with no modifier. Expected: rename. Why: both keys start a
    /// rename.
    @Test("Return and keypad Enter rename with no modifier", arguments: [returnKey, keypadEnterKey])
    func returnAndEnterRenameWithNoModifier(keyCode: UInt16) {
        #expect(answer(keyCode) == .rename)
    }

    /// Input: Delete (51) and Forward Delete (117), with no modifier. Expected: remove. Why: both keys
    /// remove a group, which the confirmation sheet guards when the group holds items.
    @Test("Delete and Forward Delete remove with no modifier", arguments: [deleteKey, forwardDeleteKey])
    func deleteAndForwardDeleteRemoveWithNoModifier(keyCode: UInt16) {
        #expect(answer(keyCode) == .remove)
    }

    /// Input: Up (126) with Option and Command held. Expected: move up. Why: the chord moves the shown
    /// group one place up.
    @Test("Option-Command with Up moves the group up")
    func optionCommandUpMovesUp() {
        #expect(answer(upArrowKey, command: true, option: true) == .moveUp)
    }

    /// Input: Down (125) with Option and Command held. Expected: move down. Why: the chord moves the shown
    /// group one place down.
    @Test("Option-Command with Down moves the group down")
    func optionCommandDownMovesDown() {
        #expect(answer(downArrowKey, command: true, option: true) == .moveDown)
    }

    /// Input: Up, Down, Left and Right with no modifier. Expected: nothing. Why: a plain arrow moves the
    /// table's selection, so the group list must not take it.
    @Test(
        "plain arrows do nothing and are left to the table",
        arguments: [upArrowKey, downArrowKey, leftArrowKey, rightArrowKey])
    func plainArrowsDoNothing(keyCode: UInt16) {
        #expect(answer(keyCode) == nil)
    }

    /// Input: Up and Down with Command alone, and with Option alone. Expected: nothing. Why: the move needs
    /// both modifiers, so one of them on an arrow is not a move.
    @Test("one modifier with Up or Down does nothing")
    func aSingleModifierOnAnArrowDoesNothing() {
        for keyCode in [upArrowKey, downArrowKey] {
            #expect(answer(keyCode, command: true) == nil)
            #expect(answer(keyCode, option: true) == nil)
        }
    }

    /// Input: Left and Right with Option and Command held. Expected: nothing. Why: only Up and Down move a
    /// group, so the chord on a horizontal arrow is not a command.
    @Test("Option-Command with Left or Right does nothing")
    func optionCommandLeftAndRightDoNothing() {
        #expect(answer(leftArrowKey, command: true, option: true) == nil)
        #expect(answer(rightArrowKey, command: true, option: true) == nil)
    }

    /// Input: Return, keypad Enter, Delete and Forward Delete with Command, with Option, or with both.
    /// Expected: nothing. Why: a rename or a removal is the plain key, so a modified key cannot take a group
    /// away by accident.
    @Test("a modified Return, Enter, Delete or Forward Delete does nothing")
    func aModifiedRenameOrRemoveKeyDoesNothing() {
        #expect(answer(returnKey, command: true) == nil)
        #expect(answer(returnKey, option: true) == nil)
        #expect(answer(keypadEnterKey, command: true, option: true) == nil)
        #expect(answer(deleteKey, command: true) == nil)
        #expect(answer(deleteKey, option: true) == nil)
        #expect(answer(forwardDeleteKey, command: true) == nil)
    }

    /// Input: Escape (53), Tab (48), and the A key (0) with Option and Command held. Expected: nothing.
    /// Why: no other key is a group list command, even with the move chord.
    @Test("other keys do nothing, even with Option-Command")
    func otherKeysDoNothing() {
        #expect(answer(escapeKey) == nil)
        #expect(answer(tabKey) == nil)
        #expect(answer(0, command: true, option: true) == nil)
    }
}
