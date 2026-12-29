import Testing

@testable import TouchbaraCore

private typealias Fixtures = AppGroupChoiceFixtures

/// The menus that offer groups grey a copy the choice may not take, with its reason, and never drop it: a greyed item
/// stays in its menu. The current choice of a menu stays selected, since the bar and the menus read the same choice.
@Suite("Menus grey a copy the choice may not take")
struct AppGroupChoiceMenuTests {
    /// The copy of Chrome, holding one of Chrome's own buttons, so Chrome's buttons work only while Chrome is in front.
    private func chromeCopy() throws -> BarGroup {
        Fixtures.chromeCopy([try Fixtures.chromeButton()])
    }

    /// Input: the groups of a file that starts with Chrome's copy, offered to the Default Group. Expected: the copy is
    /// greyed with its reason, and media keys and function keys stay enabled. Why: the Default Group may not take the
    /// copy, and the menu says why instead of dropping it.
    @Test("the menu greys a copy the Default may not take, with its reason, and keeps the others enabled")
    func theMenuGreysTheCopy() throws {
        let groups = Fixtures.copyFirst(try chromeCopy())
        let items = ViewMenuItem.groups(groups, use: .defaultGroup)
        let titles = [PrebuiltGroups.mediaKeys.name, PrebuiltGroups.functionKeys.name]
        #expect(items.map(\.title) == ["Chrome"] + titles)
        #expect(items[0].isDisabled, "the copy is greyed")
        #expect(items[0].disabledReason == "Used only with Chrome", "the reason names Chrome")
        #expect(!items[1].isDisabled, "media keys stays enabled")
        #expect(items[1].disabledReason == nil)
    }

    /// Input: the copy of Chrome offered with no use at all. Expected: nothing is greyed. Why: the greying is the
    /// rule of one choice, and a menu that names no choice restricts nothing.
    @Test("a menu built with no use greys nothing")
    func aMenuWithNoUseGreysNothing() throws {
        let items = ViewMenuItem.groups([try chromeCopy()])
        #expect(items.filter(\.isDisabled).isEmpty)
    }

    /// Input: a copy holding only buttons that press from anywhere, offered to the Default Group. Expected: it stays
    /// enabled. Why: such a copy restricts nothing as a bar-wide choice.
    @Test("a copy holding only buttons that press from anywhere is enabled in the Default Group's menu")
    func aBareCopyIsEnabledInTheDefaultMenu() {
        let bare = Fixtures.chromeCopy([Fixtures.appCommand])
        let items = ViewMenuItem.groups([bare], use: .defaultGroup)
        #expect(items.filter(\.isDisabled).isEmpty)
    }

    /// Input: the Default Group pop-up of a file whose main view is media keys, with App Group off. Expected: the copy
    /// is greyed with its reason, and the pop-up selects media keys. Why: the greyed item stays in the list, and the
    /// current choice is the group the bar shows.
    @Test("the Default Group pop-up greys the copy and selects the group the bar shows")
    func theDefaultPopUpGreysTheCopy() throws {
        let chrome = try chromeCopy()
        let document = ConfigDocument(
            groups: Fixtures.copyFirst(chrome), mainView: Fixtures.mediaKeys, appViewsTakeOver: false)
        let popUp = BarSettingsModel(document: document, keptChoice: .one).defaultGroup
        let items = popUp.items.compactMap(defaultMenuItem)
        let copyItem = try #require(items.first(where: { $0.view == chrome.id }))
        #expect(copyItem.disabledReason == "Used only with Chrome")
        #expect(popUp.selected == .group(Fixtures.mediaKeys))
    }

    /// Input: the Secondary Group pop-up of a file with App Group on and media keys shown. Expected: the copy is greyed
    /// with its reason, and the pop-up selects media keys. Why: the Secondary Group follows the same rule as the
    /// Default Group.
    @Test("the Secondary Group pop-up greys the copy and selects the group the bar shows")
    func theSecondaryPopUpGreysTheCopy() throws {
        let chrome = try chromeCopy()
        let document = ConfigDocument(groups: Fixtures.copyFirst(chrome), mainView: Fixtures.mediaKeys)
        let popUp = try #require(BarSettingsModel(document: document, keptChoice: .one).secondary)
        let copyItem = try #require(popUp.groups.first(where: { $0.view == chrome.id }))
        #expect(copyItem.disabledReason == "Used only with Chrome")
        #expect(popUp.selected == Fixtures.mediaKeys)
    }

    /// Input: the holding-fn pop-up of a file whose stored choice is Chrome's copy. Expected: the copy is greyed with
    /// its reason, and the pop-up selects function keys, the choice that holding fn shows. Why: a menu selects the
    /// choice the bar acts on, not the stored value.
    @Test("the holding fn pop-up greys the copy and selects the choice that holding fn shows")
    func theHoldFnPopUpGreysTheCopy() throws {
        let chrome = try chromeCopy()
        let document = ConfigDocument(groups: Fixtures.copyFirst(chrome), fnHold: .group(chrome.id))
        let popUp = BarSettingsModel(document: document, keptChoice: .one).fnHold
        let items = popUp.items.compactMap(holdMenuItem)
        let copyItem = try #require(items.first(where: { $0.view == chrome.id }))
        #expect(copyItem.disabledReason == "Used only with Chrome")
        #expect(popUp.selected == .group(Fixtures.functionKeys))
    }

    /// Input: Safari's row in the apps list, which saved media keys, beside Chrome's copy. Expected: the copy is greyed
    /// for Safari with its reason, and media keys stays enabled and is the row's choice. Why: the apps list greys
    /// another app's copy, and the choice the app saved stays visible and selected.
    @Test("the apps list greys another app's copy and keeps the app's own choice selected")
    func theAppsListGreysAnotherAppsCopy() throws {
        let chrome = try chromeCopy()
        let document = ConfigDocument(
            groups: Fixtures.copyFirst(chrome), mainView: Fixtures.mediaKeys,
            appMainViews: [Fixtures.safariID: Fixtures.mediaKeys.rawValue])
        let model = AppChoicesModel(document: document, ownBundleID: nil, installedApp: { _ in nil })
        let row = try #require(model.rows.first)
        #expect(row.bundleID == Fixtures.safariID)
        #expect(row.choice == Fixtures.mediaKeys, "the row keeps the choice the app saved")
        let copyItem = try #require(row.items.first(where: { $0.view == chrome.id }))
        #expect(copyItem.disabledReason == "Used only with Chrome", "Chrome's copy is greyed for Safari")
        let choice = try #require(row.items.first(where: { $0.view == Fixtures.mediaKeys }))
        #expect(!choice.isDisabled, "the choice stays enabled and visible")
    }

    /// Input: Chrome's row in the apps list, which saved Chrome's own copy. Expected: the copy is enabled in Chrome's
    /// pop-up and is the row's choice. Why: a copy may be pinned for the app it carries.
    @Test("the apps list leaves Chrome's own copy enabled in Chrome's pop-up")
    func theAppsListKeepsTheCopyOfItsOwnApp() throws {
        let chrome = try chromeCopy()
        let document = ConfigDocument(
            groups: Fixtures.copyFirst(chrome), mainView: Fixtures.mediaKeys,
            appMainViews: [Fixtures.chromeID: chrome.id.rawValue])
        let model = AppChoicesModel(document: document, ownBundleID: nil, installedApp: { _ in nil })
        let row = try #require(model.rows.first)
        #expect(row.choice == chrome.id)
        let copyItem = try #require(row.items.first(where: { $0.view == chrome.id }))
        #expect(!copyItem.isDisabled, "Chrome may pin its own copy")
    }

    /// Input: a file whose first group is Chrome's copy, with Safari in front and media keys as the main view.
    /// Expected: the switch lists the copy and keeps every group in file order, and the status menu lists the copy
    /// in file order with its row enabled. Why: the rule that greys a copy is the rule of one choice, and the tabs,
    /// the switch and the status menu name no choice, so they list every group of the file.
    @Test("the switch and the status menu still list a copy of another app")
    func theSwitchAndTheStatusMenuStillListACopyOfAnotherApp() throws {
        let chrome = try chromeCopy()
        let document = ConfigDocument(groups: Fixtures.copyFirst(chrome), mainView: Fixtures.mediaKeys)
        let views = BarViews(document: document, frontBundleID: Fixtures.safariID)
        #expect(views.ids.contains(chrome.id), "the switch lists another app's copy")
        #expect(views.lists(chrome.id))
        #expect(views.groupIDs == document.groups.map(\.id), "the switch keeps every group in file order")
        let entries = GroupMenuEntries.make(
            groups: document.groups, selected: Fixtures.mediaKeys, editing: false)
        #expect(entries.map(\.id) == document.groups.map(\.id), "the menu lists the copy, in file order")
        let copy = try #require(entries.first(where: { $0.id == chrome.id }))
        #expect(copy.isEnabled, "the menu leaves the copy's row choosable")
    }

    /// Input: a file whose first group is Chrome's copy, and a switchGroup button that names the copy's id.
    /// Expected: the button resolves to the copy, so it shows no "does not exist" message. Why: a switchGroup
    /// button shows every marked group with any app in front, and a later filter over marked groups would break it.
    @Test("a switchGroup button that names a copy of another app still finds the copy")
    func aSwitchGroupButtonFindsACopyOfAnotherApp() throws {
        let chrome = try chromeCopy()
        #expect(GroupTarget.resolve(chrome.id, in: Fixtures.copyFirst(chrome)) == .found(chrome))
    }
}

/// The group item of a Default Group pop-up item, or nil for the App Group item.
///
/// - Parameter item: the pop-up item to read.
/// - Returns: the menu item of a group, or nil.
private func defaultMenuItem(_ item: DefaultGroupItem) -> ViewMenuItem? {
    if case .group(let menu) = item {
        return menu
    }
    return nil
}

/// The group item of a holding-fn pop-up item, or nil for the Next group item.
///
/// - Parameter item: the pop-up item to read.
/// - Returns: the menu item of a group, or nil.
private func holdMenuItem(_ item: FnHoldItem) -> ViewMenuItem? {
    if case .group(let menu) = item {
        return menu
    }
    return nil
}
