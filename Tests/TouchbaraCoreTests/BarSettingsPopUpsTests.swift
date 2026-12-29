import Testing

@testable import TouchbaraCore

/// The id of the prebuilt function-keys group, the first group of a new file.
private let functionKeys = PrebuiltGroups.functionKeys.id

/// The id of the prebuilt media-keys group, the group these tests make the bar's main view.
private let mediaKeys = PrebuiltGroups.mediaKeys.id

/// The model of a config with the given groups and Default Group fields, and every other field as a new file has it.
private func model(
    groups: [BarGroup] = PrebuiltGroups.all, mainView: GroupID? = nil, secondaryGroup: GroupID? = nil,
    takeOver: Bool = true
) -> BarSettingsModel {
    let document = ConfigDocument(
        groups: groups, mainView: mainView, secondaryGroup: secondaryGroup, appViewsTakeOver: takeOver)
    return BarSettingsModel(document: document, keptChoice: .one)
}

/// The group items of a Default Group pop-up in the order it lists them, without App Group.
private func groupItems(of popUp: DefaultGroupPopUp) -> [ViewMenuItem] {
    popUp.items.compactMap { item -> ViewMenuItem? in
        guard case .group(let group) = item else { return nil }
        return group
    }
}

/// The Default Group and Secondary Group pop-ups of the Bar block, as `BarSettingsModel` builds them from a config. The
/// Default Group pop-up lists the groups in config order with their icons and then App Group, and it selects App Group
/// while the app's own buttons take the bar, or else the group the bar returns to. The Secondary Group pop-up is shown
/// only while App Group is the Default Group, and it selects the main view. Nothing here reads or writes a file.
@Suite("The Default Group and Secondary Group pop-ups of the Bar block")
struct BarSettingsPopUpsTests {
    /// Input: a new config, with the two prebuilt groups and App Group on. Expected: the Default Group pop-up lists
    /// Function Keys, then Media Keys, each with its own name and icon names, and then App Group as its last
    /// item, with the label "Default Group" and the title "App Group". Why: the model owns the whole list, so
    /// the view draws App Group after the groups it holds, and this test pins that order.
    @Test("the Default Group pop-up lists the groups in config order with their icons, then App Group")
    func theDefaultGroupPopUpListsTheGroupsWithTheirIconsThenAppGroup() {
        let functionKeysItem = ViewMenuItem(
            view: functionKeys, title: "Function Keys", symbolCandidates: ["keyboard", "square.grid.2x2"])
        let mediaKeysItem = ViewMenuItem(
            view: mediaKeys, title: "Media Keys", symbolCandidates: ["music.note", "square.grid.2x2"])
        #expect(model().defaultGroup.items == [.group(functionKeysItem), .group(mediaKeysItem), .appGroup])
        #expect(DefaultGroupPopUp.label == "Default Group")
        #expect(DefaultGroupPopUp.appGroupTitle == "App Group")
    }

    /// Input: a group whose icon name is blank. Expected: its icon names are the default icon alone. Why: a group the
    /// file gives no usable icon name still shows an icon, and the pop-up never tries a blank name.
    @Test("a group with a blank icon name shows the default icon")
    func aGroupWithABlankIconNameShowsTheDefaultIcon() throws {
        let plain = BarGroup(
            id: try BarViewsFixtures.groupID("plain"), name: "Plain", symbol: "  ", items: [])
        let items = groupItems(of: model(groups: [plain]).defaultGroup)
        #expect(items.map(\.symbolCandidates) == [[BarGroup.defaultSymbol]])
    }

    /// Input: a config with App Group on and the main view set to media keys. Expected: the Default Group pop-up
    /// selects App Group. Why: while the app's own buttons take the bar, App Group is the Default Group, whatever group
    /// is shown.
    @Test("the Default Group pop-up selects App Group while the app's own buttons take the bar")
    func theDefaultGroupPopUpSelectsAppGroupWhileTakeOverIsOn() {
        #expect(model(mainView: mediaKeys, takeOver: true).defaultGroup.selected == .appGroup)
    }

    /// Input: a config with App Group off and the main view set to media keys. Expected: the Default Group pop-up
    /// selects media keys. Why: with App Group off, the Default Group is the group the bar returns to.
    @Test("the Default Group pop-up selects the group the bar returns to while App Group is off")
    func theDefaultGroupPopUpSelectsTheGroupWhileTakeOverIsOff() {
        #expect(model(mainView: mediaKeys, takeOver: false).defaultGroup.selected == .group(mediaKeys))
    }

    /// Input: App Group off and a main view that names a group the config lacks. Expected: the Default Group pop-up
    /// selects the first group, which is the group the bar returns to. Why: the pop-up shows the group the bar uses, so
    /// a saved group that is gone falls to the first group the way `MainView.resolve` does.
    @Test("a saved Default Group the config lacks is shown as the first group")
    func aSavedDefaultGroupTheConfigLacksIsShownAsTheFirstGroup() throws {
        let gone = try BarViewsFixtures.groupID("gone")
        #expect(model(mainView: gone, takeOver: false).defaultGroup.selected == .group(functionKeys))
    }

    /// Input: App Group off. Expected: the Secondary Group pop-up is nil, so it is not shown. Why: the Secondary Group
    /// is shown only while App Group is the Default Group.
    @Test("the Secondary Group pop-up is hidden while the Default Group is a group")
    func theSecondaryGroupPopUpIsHiddenWhileTheDefaultGroupIsAGroup() {
        #expect(model(takeOver: false).secondary == nil)
    }

    /// Input: App Group on and the main view set to media keys. Expected: the Secondary Group pop-up selects media
    /// keys and lists the same groups as the Default Group pop-up. Why: under App Group the main view is the Secondary
    /// Group, and both pop-ups list the groups of the config.
    @Test("the Secondary Group pop-up selects the main view under App Group, with the same groups")
    func theSecondaryGroupPopUpSelectsTheMainViewWithTheSameGroups() throws {
        let shown = model(mainView: mediaKeys)
        let secondary = try #require(shown.secondary)
        #expect(secondary.selected == mediaKeys)
        #expect(secondary.groups == groupItems(of: shown.defaultGroup))
    }

    /// Input: a new config, which has no main view and App Group on. Expected: the Secondary Group pop-up selects
    /// Function Keys, and it shows its label and caption. Why: out of the box apps with no buttons of
    /// their own show Function Keys.
    @Test("out of the box the Secondary Group shows Function Keys, with its label and caption")
    func outOfTheBoxTheSecondaryGroupShowsFunctionKeys() throws {
        let secondary = try #require(BarSettingsModel(document: .defaults, keptChoice: .one).secondary)
        #expect(secondary.selected == functionKeys)
        #expect(SecondaryGroupPopUp.label == "Secondary Group")
        #expect(SecondaryGroupPopUp.caption == "Used for apps that don't have their own buttons.")
    }

    /// Input: App Group on, the main view set to function keys and a stray Secondary Group set to media keys. Expected:
    /// the Secondary Group pop-up selects function keys, and the Default Group pop-up selects App Group. Why: while App
    /// Group is on, the stored Secondary Group is ignored and the main view is the one the pop-up shows.
    @Test("a stray Secondary Group is ignored while App Group is on")
    func aStraySecondaryGroupIsIgnoredWhileAppGroupIsOn() throws {
        let shown = model(mainView: functionKeys, secondaryGroup: mediaKeys)
        #expect(try #require(shown.secondary).selected == functionKeys)
        #expect(shown.defaultGroup.selected == .appGroup)
    }

    /// Input: the groups in the order media keys, a group named Coding with a music icon, and function keys, with App
    /// Group on. Expected: the Secondary Group pop-up lists the three groups in that order, with their own icon names.
    /// Why: the pop-up lists the groups in config order, as the Default Group pop-up does.
    @Test("the Secondary Group pop-up lists the groups in config order with their icons")
    func theSecondaryGroupPopUpListsTheGroupsInConfigOrder() throws {
        let coding = try BarViewsFixtures.codingGroup()
        let order = [PrebuiltGroups.mediaKeys, coding, PrebuiltGroups.functionKeys]
        let secondary = try #require(model(groups: order).secondary)
        #expect(secondary.groups.map(\.title) == ["Media Keys", "Coding", "Function Keys"])
        #expect(secondary.groups[1].symbolCandidates == ["music.note", "square.grid.2x2"])
    }
}
