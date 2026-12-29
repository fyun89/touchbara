import CoreGraphics
import Testing

@testable import TouchbaraCore

/// The bar width the removal tests use: 1200 points. A config of two or more groups draws the implicit
/// 148 point group switch, so the bar is wide enough that no edit is refused for width.
private let removalBar: CGFloat = 1200

/// The config the removal tests share: the groups `a`, `b` and `c` in menu order, named "A", "B" and "C",
/// each holding one 100 point button of its own, and nothing unused unless a test asks for it. The main
/// view and the app pins name the groups the bar opens and the apps pin, so a test can check that a
/// removal drops only the views the group it took away was.
private func trioConfig(
    mainView: GroupID? = nil, appMainViews: [String: String] = [:], unused: [BarItem] = []
) -> ConfigDocument {
    let groups = [
        BarGroup(id: GroupID("a")!, name: "A", items: [EditFixtures.button("a-button")]),
        BarGroup(id: GroupID("b")!, name: "B", items: [EditFixtures.button("b-button")]),
        BarGroup(id: GroupID("c")!, name: "C", items: [EditFixtures.button("c-button")])
    ]
    return ConfigDocument(
        barHeight: 40, groups: groups, unused: unused, mainView: mainView, appMainViews: appMainViews)
}

/// A session on the `layer` group of `trioConfig()`, on a `removalBar` point bar. The test fails, and does
/// not crash, when the session cannot be made.
private func trioSession(layer: GroupID = GroupID("a")!) throws -> EditSession {
    try EditFixtures.session(trioConfig(), layer: layer, width: removalBar)
}

/// A session on the first group of `config`, on a `removalBar` point bar. The test fails, and does not
/// crash, when the config holds no group or when the session cannot be made.
private func firstGroupSession(_ config: ConfigDocument) throws -> EditSession {
    let first = try #require(config.groups.first, "the config holds no group")
    return try EditFixtures.session(config, layer: first.id, width: removalBar)
}

/// A session on a config of the one prebuilt group `function-keys`, on a `removalBar` point bar: the draft
/// a removal has no second group to fall back on.
private func oneGroupSession() throws -> EditSession {
    try firstGroupSession(ConfigDocument(groups: [PrebuiltGroups.functionKeys]))
}

/// A `switchGroup` button with the item id `id`, which goes to the group `target` names. A switch button is
/// an ordinary item of its group, and a custom one, so the keep rule keeps it like any other item.
private func switchButton(_ id: String, target: GroupID) -> BarItem {
    BarItem(id: id, kind: .button(.switchGroup(target)), title: "To \(target.rawValue)")
}

/// The group with `id` in the draft of `session`. The test fails, and does not crash, when the draft holds
/// no group with that id.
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

/// The full list of groups, `g1` up to the most a config holds (`GroupLimits.countRange`), each named "G1" and up
/// and holding one 100 point button of its own, which leaves no place for a restored group.
private func fullListOfGroups() -> [BarGroup] {
    (1...GroupLimits.countRange.upperBound).map { number in
        let id = "g\(number)"
        return BarGroup(id: GroupID(id)!, name: "G\(number)", items: [EditFixtures.button("\(id)-button")])
    }
}

/// The full list of `fullListOfGroups()` where the first group carries the id and the name of the prebuilt
/// media-keys group and the second is named "Function Keys": a draft that is full, holds a prebuilt group
/// id, and holds a prebuilt group name.
private func fullListHoldingAPrebuiltIDAndName() -> [BarGroup] {
    let heldByMediaKeys = BarGroup(
        id: PrebuiltGroups.mediaKeys.id, name: PrebuiltGroups.mediaKeys.name,
        items: [EditFixtures.button("m-button")])
    let namedFunctionKeys = BarGroup(
        id: GroupID("g2")!, name: PrebuiltGroups.functionKeys.name,
        items: [EditFixtures.button("g2-button")])
    var groups = fullListOfGroups()
    groups[0] = heldByMediaKeys
    groups[1] = namedFunctionKeys
    return groups
}

/// A document of the three groups `a`, `b` and `c`, with the main view `mainView` and the app pins
/// `pins`, and nothing else set unless a test asks for another value.
private func viewDocument(
    mainView: GroupID?, pins: [String: String], unused: [BarItem] = [],
    appViewsTakeOver: Bool = ConfigDocument.defaultAppViewsTakeOver,
    returnSeconds: Int = ConfigDocument.defaultReturnSeconds
) -> ConfigDocument {
    ConfigDocument(
        groups: trioConfig().groups, unused: unused, mainView: mainView, appMainViews: pins,
        appViewsTakeOver: appViewsTakeOver, returnSeconds: returnSeconds)
}

/// The prebuilt media-keys group with a custom button appended to its row, since a group of a file may
/// hold custom items beside the prebuilt ones.
private func mediaKeysWithCustomItem() -> BarGroup {
    BarGroup(
        id: PrebuiltGroups.mediaKeys.id, name: PrebuiltGroups.mediaKeys.name,
        symbol: PrebuiltGroups.mediaKeys.symbol,
        items: PrebuiltGroups.mediaKeys.items + [EditFixtures.button("extra")])
}

/// The trio with a `switchGroup` button to `b` on the group `a`, so a sample of the sweep holds a switch
/// button to another group of the same config.
private func trioWithSwitchToB() -> ConfigDocument {
    let onA = [EditFixtures.button("a-button"), switchButton("to-b", target: GroupID("b")!)]
    let groups = [
        BarGroup(id: GroupID("a")!, name: "A", items: onA),
        BarGroup(id: GroupID("b")!, name: "B", items: [EditFixtures.button("b-button")]),
        BarGroup(id: GroupID("c")!, name: "C", items: [EditFixtures.button("c-button")])
    ]
    return ConfigDocument(barHeight: 40, groups: groups)
}

/// The four configs the sweep runs over: the defaults, the plain trio, the trio with a switch button to
/// `b` on `a`, and the two prebuilt groups where the media group also holds a custom item, with one
/// custom item unused.
private func sweepSamples() -> [ConfigDocument] {
    [
        ConfigDocument.defaults,
        trioConfig(),
        trioWithSwitchToB(),
        ConfigDocument(
            groups: [PrebuiltGroups.functionKeys, mediaKeysWithCustomItem()],
            unused: [EditFixtures.button("old")])
    ]
}

/// The items of `sample` whose loss would be a lost definition: every item that is no spacer and no
/// built-in, since a spacer is never kept and a built-in comes back from the defaults (`EditRules`).
private func definitionsOf(_ sample: ConfigDocument) -> [BarItem] {
    let held = sample.groups.flatMap(\.items) + sample.unused
    return held.filter { $0.kind != .spacer && !EditRules.isBuiltIn($0) }
}

/// One step of the sweep: every definition of the sample is still in the draft, on a group or in unused,
/// and the draft still encodes. The story names the sample and the group and the step names what the step
/// did, so a failure says exactly where a definition went.
///
/// - Parameters:
///   - definitions: the items of the sample whose loss would be a lost definition.
///   - session: the draft after the step.
///   - step: what the step did.
///   - story: the sample number and the group the step ran on.
private func expectStepKeepsEveryDefinition(
    _ definitions: [BarItem], in session: EditSession, step: String, story: String
) {
    let held = session.resultingConfig.groups.flatMap(\.items) + session.resultingConfig.unused
    let lost = definitions.filter { item in !held.contains(item) }
    #expect(lost.isEmpty, "\(story), \(step): lost \(lost.map(\.id))")
    let bytes = try? session.resultingConfig.encoded()
    #expect(bytes != nil, "\(story), \(step): the draft does not encode")
}

/// The group edits of removing a group and of restoring a prebuilt group: what a removal takes out of the
/// list, which of its items are kept in unused, what it does to the shown group and to the views that name
/// it, and the refusals a restore has to answer with. A refused edit leaves the draft exactly as it was,
/// so every refusal below compares the session with a copy taken before the call.
@Suite("Edit session group removal")
struct EditSessionGroupRemovalTests {
    /// Input: the defaults, which hold two groups, and a config of the one group `function-keys`.
    /// Expected: `canRemoveGroup` is true on the defaults and false on the one-group config. Why: a config
    /// holds the groups `GroupLimits.countRange` allows, so a group may be taken away only while more than
    /// the first one, `GroupLimits.countRange.lowerBound`, is left.
    @Test("a group may be removed with two groups and not with one")
    func canRemoveIsTrueWithTwoGroupsAndFalseWithOne() throws {
        let twoGroups = try EditFixtures.session(ConfigDocument.defaults, width: removalBar)
        let oneGroup = try oneGroupSession()
        #expect(twoGroups.canRemoveGroup == true)
        #expect(oneGroup.canRemoveGroup == false)
    }

    /// Input: the trio, then one `addGroup()`, which adds an empty group, and one id the config has no
    /// group with. Expected: `a`, which holds one button, needs a confirmation, the empty group does not,
    /// and the unknown id does not. Why: the confirmation asks what would be lost, and a group with no
    /// item loses nothing.
    @Test("only a group that holds items needs a confirmation before it is removed")
    func removalNeedsConfirmationOnlyForAGroupWithItems() throws {
        var session = try trioSession()
        #expect(session.removalNeedsConfirmation(GroupID("a")!) == true)
        let added = try #require(addedID(session.addGroup()), "the add of the empty group was refused")
        #expect(session.removalNeedsConfirmation(added) == false)
        #expect(session.removalNeedsConfirmation(GroupID("no-such-group")!) == false)
    }

    /// Input: the defaults, the trio, which holds no prebuilt group, and a config of the prebuilt
    /// media-keys group and the group `a`. Expected: nothing to restore, then `PrebuiltGroups.all`, then
    /// only the prebuilt function-keys group. Why: a restore offers the prebuilt groups the draft holds
    /// none of, in the menu order of `PrebuiltGroups.all`.
    @Test("the restorable groups are the prebuilt groups the draft has none of, in prebuilt order")
    func restorableListsTheMissingPrebuiltGroupsInPrebuiltOrder() throws {
        let defaults = try EditFixtures.session(ConfigDocument.defaults, width: removalBar)
        #expect(defaults.restorablePrebuiltGroups.isEmpty)
        let trio = try trioSession()
        #expect(trio.restorablePrebuiltGroups == PrebuiltGroups.all)
        let groupA = trioConfig().groups[0]
        let half = try firstGroupSession(ConfigDocument(groups: [PrebuiltGroups.mediaKeys, groupA]))
        #expect(half.restorablePrebuiltGroups == [PrebuiltGroups.functionKeys])
    }

    /// Input: the trio on `a`, and `removeGroup(b)`. Expected: `.applied`, the ids are `a` and `c` in
    /// their order, and the draft is dirty. Why: a removal takes the group out of the list and leaves the
    /// order of the groups it does not touch as it was.
    @Test("removing a group takes it out of the list and keeps the order of the others")
    func removeTakesTheGroupOutAndKeepsTheOthersInOrder() throws {
        var session = try trioSession()
        #expect(session.removeGroup(GroupID("b")!) == .applied)
        let ids = session.resultingConfig.groups.map(\.id)
        #expect(ids == [GroupID("a")!, GroupID("c")!])
        #expect(session.isDirty)
    }

    /// Input: a config of the one group `function-keys`, and `removeGroup(function-keys)`. Expected:
    /// `.refused(.lastGroup)`, and the session equals the copy taken before the call. Why: a config holds
    /// at least one group, so the last group may never be taken away (`GroupLimits.countRange`).
    @Test("removing the last group is refused as lastGroup")
    func removingTheLastGroupIsRefused() throws {
        var session = try oneGroupSession()
        let before = session
        #expect(session.removeGroup(PrebuiltGroups.functionKeys.id) == .refused(.lastGroup))
        #expect(session == before)
        #expect(session.isDirty == false)
    }

    /// Input: the trio, and the one-group config, each asked to remove the id `no-such-group`. Expected:
    /// `.refused(.unknownGroup)` both times, and each session equals its copy. Why: the group is looked up
    /// first, so an id that is no group of the config is reported as unknown even where the group count
    /// would refuse the removal as well.
    @Test("removing an unknown group is refused before the last group rule")
    func removeOfAnUnknownGroupIsRefused() throws {
        var trio = try trioSession()
        let cleanTrio = trio
        #expect(trio.removeGroup(GroupID("no-such-group")!) == .refused(.unknownGroup))
        #expect(trio == cleanTrio)
        var only = try oneGroupSession()
        let cleanOnly = only
        #expect(only.removeGroup(GroupID("no-such-group")!) == .refused(.unknownGroup))
        #expect(only == cleanOnly)
    }

    /// Input: the trio on `b`, which sits in the middle, and the trio on `a`, which sits first, each with
    /// its own shown group removed. Expected: the shown group becomes `c` in the first case and `b` in the
    /// second. Why: a removal leaves the bar nothing to show where the group was, so it shows the group
    /// that now sits at the place the removed group held.
    @Test("removing the shown group shows the group now at its place")
    func removingTheShownGroupShowsTheOneNowAtItsIndex() throws {
        var middle = try trioSession(layer: GroupID("b")!)
        #expect(middle.removeGroup(GroupID("b")!) == .applied)
        #expect(middle.layer == GroupID("c")!)
        var first = try trioSession()
        #expect(first.removeGroup(GroupID("a")!) == .applied)
        #expect(first.layer == GroupID("b")!)
    }

    /// Input: the trio on `c`, the last group, and `removeGroup(c)`. Expected: `.applied` and the shown
    /// group is `b`, the new last group. Why: there is no group behind the removed one at the last place,
    /// so the shown group falls back to the end of the shortened list.
    @Test("removing the shown last group shows the new last group")
    func removingTheShownLastGroupShowsTheNewLastGroup() throws {
        var session = try trioSession(layer: GroupID("c")!)
        #expect(session.removeGroup(GroupID("c")!) == .applied)
        #expect(session.layer == GroupID("b")!)
    }

    /// Input: the trio on `a` with `c` removed, and the trio on `c` with `a` removed. Expected: `a` is
    /// still shown in the first case and `c` in the second. Why: only a removal of the shown group moves
    /// what the popup shows, so a removal of another group leaves the shown group alone.
    @Test("removing another group leaves the shown group alone")
    func removingAnotherGroupLeavesTheShownGroupAlone() throws {
        var first = try trioSession()
        #expect(first.removeGroup(GroupID("c")!) == .applied)
        #expect(first.layer == GroupID("a")!)
        var last = try trioSession(layer: GroupID("c")!)
        #expect(last.removeGroup(GroupID("a")!) == .applied)
        #expect(last.layer == GroupID("c")!)
    }

    /// Input: the trio with the custom button `old` already unused, and `removeGroup(b)`. Expected:
    /// `.applied` and unused is `old` and then the button `b-button` of the removed group. Why: a custom
    /// item of the removed group is kept in `unused`, appended after the items that were already there, in
    /// the order of the group (`EditRules.keep`).
    @Test("a custom item of the removed group goes to unused behind what is already there")
    func aCustomItemOfTheRemovedGroupGoesToUnused() throws {
        var session = try firstGroupSession(trioConfig(unused: [EditFixtures.button("old")]))
        #expect(session.removeGroup(GroupID("b")!) == .applied)
        let expected = [EditFixtures.button("old"), EditFixtures.button("b-button")]
        #expect(session.resultingConfig.unused == expected)
    }

    /// Input: the groups `a` and `b`, both holding the equal button `shared`, and `c` holding a button of
    /// its own, and `removeGroup(b)`. Expected: `.applied`, unused is empty, and `a` still holds `shared`.
    /// Why: an item that stays on another group is not kept (`EditRules.isKept`), so the same item is never
    /// drawn twice on the bar.
    @Test("an item the removed group shares with another group is not put into unused")
    func aCustomItemAlsoOnAnotherGroupIsNotDuplicatedIntoUnused() throws {
        let shared = EditFixtures.button("shared")
        let groups = [
            BarGroup(id: GroupID("a")!, name: "A", items: [shared]),
            BarGroup(id: GroupID("b")!, name: "B", items: [shared]),
            BarGroup(id: GroupID("c")!, name: "C", items: [EditFixtures.button("c-button")])
        ]
        var session = try firstGroupSession(ConfigDocument(groups: groups))
        #expect(session.removeGroup(GroupID("b")!) == .applied)
        #expect(session.resultingConfig.unused.isEmpty)
        #expect(try group(GroupID("a")!, in: session).items == [shared])
    }

    /// Input: the groups `a` and `tools`, where `tools` holds a spacer, the custom button `x` and the
    /// built-in F1 of the prebuilt function-keys row, and `tools` removed. Then the defaults with
    /// `function-keys` removed. Expected: unused is exactly `x` in the first case, and empty in the
    /// second. Why: a spacer is never kept and a built-in comes back from the defaults, so neither is a
    /// definition the user could lose (`EditRules.isKept`).
    @Test("the spacers and the built-ins of the removed group are not kept")
    func spacersAndBuiltInsOfTheRemovedGroupAreNotKept() throws {
        let custom = EditFixtures.button("x")
        let builtIn = PrebuiltGroups.functionKeys.items[1]
        let groups = [
            BarGroup(id: GroupID("a")!, name: "A", items: [EditFixtures.button("a-button")]),
            BarGroup(
                id: GroupID("tools")!, name: "Tools",
                items: [EditFixtures.spacer("gap"), custom, builtIn])
        ]
        var session = try firstGroupSession(ConfigDocument(groups: groups))
        #expect(session.removeGroup(GroupID("tools")!) == .applied)
        #expect(session.resultingConfig.unused == [custom])
        var defaults = try EditFixtures.session(ConfigDocument.defaults, width: removalBar)
        #expect(defaults.removeGroup(PrebuiltGroups.functionKeys.id) == .applied)
        #expect(defaults.resultingConfig.unused.isEmpty)
    }

    /// Input: the trio where the group `b` also holds a `switchGroup` button to `b` itself, and
    /// `removeGroup(b)`. Expected: `.applied` and unused holds that switch button. Why: a switch button is
    /// an ordinary custom item, so it is kept even when the group it names is the group being removed.
    @Test("a switch button to the group being removed is kept in unused")
    func aSwitchButtonToTheRemovedGroupItselfIsKept() throws {
        let toB = switchButton("to-b", target: GroupID("b")!)
        let groups = [
            BarGroup(id: GroupID("a")!, name: "A", items: [EditFixtures.button("a-button")]),
            BarGroup(id: GroupID("b")!, name: "B", items: [EditFixtures.button("b-button"), toB]),
            BarGroup(id: GroupID("c")!, name: "C", items: [EditFixtures.button("c-button")])
        ]
        var session = try firstGroupSession(ConfigDocument(groups: groups))
        #expect(session.removeGroup(GroupID("b")!) == .applied)
        #expect(session.resultingConfig.unused.contains(toB))
    }

    /// Input: the trio where the group `a` holds a `switchGroup` button to `b` beside its own button, and
    /// `removeGroup(b)`. Expected: `.applied`, the group `a` still holds the switch button, and unused
    /// does not. Why: the button is on another group, so the keep rule leaves it where it is and never
    /// copies it into unused (`EditRules.isKept`).
    @Test("a switch button on another group to the removed group stays where it is")
    func otherGroupsSwitchButtonsToTheRemovedGroupStayOnTheirGroup() throws {
        let toB = switchButton("to-b", target: GroupID("b")!)
        let groups = [
            BarGroup(id: GroupID("a")!, name: "A", items: [EditFixtures.button("a-button"), toB]),
            BarGroup(id: GroupID("b")!, name: "B", items: [EditFixtures.button("b-button")]),
            BarGroup(id: GroupID("c")!, name: "C", items: [EditFixtures.button("c-button")])
        ]
        var session = try firstGroupSession(ConfigDocument(groups: groups))
        #expect(session.removeGroup(GroupID("b")!) == .applied)
        #expect(try group(GroupID("a")!, in: session).items.contains(toB))
        #expect(session.resultingConfig.unused.contains(toB) == false)
    }

    /// Input: the trio with the main view `b`, and `b` removed, then the trio with the main view `a` and
    /// the same removal. Expected: the main view is nil in the first case and still `a` in the second.
    /// Why: a main view that names the removed group is no group of the config, so it goes, while a view
    /// that names another group is untouched.
    @Test("removing the group the main view names clears the main view")
    func removingTheMainViewGroupClearsMainView() throws {
        var onB = try firstGroupSession(trioConfig(mainView: GroupID("b")!))
        #expect(onB.removeGroup(GroupID("b")!) == .applied)
        #expect(onB.resultingConfig.mainView == nil)
        var onA = try firstGroupSession(trioConfig(mainView: GroupID("a")!))
        #expect(onA.removeGroup(GroupID("b")!) == .applied)
        #expect(onA.resultingConfig.mainView == GroupID("a")!)
    }

    /// Input: the trio with the app pins "com.x" to `b`, "com.y" to `a` and "com.z" to
    /// `GroupID.appView.rawValue`, and `removeGroup(b)`. Expected: the pins are exactly "com.y" to `a` and
    /// "com.z" to the app view. Why: a pin to the removed group goes, and a pin to the app view never
    /// goes, since the app view is no group of the config and is never removed.
    @Test("removing a group drops the app pins to it and keeps the other pins")
    func removingAGroupDropsAppPinsToItAndKeepsTheOthers() throws {
        let pins = ["com.x": "b", "com.y": "a", "com.z": GroupID.appView.rawValue]
        var session = try firstGroupSession(trioConfig(appMainViews: pins))
        #expect(session.removeGroup(GroupID("b")!) == .applied)
        let expected = ["com.y": "a", "com.z": GroupID.appView.rawValue]
        #expect(session.resultingConfig.appMainViews == expected)
    }

    /// Input: the defaults on `function-keys`, `removeGroup(function-keys)` and then
    /// `restoreGroup(function-keys)`. Expected: the removal applies, the restorable groups are the
    /// function-keys group, the restore applies, the group ids are `media-keys` and then `function-keys`,
    /// the restored group equals `PrebuiltGroups.functionKeys`, the shown group is it, unused is empty, and
    /// nothing is left to restore. Why: a removed prebuilt group comes back whole at the end of the list,
    /// with the id, the name, the icon and the items it ships with, and the session shows it at once.
    @Test("removing and then restoring function-keys gives the default group back at the end")
    func removeThenRestoreOfFunctionKeysGivesTheDefaultGroupBack() throws {
        let keys = PrebuiltGroups.functionKeys.id
        var session = try EditFixtures.session(ConfigDocument.defaults, width: removalBar)
        #expect(session.removeGroup(keys) == .applied)
        #expect(session.restorablePrebuiltGroups == [PrebuiltGroups.functionKeys])
        #expect(session.restoreGroup(keys) == .applied)
        let ids = session.resultingConfig.groups.map(\.id)
        #expect(ids == [PrebuiltGroups.mediaKeys.id, keys])
        #expect(try group(keys, in: session) == PrebuiltGroups.functionKeys)
        #expect(session.layer == keys)
        #expect(session.resultingConfig.unused.isEmpty)
        #expect(session.restorablePrebuiltGroups.isEmpty)
    }

    /// Input: the trio, and `restoreGroup(a)` plus `restoreGroup(no-such-group)`. Expected: both
    /// `.refused(.notPrebuilt)`, and the session equals the copy taken before both calls. Why: a restore
    /// puts back a prebuilt group, so an id that is no prebuilt group has nothing to restore, whichever of
    /// the two ids it is.
    @Test("restoring an id that is no prebuilt group is refused as notPrebuilt")
    func restoreOfANonPrebuiltIdIsRefused() throws {
        var session = try trioSession()
        let before = session
        #expect(session.restoreGroup(GroupID("a")!) == .refused(.notPrebuilt))
        #expect(session == before)
        #expect(session.restoreGroup(GroupID("no-such-group")!) == .refused(.notPrebuilt))
        #expect(session == before)
    }

    /// Input: the defaults, and `restoreGroup(function-keys)`, which the draft already holds. Expected:
    /// `.refused(.alreadyPresent)`, and the session equals the copy taken before the call. Why: a group is
    /// restored into the config only when the config has none of it, so a group that is there stays as it
    /// is rather than being copied a second time.
    @Test("restoring a group the draft already holds is refused as alreadyPresent")
    func restoreOfAGroupThatIsPresentIsRefused() throws {
        var session = try EditFixtures.session(ConfigDocument.defaults, width: removalBar)
        let before = session
        #expect(session.restoreGroup(PrebuiltGroups.functionKeys.id) == .refused(.alreadyPresent))
        #expect(session == before)
        #expect(session.isDirty == false)
    }

    /// Input: a config of the full list of groups, and `restoreGroup(function-keys)`. Expected:
    /// `.refused(.tooManyGroups)`, and the session equals the copy taken before the call. Why: a config
    /// holds at most `GroupLimits.countRange` groups, so a full list has no place for one.
    @Test("restoring a group into a full draft is refused as tooManyGroups")
    func restoreIntoAFullListIsRefused() throws {
        var session = try firstGroupSession(ConfigDocument(groups: fullListOfGroups()))
        let before = session
        #expect(session.restoreGroup(PrebuiltGroups.functionKeys.id) == .refused(.tooManyGroups))
        #expect(session == before)
        #expect(session.resultingConfig.groups.count == GroupLimits.countRange.upperBound)
    }

    /// Input: the groups `a` named "Media Keys" and `b` named "B", once with that spelling of the name and
    /// once in lower case, and `restoreGroup(media-keys)`. Expected: `.refused(.nameTaken)` both times,
    /// and the session equals the copy taken before each call. Why: two groups may not carry one name in
    /// another spelling of its case, so the restored group cannot take a name another group already uses.
    @Test("restoring a group whose name another group uses is refused as nameTaken")
    func restoreWhenAnotherGroupHasTheNameIsRefused() throws {
        let names = [PrebuiltGroups.mediaKeys.name, PrebuiltGroups.mediaKeys.name.lowercased()]
        for name in names {
            let groups = [
                BarGroup(id: GroupID("a")!, name: name, items: [EditFixtures.button("a-button")]),
                BarGroup(id: GroupID("b")!, name: "B", items: [EditFixtures.button("b-button")])
            ]
            var session = try EditFixtures.session(
                ConfigDocument(groups: groups), layer: GroupID("a")!, width: removalBar)
            let before = session
            #expect(session.restoreGroup(PrebuiltGroups.mediaKeys.id) == .refused(.nameTaken))
            #expect(session == before, "the name \(name)")
        }
    }

    /// Input: the full list of groups, where one has the id `media-keys` and another is named "Function Keys", and
    /// both `restoreGroup(media-keys)` and `restoreGroup(function-keys)`. Expected: the first is
    /// `.refused(.alreadyPresent)` and not `tooManyGroups`, and the second is `.refused(.tooManyGroups)`
    /// and not `nameTaken`. Why: the refusals are answered in one order, prebuilt, present, full and then
    /// taken, so one call always gives the same reason for one config.
    @Test("the restore refusals are checked in the order prebuilt, present, full and taken")
    func restoreRefusalsFollowTheirOrder() throws {
        var session = try firstGroupSession(ConfigDocument(groups: fullListHoldingAPrebuiltIDAndName()))
        let before = session
        #expect(session.restoreGroup(PrebuiltGroups.mediaKeys.id) == .refused(.alreadyPresent))
        #expect(session.restoreGroup(PrebuiltGroups.functionKeys.id) == .refused(.tooManyGroups))
        #expect(session == before)
    }

    /// Input: the groups `function-keys` and `a`, with the first built-in of the prebuilt media-keys row, a
    /// copy of the second built-in at another width, and the custom button `keep-me` unused, and
    /// `restoreGroup(media-keys)`. Expected: `.applied`, the restored group equals
    /// `PrebuiltGroups.mediaKeys`, and unused is exactly `keep-me`. Why: the restored defaults are on the
    /// group again, so copies of them leave unused even at another width (`EditRules.isSameItem` matches a
    /// built-in at any width), while an item that is no restored default stays.
    @Test("restoring a group takes copies of its own defaults out of unused")
    func restoreTakesCopiesOfTheRestoredDefaultsOutOfUnused() throws {
        let restoredDefault = PrebuiltGroups.mediaKeys.items[0]
        let widenedDefault = EditFixtures.withWidth(PrebuiltGroups.mediaKeys.items[1], 150)
        let groups = [PrebuiltGroups.functionKeys, trioConfig().groups[0]]
        let unused = [restoredDefault, widenedDefault, EditFixtures.button("keep-me")]
        var session = try EditFixtures.session(
            ConfigDocument(groups: groups, unused: unused), width: removalBar)
        #expect(session.restoreGroup(PrebuiltGroups.mediaKeys.id) == .applied)
        #expect(try group(PrebuiltGroups.mediaKeys.id, in: session) == PrebuiltGroups.mediaKeys)
        #expect(session.resultingConfig.unused == [EditFixtures.button("keep-me")])
    }

    /// Input: the defaults on `function-keys`, the built-in F5 removed, and then `resetOrClear()`.
    /// Expected: `.applied`, the items are the prebuilt function-key row again, and the whole session
    /// equals a session where `reset(function-keys)` was called instead. Why: a prebuilt group is a group
    /// the app ships with, so clearing it is the reset the config owner already knows, and nothing else
    /// may happen.
    @Test("resetOrClear on a prebuilt group does the reset of that group")
    func resetOrClearOnAPrebuiltGroupDoesTheReset() throws {
        let keys = PrebuiltGroups.functionKeys.id
        var session = try EditFixtures.session(ConfigDocument.defaults, width: removalBar)
        var byHand = session
        #expect(session.remove("f5") == .applied)
        #expect(byHand.remove("f5") == .applied)
        #expect(session.resetOrClear() == .applied)
        #expect(byHand.reset(keys) == .applied)
        #expect(session.items == PrebuiltGroups.functionKeys.items)
        #expect(session == byHand)
    }

    /// Input: the trio on `b`, and `resetOrClear()`. Expected: `.applied`, the group `b` holds no item,
    /// unused holds its button `b-button`, and the groups `a` and `c` are unchanged. Why: a user group is
    /// emptied rather than reset, and every item of it goes through the keep rule, so a custom item can
    /// come back later.
    @Test("resetOrClear on a user group empties it and keeps its custom items")
    func resetOrClearOnAUserGroupEmptiesItAndKeepsItsCustomItems() throws {
        var session = try trioSession(layer: GroupID("b")!)
        #expect(session.resetOrClear() == .applied)
        #expect(try group(GroupID("b")!, in: session).items.isEmpty)
        #expect(session.resultingConfig.unused == [EditFixtures.button("b-button")])
        #expect(try group(GroupID("a")!, in: session).items == [EditFixtures.button("a-button")])
        #expect(try group(GroupID("c")!, in: session).items == [EditFixtures.button("c-button")])
    }

    /// Input: the groups `a` holding `shared` and `tools` holding a spacer, the built-in F1, the custom
    /// button `x` and the equal `shared`, shown on `tools`, and `resetOrClear()`. Expected: `.applied`,
    /// `tools` holds no item, and unused is exactly `x`. Why: clearing a group applies the keep rule to
    /// every item of it, so a spacer and a built-in are dropped and an item another group still holds is
    /// not copied into unused.
    @Test("clearing a user group applies the keep rule to every item of it")
    func clearingAUserGroupAppliesTheKeepRule() throws {
        let shared = EditFixtures.button("shared")
        let custom = EditFixtures.button("x")
        let builtIn = PrebuiltGroups.functionKeys.items[1]
        let groups = [
            BarGroup(id: GroupID("a")!, name: "A", items: [shared]),
            BarGroup(
                id: GroupID("tools")!, name: "Tools",
                items: [EditFixtures.spacer("gap"), builtIn, custom, shared])
        ]
        var session = try EditFixtures.session(
            ConfigDocument(groups: groups), layer: GroupID("tools")!, width: removalBar)
        #expect(session.resetOrClear() == .applied)
        #expect(try group(GroupID("tools")!, in: session).items.isEmpty)
        #expect(session.resultingConfig.unused == [custom])
    }

    /// Input: the trio, one `addGroup()` which adds an empty group, and `resetOrClear()` on that empty
    /// group. Expected: `.applied`, the group still holds no item, and the session equals the copy taken
    /// before the call. Why: clearing a group that holds nothing changes no field of the draft, so it is
    /// applied and the draft is no dirtier than it was.
    @Test("clearing an empty user group changes nothing")
    func clearingAnEmptyUserGroupChangesNothing() throws {
        var session = try trioSession()
        let added = try #require(addedID(session.addGroup()), "the add of the empty group was refused")
        let before = session
        #expect(session.resetOrClear() == .applied)
        #expect(session == before)
        #expect(try group(added, in: session).items.isEmpty)
    }

    /// Input: the four sample configs, and for each of them a session on the first group where each group
    /// id is removed in turn, then an empty group is added, it is renamed, both prebuilt groups are
    /// restored and the added group is removed again, after every step. Expected: after every step every
    /// item of the sample that is no spacer and no built-in is still in the draft, on a group or in unused,
    /// and `encoded()` does not throw. Why: a removal, an add and a restore must never drop a definition
    /// the user can get back, and a draft the bar cannot write is worse than no draft at all.
    @Test("a sweep of remove, add, rename, restore and remove loses no definition and always encodes")
    func aSweepOfAddRenameRemoveRestoreLosesNoDefinitionAndAlwaysEncodes() throws {
        for (number, sample) in sweepSamples().enumerated() {
            let definitions = definitionsOf(sample)
            for target in sample.groups.map(\.id) {
                var session = try firstGroupSession(sample)
                let story = "sample \(number), group \(target.rawValue)"
                expectStepKeepsEveryDefinition(definitions, in: session, step: "start", story: story)
                _ = session.removeGroup(target)
                expectStepKeepsEveryDefinition(definitions, in: session, step: "remove", story: story)
                let added = try #require(
                    addedID(session.addGroup()), "\(story), add: the add of the empty group was refused")
                expectStepKeepsEveryDefinition(definitions, in: session, step: "add", story: story)
                _ = session.renameGroup(added, to: "Renamed")
                expectStepKeepsEveryDefinition(definitions, in: session, step: "rename", story: story)
                _ = session.restoreGroup(PrebuiltGroups.functionKeys.id)
                expectStepKeepsEveryDefinition(
                    definitions, in: session, step: "restore function keys", story: story)
                _ = session.restoreGroup(PrebuiltGroups.mediaKeys.id)
                expectStepKeepsEveryDefinition(
                    definitions, in: session, step: "restore media keys", story: story)
                _ = session.removeGroup(added)
                expectStepKeepsEveryDefinition(definitions, in: session, step: "remove added", story: story)
            }
        }
    }
}

/// The views a document names: `bar.mainView`, the group the bar opens as its main view, and
/// `bar.appMainViews`, the view each app opens from the bar. A group removal takes views of the removed
/// group away, and drops none other, so these tests check the document rule on its own, without a session.
@Suite("Dropping view references")
struct ConfigDocumentViewReferencesTests {
    /// Input: a document with the main view `b`, once with the ids `[b]` and once with the ids `[c]`, and
    /// a document with no main view at all. Expected: the main view is nil in the first case, still `b` in
    /// the second, and still nil in the third. Why: a main view that names one of the removed groups is no
    /// group of the config afterwards, while any other view is left alone.
    @Test("it clears a main view that is one of the ids and keeps any other")
    func itClearsAMainViewThatIsOneOfTheIds() {
        var dropped = viewDocument(mainView: GroupID("b")!, pins: [:])
        dropped.dropViewReferences(to: [GroupID("b")!])
        #expect(dropped.mainView == nil)
        var kept = viewDocument(mainView: GroupID("b")!, pins: [:])
        kept.dropViewReferences(to: [GroupID("c")!])
        #expect(kept.mainView == GroupID("b")!)
        var noView = viewDocument(mainView: nil, pins: [:])
        noView.dropViewReferences(to: [GroupID("b")!, GroupID("c")!])
        #expect(noView.mainView == nil)
    }

    /// Input: a document with the pins "com.x" to `b`, "com.y" to `a` and "com.z" to `c`, and the ids
    /// `[b, c]`. Expected: the pins are exactly "com.y" to `a`. Why: every pin whose value is the raw value
    /// of one of the ids goes, and a pin of another value stays where it is.
    @Test("it drops only the pins whose value is one of the ids")
    func itDropsOnlyThePinsWhoseValueIsOneOfTheIds() {
        let pins = ["com.x": "b", "com.y": "a", "com.z": "c"]
        var draft = viewDocument(mainView: nil, pins: pins)
        draft.dropViewReferences(to: [GroupID("b")!, GroupID("c")!])
        #expect(draft.appMainViews == ["com.y": "a"])
    }

    /// Input: a document with the pin "com.x" to `GroupID.appView.rawValue`, once with the ids `[appView]`
    /// and once with the ids `[a, appView]`. Expected: the pin stays in both cases. Why: the app view is
    /// not a group, so it is never removed, and a pin to it is never dropped.
    @Test("it never drops a pin to the app view, which is no group")
    func itNeverDropsAPinToTheAppView() {
        let pins = ["com.x": GroupID.appView.rawValue]
        var alone = viewDocument(mainView: nil, pins: pins)
        alone.dropViewReferences(to: [GroupID.appView])
        #expect(alone.appMainViews == pins)
        var beside = viewDocument(mainView: nil, pins: pins)
        beside.dropViewReferences(to: [GroupID("a")!, GroupID.appView])
        #expect(beside.appMainViews == pins)
    }

    /// Input: a document with a main view and a pin to it, and the empty set of ids. Expected: the
    /// document equals the copy taken before the call. Why: an empty set names no view, so nothing of the
    /// document changes.
    @Test("it changes nothing for an empty set of ids")
    func itChangesNothingForAnEmptySetOfIds() {
        var draft = viewDocument(mainView: GroupID("b")!, pins: ["com.x": "b"])
        let before = draft
        draft.dropViewReferences(to: [])
        #expect(draft == before)
    }

    /// Input: a document of the three groups with an unused item, the main view `b`, a pin to `b` and
    /// another pin to `a`, `appViewsTakeOver` false and `returnSeconds` 10, and the ids `[b]`. Expected:
    /// the document equals a copy of itself built with no main view and the pin to `b` left out, so the
    /// groups, the unused items, the other pin, the takeover flag and the return seconds are all as they
    /// were. Why: a removal of a group touches the two views that name it and nothing else of the
    /// document.
    @Test("it changes no other field of the document")
    func itChangesNoOtherField() {
        var draft = viewDocument(
            mainView: GroupID("b")!, pins: ["com.x": "b", "com.y": "a"],
            unused: [EditFixtures.button("old")], appViewsTakeOver: false, returnSeconds: 10)
        var expected = draft
        expected.mainView = nil
        expected.appMainViews = ["com.y": "a"]
        draft.dropViewReferences(to: [GroupID("b")!])
        #expect(draft == expected)
    }
}
