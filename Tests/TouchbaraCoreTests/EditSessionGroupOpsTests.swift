import CoreGraphics
import Testing

@testable import TouchbaraCore

/// The bar width the group operation tests use: 1200 points. A config of two or three groups draws the
/// implicit 148 point group switch, so the bar is wide enough that no edit is refused for width.
private let wideBar: CGFloat = 1200

/// A `switchGroup` button with the item id `id`, which goes to the group `target` names. A switch button is
/// an ordinary item of its group, and it names a target whether or not that target is a group of the config.
private func switchButton(_ id: String, target: GroupID) -> BarItem {
    BarItem(id: id, kind: .button(.switchGroup(target)), title: "To \(target.rawValue)")
}

/// The config the reorder tests share: the groups `a`, `b` and `c` in menu order, named "A", "B" and "C",
/// each holding one 100 point button of its own, 40 points tall, and with nothing unused.
private func abcGroups() -> ConfigDocument {
    let groups = [
        BarGroup(id: GroupID("a")!, name: "A", items: [EditFixtures.button("a-button")]),
        BarGroup(id: GroupID("b")!, name: "B", items: [EditFixtures.button("b-button")]),
        BarGroup(id: GroupID("c")!, name: "C", items: [EditFixtures.button("c-button")])
    ]
    return ConfigDocument(barHeight: 40, groups: groups, unused: [])
}

/// A session on the `a` group of `abcGroups()`, on a `wideBar` point bar. The test fails, and does not
/// crash, when the session cannot be made.
private func abcSession() throws -> EditSession {
    try EditFixtures.session(abcGroups(), layer: GroupID("a")!, width: wideBar)
}

/// The text of `count` "a" characters, the plain shape the name length rule is tested with.
private func letters(_ count: Int) -> String {
    String(repeating: "a", count: count)
}

/// The group with `id` in the draft of `session`. The test fails, and does not crash, when the draft
/// holds none.
private func group(_ id: GroupID, in session: EditSession) throws -> BarGroup {
    try #require(session.resultingConfig.groups.first { $0.id == id })
}

/// The id `outcome` added, or nil when the add was refused.
private func addedID(_ outcome: GroupAddOutcome) -> GroupID? {
    if case .added(let id) = outcome {
        return id
    }
    return nil
}

/// The group operations of the edit session: adding a group with a fresh name and a free id, renaming a
/// group without touching its id, setting its icon, and moving it in the menu order. A refused operation
/// leaves the draft exactly as it was, so every refusal below compares the session with a copy taken before
/// the call.
@Suite("Edit session group operations")
struct EditSessionGroupOpsTests {
    /// Input: the defaults, two groups, on a `wideBar` point bar, and one `addGroup()`. Expected: the add is
    /// `.added(new-group)`, the draft holds three groups, the last one is named "New Group", carries
    /// `BarGroup.defaultSymbol` and no items, the shown group is the new one, and the draft is dirty. Why: a
    /// new group joins the end of the list empty, with the first free name and id, and the session shows it
    /// so the user can fill it.
    @Test("an added group is a new empty group at the end of the list, and the session shows it")
    func addGroupAppendsAFreshlyNamedEmptyGroupAndShowsIt() throws {
        var session = try EditFixtures.session(ConfigDocument.defaults, width: wideBar)
        #expect(session.addGroup() == .added(GroupID("new-group")!))
        #expect(session.resultingConfig.groups.count == 3)
        #expect(session.resultingConfig.groups[0] == PrebuiltGroups.functionKeys)
        #expect(session.resultingConfig.groups[1] == PrebuiltGroups.mediaKeys)
        let added = try group(GroupID("new-group")!, in: session)
        #expect(added.name == GroupNaming.newGroupName)
        #expect(added.symbol == BarGroup.defaultSymbol)
        #expect(added.items.isEmpty)
        #expect(session.layer == GroupID("new-group")!)
        #expect(session.isDirty)
    }

    /// Input: the defaults, and two `addGroup()` calls. Expected: the names are "New Group" then
    /// "New Group 2", and the ids are `new-group` then `new-group-2`. Why: two groups never carry one name,
    /// and an id already taken gets the first free number, so a series of new groups is named and numbered
    /// from the start (`GroupNaming.freshName`, `GroupNaming.id`).
    @Test("a second added group gets the next name and the next free id")
    func aSecondAddGetsTheNextNameAndId() throws {
        var session = try EditFixtures.session(ConfigDocument.defaults, width: wideBar)
        #expect(session.addGroup() == .added(GroupID("new-group")!))
        #expect(session.addGroup() == .added(GroupID("new-group-2")!))
        let names = session.resultingConfig.groups.map(\.name)
        #expect(names == ["Function Keys", "Media Keys", "New Group", "New Group 2"])
    }

    /// Input: the defaults, then the `addGroup()` calls that fill the list to its limit, then one more. Expected:
    /// each fill add applies, the one past the limit is `.refused(.tooManyGroups)`, the session equals the copy
    /// taken before it, and the list still holds the limit. Why: a config holds the groups `GroupLimits.countRange`
    /// allows, so one more group is refused and nothing reaches the draft.
    @Test("the last group applies and one more is refused as tooManyGroups")
    func lastGroupAppliesAndOneMoreIsRefused() throws {
        var session = try EditFixtures.session(ConfigDocument.defaults, width: wideBar)
        let addsToFill = GroupLimits.countRange.upperBound - PrebuiltGroups.all.count
        for step in 1...addsToFill {
            #expect(addedID(session.addGroup()) != nil, "add \(step) of \(addsToFill)")
        }
        #expect(session.resultingConfig.groups.count == GroupLimits.countRange.upperBound)
        let beforeTheRefusal = session
        #expect(session.addGroup() == .refused(.tooManyGroups))
        #expect(session == beforeTheRefusal)
        #expect(session.resultingConfig.groups.count == GroupLimits.countRange.upperBound)
    }

    /// Input: one add, which makes the group `new-group` named "New Group", a rename of that group to
    /// "Notes", and a second add. Expected: the second group is named "New Group" again and gets the id
    /// `new-group-2`, because the first id is still the id of the group now named "Notes". Why: a rename
    /// never changes the id, so an id a group left behind stays taken (`GroupNaming.id`).
    @Test("a group renamed away keeps its id, so the next add skips it")
    func aGroupRenamedAwayKeepsItsIdSoTheNextAddSkipsIt() throws {
        var session = try EditFixtures.session(ConfigDocument.defaults, width: wideBar)
        let first = try #require(addedID(session.addGroup()))
        #expect(session.renameGroup(first, to: "Notes") == .applied)
        #expect(session.addGroup() == .added(GroupID("new-group-2")!))
        let second = try group(GroupID("new-group-2")!, in: session)
        #expect(second.name == GroupNaming.newGroupName)
        let renamed = try group(first, in: session)
        #expect(renamed.name == "Notes")
        #expect(session.layer == GroupID("new-group-2")!)
    }

    /// Input: the defaults whose function-keys group also holds a `switchGroup` button naming `new-group`,
    /// a group the config has none of, and one `addGroup()`. Expected: `.added(new-group-2)`. Why: a target a
    /// switch button still points at is an id the id rules reserve, so a new group cannot take it, or the
    /// button would silently change where it goes.
    @Test("an added group skips the id a switch button on a group still targets")
    func addSkipsAnIdThatASwitchButtonOnAGroupStillTargets() throws {
        let toNew = switchButton("to-new", target: GroupID("new-group")!)
        let config = EditFixtures.config(functionKeys: PrebuiltGroups.functionKeys.items + [toNew])
        var session = try EditFixtures.session(config, width: wideBar)
        #expect(session.addGroup() == .added(GroupID("new-group-2")!))
    }

    /// Input: the defaults with the same dangling `switchGroup` button in `unused`, and one `addGroup()`.
    /// Expected: `.added(new-group-2)`. Why: an item of `unused` is still in the config, so a button that
    /// waits there names its group as much as a button on a group does.
    @Test("an added group skips the id a switch button in unused still targets")
    func addSkipsAnIdThatAnUnusedSwitchButtonTargets() throws {
        let toNew = switchButton("to-new", target: GroupID("new-group")!)
        let config = EditFixtures.config(
            functionKeys: PrebuiltGroups.functionKeys.items, unused: [toNew])
        var session = try EditFixtures.session(config, width: wideBar)
        #expect(session.addGroup() == .added(GroupID("new-group-2")!))
    }

    /// Input: `ConfigDocument(groups: PrebuiltGroups.all, mainView: GroupID("new-group")!)` and one
    /// `addGroup()`. Expected: `.added(new-group-2)`. Why: the main view is a group the config names by id,
    /// so a new group has to leave that id free.
    @Test("an added group skips the id the main view names")
    func addSkipsAnIdThatMainViewNames() throws {
        let config = ConfigDocument(groups: PrebuiltGroups.all, mainView: GroupID("new-group")!)
        var session = try EditFixtures.session(config, width: wideBar)
        #expect(session.addGroup() == .added(GroupID("new-group-2")!))
    }

    /// Input: the defaults with `appMainViews` naming `new-group` for one app, and one `addGroup()`.
    /// Expected: `.added(new-group-2)`. Why: an app pin is a group the config names by id as text, so a new
    /// group has to leave that id free either.
    @Test("an added group skips the id an app pin names")
    func addSkipsAnIdThatAnAppPinNames() throws {
        let config = ConfigDocument(
            groups: PrebuiltGroups.all, appMainViews: ["com.apple.Terminal": "new-group"])
        var session = try EditFixtures.session(config, width: wideBar)
        #expect(session.addGroup() == .added(GroupID("new-group-2")!))
    }

    /// Input: a config with the two groups `a` and `b`, no prebuilt group, a switch button on `a` that names
    /// `gone`, a switch button in `unused` that names `lost`, the main view `m-view`, and two app pins, one
    /// naming `pinned` and one naming "Not An Id", which is no id. Expected: `reservedGroupIDs` is exactly
    /// `a`, `b`, `function-keys`, `media-keys`, `gone`, `lost`, `m-view`, `pinned` and `GroupID.appView`.
    /// Why: every place a config names a group is an id a new group has to leave free, the prebuilt ids
    /// always count, and an app pin that is not an id is ignored.
    @Test("the reserved ids hold every kind of reference to a group")
    func reservedIDsHoldEveryKindOfReference() throws {
        let toGone = switchButton("to-gone", target: GroupID("gone")!)
        let toLost = switchButton("to-lost", target: GroupID("lost")!)
        let config = ConfigDocument(
            groups: [
                BarGroup(id: GroupID("a")!, name: "A", items: [toGone]),
                BarGroup(id: GroupID("b")!, name: "B", items: [EditFixtures.button("only-b")])
            ],
            unused: [toLost],
            mainView: GroupID("m-view")!,
            appMainViews: ["com.apple.Terminal": "pinned", "com.apple.Calculator": "Not An Id"])
        let session = try EditFixtures.session(config, layer: GroupID("a")!, width: wideBar)
        let expected: Set<GroupID> = [
            GroupID("a")!, GroupID("b")!, PrebuiltGroups.functionKeys.id, PrebuiltGroups.mediaKeys.id,
            GroupID("gone")!, GroupID("lost")!, GroupID("m-view")!, GroupID("pinned")!, GroupID.appView
        ]
        #expect(session.reservedGroupIDs == expected)
    }

    /// Input: the defaults, which name no app view at all. Expected: `reservedGroupIDs` holds
    /// `GroupID.appView`. Why: the app view id is always reserved, so a user group named "Touchbara App
    /// View" never takes the id the app view itself is stored under.
    @Test("the reserved ids always hold the app view id")
    func reservedIDsAlwaysHoldTheAppViewID() throws {
        let session = try EditFixtures.session(ConfigDocument.defaults, width: wideBar)
        #expect(session.reservedGroupIDs.contains(GroupID.appView))
    }

    /// Input: a config of the one prebuilt group `function-keys`, a 902 point bar, a session made with
    /// `ItemDefaults.pinWidth`, then `addGroup()` and a show of the same group. Expected: before the add
    /// nothing is dropped and no switch is drawn, the add applies, and afterwards the switch is drawn and
    /// items drop. Arithmetic: with one group the room is 902 - 28 = 874 and the row of 13 buttons takes
    /// 780 + 12 gaps of 6 = 852, so nothing drops. With two groups the same row needs the 148 point switch
    /// and the 38 point pin as well, 1050 points of 874, so three buttons drop. Why: a bar of one group
    /// draws neither the switch nor the pin, and an add checks no fit at all, so it applies and the
    /// bar simply drops items.
    @Test("adding a second group to a full one group bar is allowed and drops items")
    func addingASecondGroupToAFullOneGroupBarIsAllowedAndDropsItems() throws {
        let width: CGFloat = 902
        let oneGroup = ConfigDocument(groups: [PrebuiltGroups.functionKeys])
        let made = EditSession(
            config: oneGroup, layer: PrebuiltGroups.functionKeys.id, barWidth: width,
            pinWidth: ItemDefaults.pinWidth)
        var session = try #require(made, "the config has no function-key group")
        #expect(session.droppedCount == 0)
        #expect(session.drawsGroupSwitch == false)
        #expect(session.addGroup() == .added(GroupID("new-group")!))
        #expect(session.show(PrebuiltGroups.functionKeys.id) == .applied)
        #expect(session.drawsGroupSwitch == true)
        #expect(session.droppedCount > 0)
    }

    /// Input: the defaults, and a rename of `function-keys` to "  Daily Keys  ". Expected: `.applied`, the
    /// name stored is "Daily Keys", the id is still `function-keys`, the group order and the shown group are
    /// unchanged, and the draft is dirty. Why: a name keeps the spaces inside and loses the ones at the
    /// edges, and a rename never changes the id of the group.
    @Test("a rename stores the cleaned name and keeps the id")
    func renameStoresTheCleanedNameAndKeepsTheId() throws {
        var session = try EditFixtures.session(ConfigDocument.defaults, width: wideBar)
        let keys = PrebuiltGroups.functionKeys.id
        let order = session.resultingConfig.groups.map(\.id)
        #expect(session.renameGroup(keys, to: "  Daily Keys  ") == .applied)
        let renamed = try group(keys, in: session)
        #expect(renamed.name == "Daily Keys")
        #expect(renamed.id == keys)
        #expect(session.resultingConfig.groups.map(\.id) == order)
        #expect(session.layer == keys)
        #expect(session.isDirty)
    }

    /// Input: the defaults, a rename of `function-keys` to "Coding", and a rename back to "Function Keys".
    /// Expected: `isDirty` is false and `resultingConfig` equals `original`. Why: a rename is one field of
    /// the draft, so a draft that holds the name the config started with is no change.
    @Test("a rename back to the name the config holds clears the dirty flag")
    func renamingBackClearsTheDirtyFlag() throws {
        var session = try EditFixtures.session(ConfigDocument.defaults, width: wideBar)
        let keys = PrebuiltGroups.functionKeys.id
        #expect(session.renameGroup(keys, to: "Coding") == .applied)
        #expect(session.isDirty)
        #expect(session.renameGroup(keys, to: PrebuiltGroups.functionKeys.name) == .applied)
        #expect(session.isDirty == false)
        #expect(session.resultingConfig == session.original)
    }

    /// Input: the defaults, and a rename of `function-keys` to "FUNCTION KEYS", its own name in another
    /// case. Expected: `.applied`, and the stored name is "FUNCTION KEYS". Why: the one group being renamed
    /// keeps its own name whatever the case, so a rename that only restyles it is allowed and stores that new
    /// spelling.
    @Test("a rename to the own name in another case is allowed")
    func renameToTheOwnNameInAnotherCaseIsAllowed() throws {
        var session = try EditFixtures.session(ConfigDocument.defaults, width: wideBar)
        let keys = PrebuiltGroups.functionKeys.id
        #expect(session.renameGroup(keys, to: "FUNCTION KEYS") == .applied)
        let renamed = try group(keys, in: session)
        #expect(renamed.name == "FUNCTION KEYS")
        #expect(renamed.id == keys)
    }

    /// Input: the defaults, and a rename of `function-keys` to "media KEYS", the name of the media-keys
    /// group in another case. Expected: `.refused(.nameTaken)`, and the session equals the copy taken before
    /// the call. Why: two groups may not carry one name in another spelling of its case, the reading
    /// `ConfigDocument` uses when it reads a file, so the field and the reader agree on which name is taken.
    @Test("a rename to another group's name in another case is refused as nameTaken")
    func renameToAnotherGroupsNameIgnoringCaseIsRefused() throws {
        var session = try EditFixtures.session(ConfigDocument.defaults, width: wideBar)
        let keys = PrebuiltGroups.functionKeys.id
        let before = session
        #expect(session.renameGroup(keys, to: "media KEYS") == .refused(.nameTaken))
        #expect(session == before)
        #expect(session.isDirty == false)
    }

    /// Input: the defaults, and a rename of `function-keys` to "" and then to "  \t ", spaces and a tab
    /// only. Expected: both are `.refused(.nameEmpty)`, and the session equals the copy taken before each
    /// call. Why: a group always shows a name, so text with nothing in it, once the control characters are
    /// dropped and the edges are trimmed, is refused (`GroupNaming.cleaned`).
    @Test("a rename to an empty or a blank name is refused as nameEmpty")
    func renameToAnEmptyOrBlankNameIsRefused() throws {
        var session = try EditFixtures.session(ConfigDocument.defaults, width: wideBar)
        let keys = PrebuiltGroups.functionKeys.id
        let before = session
        #expect(session.renameGroup(keys, to: "") == .refused(.nameEmpty))
        #expect(session == before)
        #expect(session.renameGroup(keys, to: "  \t ") == .refused(.nameEmpty))
        #expect(session == before)
    }

    /// Input: the defaults, a rename of `function-keys` to 25 "a" characters, and then to 24. Expected: 25
    /// characters is `.refused(.nameTooLong)` and the session equals the copy taken before the call, while 24
    /// is `.applied` and the stored name has 24 characters. Why: `GroupLimits.nameLengthRange` is 1 to 24
    /// characters, counted after the text is cleaned.
    @Test("a name of 25 characters is refused as nameTooLong, and 24 characters is applied")
    func renameToAnOverlongNameIsRefusedAndTwentyFourCharactersAreAccepted() throws {
        var session = try EditFixtures.session(ConfigDocument.defaults, width: wideBar)
        let keys = PrebuiltGroups.functionKeys.id
        let before = session
        #expect(session.renameGroup(keys, to: letters(25)) == .refused(.nameTooLong))
        #expect(session == before)
        #expect(session.renameGroup(keys, to: letters(24)) == .applied)
        let renamed = try group(keys, in: session)
        #expect(renamed.name.count == GroupLimits.nameLengthRange.upperBound)
    }

    /// Input: the defaults, and a rename of the id `no-such-group`, which the config has no group with, to
    /// the empty name. Expected: `.refused(.unknownGroup)`, and the session equals the copy taken before the
    /// call. Why: the group is looked up first, so a name problem of a group the config has none of is never
    /// reported, and the user is told which of the two is wrong.
    @Test("a rename of an unknown group is refused before the name is checked")
    func renameOfAnUnknownGroupIsRefusedBeforeTheNameIsChecked() throws {
        var session = try EditFixtures.session(ConfigDocument.defaults, width: wideBar)
        let before = session
        #expect(session.renameGroup(GroupID("no-such-group")!, to: "") == .refused(.unknownGroup))
        #expect(session == before)
        #expect(session.isDirty == false)
    }

    /// Input: the defaults, and `setSymbol("star", of: media-keys)`. Expected: `.applied`, that group's
    /// symbol is "star", while its name, its id and its items are unchanged, the other group is unchanged,
    /// and the draft is dirty. Why: the icon is one field of one group, so an edit of it touches nothing
    /// else.
    @Test("setting the symbol changes only the icon of the group")
    func setSymbolChangesOnlyTheIcon() throws {
        var session = try EditFixtures.session(ConfigDocument.defaults, width: wideBar)
        let media = PrebuiltGroups.mediaKeys.id
        #expect(session.setSymbol("star", of: media) == .applied)
        let changed = try group(media, in: session)
        #expect(changed.symbol == "star")
        #expect(changed.name == PrebuiltGroups.mediaKeys.name)
        #expect(changed.id == media)
        #expect(changed.items == PrebuiltGroups.mediaKeys.items)
        #expect(session.resultingConfig.groups.first == PrebuiltGroups.functionKeys)
        #expect(session.isDirty)
    }

    /// Input: the defaults, `setSymbol("star", of: media-keys)`, then `setSymbol("music.note", of:
    /// media-keys)`, the symbol the prebuilt media-keys group carries. Expected: not dirty, and
    /// `resultingConfig` equals `original`. Why: a session is dirty only where the draft differs from the
    /// config it started from, so an icon put back is no change.
    @Test("setting the symbol back to the old icon clears the dirty flag")
    func setSymbolBackToTheOldIconClearsTheDirtyFlag() throws {
        var session = try EditFixtures.session(ConfigDocument.defaults, width: wideBar)
        let media = PrebuiltGroups.mediaKeys.id
        #expect(session.setSymbol("star", of: media) == .applied)
        #expect(session.isDirty)
        #expect(session.setSymbol("music.note", of: media) == .applied)
        #expect(session.isDirty == false)
        #expect(session.resultingConfig == session.original)
    }

    /// Input: the defaults, and `setSymbol("star", of: no-such-group)`, an id the config has no group with.
    /// Expected: `.refused(.unknownGroup)`, and the session equals the copy taken before the call. Why: an
    /// icon belongs to a group of the config, so an id that is no group of it is refused, and nothing reaches
    /// the draft.
    @Test("setting the symbol of an unknown group is refused")
    func setSymbolOnAnUnknownGroupIsRefused() throws {
        var session = try EditFixtures.session(ConfigDocument.defaults, width: wideBar)
        let before = session
        #expect(session.setSymbol("star", of: GroupID("no-such-group")!) == .refused(.unknownGroup))
        #expect(session == before)
        #expect(session.isDirty == false)
    }

    /// Input: the three groups `a`, `b` and `c` with `a` shown, and `moveGroup(a, to: 2)`. Expected:
    /// `.applied`, the order is `b`, `c`, `a`, and the shown group is still `a`. Why: the index is the place
    /// the group ends at among all groups, and a move never changes which group the popup shows.
    @Test("moving the first group to the end leaves the shown group alone")
    func moveFirstGroupToTheEnd() throws {
        var session = try abcSession()
        #expect(session.moveGroup(GroupID("a")!, to: 2) == .applied)
        let ids = session.resultingConfig.groups.map(\.id)
        #expect(ids == [GroupID("b")!, GroupID("c")!, GroupID("a")!])
        #expect(session.layer == GroupID("a")!)
    }

    /// Input: the three groups `a`, `b` and `c` with `a` shown, and `moveGroup(c, to: 0)`. Expected:
    /// `.applied`, the order `c`, `a`, `b`, and the shown group is still `a`. Why: the index is the place the
    /// group ends at, so index 0 puts the last group in front of the list, which is the order the menu shows
    /// the groups in, and the moved group does not become the shown one.
    @Test("moving the last group to the front puts it first")
    func moveLastGroupToTheFront() throws {
        var session = try abcSession()
        #expect(session.moveGroup(GroupID("c")!, to: 0) == .applied)
        let ids = session.resultingConfig.groups.map(\.id)
        #expect(ids == [GroupID("c")!, GroupID("a")!, GroupID("b")!])
        #expect(session.layer == GroupID("a")!)
    }

    /// Input: the three groups `a`, `b` and `c`, and `moveGroup(b, to: 1)`, the place `b` already holds.
    /// Expected: `.applied` and `isDirty` is false. Why: a move that lands a group where it already is
    /// changes no field of the draft, so it is no change, and it is applied so one call gives one answer.
    @Test("a move to the place the group already holds changes nothing")
    func moveToTheGroupsOwnPlaceChangesNothing() throws {
        var session = try abcSession()
        #expect(session.moveGroup(GroupID("b")!, to: 1) == .applied)
        #expect(session.isDirty == false)
        let ids = session.resultingConfig.groups.map(\.id)
        #expect(ids == [GroupID("a")!, GroupID("b")!, GroupID("c")!])
    }

    /// Input: the three groups `a`, `b` and `c`, and moves of `a` to index 3 and to index -1. Expected: both
    /// `.refused(.invalidIndex)`, and the session equals the copy taken before both calls. Why: with three
    /// groups the places are 0 to 2, the same meaning a move of an item has, so a place past the last one and
    /// a place before the first are refused.
    @Test("a move to an index out of range is refused as invalidIndex")
    func moveToAnIndexOutOfRangeIsRefused() throws {
        var session = try abcSession()
        let last = session.resultingConfig.groups.count - 1
        let before = session
        #expect(session.moveGroup(GroupID("a")!, to: last + 1) == .refused(.invalidIndex))
        #expect(session.moveGroup(GroupID("a")!, to: -1) == .refused(.invalidIndex))
        #expect(session == before)
        #expect(session.isDirty == false)
    }

    /// Input: the three groups `a`, `b` and `c`, and a move of `no-such-group`, an id the config has no group
    /// with. Expected: `.refused(.unknownGroup)`, and the session equals the copy taken before the call.
    /// Why: only a group of the config can be moved in its own list.
    @Test("a move of an unknown group is refused")
    func moveOfAnUnknownGroupIsRefused() throws {
        var session = try abcSession()
        let before = session
        #expect(session.moveGroup(GroupID("no-such-group")!, to: 0) == .refused(.unknownGroup))
        #expect(session == before)
        #expect(session.isDirty == false)
    }

    /// Input: the three groups `a`, `b` and `c`, a `GroupModeState` with `c` selected, and
    /// `moveGroup(b, to: 2)`. Expected: `nextGroup(in: ids)` is `a` before the move and `b` after it, where
    /// `ids` are the group ids of the draft. Why: the group fn steps to is the group after the shown one in
    /// menu order, wrapping, so the order a reorder writes is the order the switch and fn follow.
    @Test("the group fn steps to follows the new group order")
    func theSwitchStepFollowsTheNewGroupOrder() throws {
        var session = try abcSession()
        let state = GroupModeState(selected: GroupID("c")!)
        let beforeMove = session.resultingConfig.groups.map(\.id)
        #expect(state.nextGroup(in: beforeMove) == GroupID("a")!)
        #expect(session.moveGroup(GroupID("b")!, to: 2) == .applied)
        let afterMove = session.resultingConfig.groups.map(\.id)
        #expect(state.nextGroup(in: afterMove) == GroupID("b")!)
    }

    /// Input: the three groups `a`, `b` and `c`, each holding one button of its own, and
    /// `moveGroup(a, to: 2)`. Expected: `.applied`, the order `b`, `c`, `a`, and each group still holding its
    /// own button. Why: a move reorders the groups alone, so no item changes group, is lost, or is copied to
    /// another group.
    @Test("a move keeps the items of every group")
    func movingAGroupKeepsItsItems() throws {
        var session = try abcSession()
        #expect(session.moveGroup(GroupID("a")!, to: 2) == .applied)
        let ids = session.resultingConfig.groups.map(\.id)
        #expect(ids == [GroupID("b")!, GroupID("c")!, GroupID("a")!])
        for id in [GroupID("a")!, GroupID("b")!, GroupID("c")!] {
            let kept = try group(id, in: session)
            #expect(kept.items == [EditFixtures.button("\(id.rawValue)-button")])
        }
    }

    /// Input: the defaults, then one add, a rename of the new group to "Coding", its symbol set to "hammer",
    /// and a move of it to index 0. Expected: `resultingConfig.encoded()` reads back, with
    /// `ConfigParser.parse`, as the very document the draft holds, and the new group leads the list. Why: a
    /// group the session added, renamed, given a new icon and reordered is written and read back whole, so a
    /// save keeps what the user did.
    @Test("a session with an add, a rename, a symbol and a move encodes and reads back")
    func aSessionWithAddRenameSymbolAndMoveEncodesAndReadsBack() throws {
        var session = try EditFixtures.session(ConfigDocument.defaults, width: wideBar)
        let added = try #require(addedID(session.addGroup()))
        #expect(session.renameGroup(added, to: "Coding") == .applied)
        #expect(session.setSymbol("hammer", of: added) == .applied)
        #expect(session.moveGroup(added, to: 0) == .applied)
        let data = try session.resultingConfig.encoded()
        let decoded = try #require(ConfigFixtures.document(ConfigParser.parse(data)))
        #expect(decoded == session.resultingConfig)
        let ids = session.resultingConfig.groups.map(\.id)
        #expect(ids.first == added)
    }
}
