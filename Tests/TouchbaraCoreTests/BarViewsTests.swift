import Testing

@testable import TouchbaraCore

/// The bundle id of Chrome, the app with a preset that most of these tests put in front.
private let chromeID = BarViewsFixtures.chromeID

/// The bundle id of Safari, the second app with a preset.
private let safariID = BarViewsFixtures.safariID

/// The bundle id of Finder, an app with no preset.
private let finderID = BarViewsFixtures.finderID

/// The bundle id of Mail, another app with no preset.
private let mailID = BarViewsFixtures.mailID

/// The bundle ids of the four apps with a preset: Chrome, Safari, Herdr and Rex.
private let presetIDs = [chromeID, safariID, BarViewsFixtures.herdrID, BarViewsFixtures.rexID]

/// The group id of the prebuilt function-keys group.
private let functionKeys = BarViewsFixtures.functionKeys

/// The group id of the prebuilt media-keys group.
private let mediaKeys = BarViewsFixtures.mediaKeys

/// The view list of the bar, `BarViews`, built from one document and the app in front. It answers what the
/// bar shows: the ids of its switch, the app view when an app with a preset is in front, the main view the
/// bar returns to, the group the edit sessions use, and the key of each view. Each test builds the list once
/// and reads one answer, so a wrong id, key or main view is caught before anything is drawn.
@Suite("The view list of the bar")
struct BarViewsTests {
    /// Input: the two prebuilt groups and Finder in front, which has no preset. Expected: `ids` is the two
    /// group ids in order and `app` is nil. Why: the app view joins the switch only while an app with a
    /// preset is in front, so an app with no preset adds nothing.
    @Test("an app with no preset lists only the groups")
    func anAppWithNoPresetListsOnlyTheGroups() {
        let views = BarViews(document: BarViewsFixtures.twoGroups, frontBundleID: finderID)
        #expect(views.ids == [functionKeys, mediaKeys])
        #expect(views.app == nil)
    }

    /// Input: the two prebuilt groups and no app in front, a nil bundle id. Expected: `ids` is the two group
    /// ids with no app view, and `appKey` is nil. Why: with nothing in front there is no app to show a view
    /// for.
    @Test("with no bundle id in front the list holds only the groups and no app key")
    func noBundleIDInFrontListsOnlyTheGroups() {
        let views = BarViews(document: BarViewsFixtures.twoGroups, frontBundleID: nil)
        #expect(views.ids == [functionKeys, mediaKeys])
        #expect(views.appKey == nil)
    }

    /// Input: the two prebuilt groups and Chrome in front. Expected: `ids` is the two groups and then the app
    /// view, `app` is Chrome's preset and `appKey` is Chrome's bundle id. Why: an app with a preset adds its
    /// own view last in the switch.
    @Test("Chrome in front adds the app view after the groups")
    func chromeInFrontAddsTheAppViewAfterTheGroups() {
        let views = BarViews(document: BarViewsFixtures.twoGroups, frontBundleID: chromeID)
        #expect(views.ids == [functionKeys, mediaKeys, .appView])
        #expect(views.app?.bundleID == chromeID)
        #expect(views.appKey == chromeID)
    }

    /// Input: each of the four bundle ids that have a preset, in front, with the two prebuilt groups.
    /// Expected: the app's preset carries that bundle id, `appKey` is the same id and the app view is last in
    /// `ids`. Why: every app with a preset gets its own view, and its preset is found by the exact id.
    @Test("each of the four presets is the app in front by its bundle id", arguments: presetIDs)
    func eachPresetIsTheAppInFrontByItsBundleID(bundleID: String) {
        let views = BarViews(document: BarViewsFixtures.twoGroups, frontBundleID: bundleID)
        #expect(views.app?.bundleID == bundleID)
        #expect(views.appKey == bundleID)
        #expect(views.ids.last == .appView)
    }

    /// Input: one group only, the function-keys group, with Chrome in front. Expected: `ids` is that group
    /// and then the app view. Why: the app view joins any number of groups, not only the two of a new file.
    @Test("one group and the app view make a two-entry list")
    func oneGroupAndTheAppViewMakeATwoEntryList() {
        let document = ConfigDocument(groups: [PrebuiltGroups.functionKeys])
        let views = BarViews(document: document, frontBundleID: chromeID)
        #expect(views.ids == [functionKeys, .appView])
    }

    /// Input: a document of no groups and no app in front. Expected: `ids` is empty and `main` is the
    /// prebuilt function-keys id. Why: with no group there is nothing to switch to, and the main view falls
    /// back to the first group the app ships.
    @Test("a document of no groups with no app in front lists nothing and returns to function keys")
    func noGroupsWithNoAppInFrontListsNothing() {
        let views = BarViews(document: ConfigDocument(groups: []), frontBundleID: nil)
        #expect(views.ids.isEmpty)
        #expect(views.main == functionKeys)
    }

    /// Input: a document of no groups with Chrome in front. Expected: `ids` is only the app view. Why: the
    /// app view is a view of its own, so it stays in the list even when the document has no group at all.
    @Test("a document of no groups with Chrome in front lists only the app view")
    func noGroupsWithChromeInFrontListsOnlyTheAppView() {
        let views = BarViews(document: ConfigDocument(groups: []), frontBundleID: chromeID)
        #expect(views.ids == [.appView])
    }

    /// Input: the document with media keys first and then function keys, and no app in front. Expected:
    /// `groupIDs` lists media keys and then function keys. Why: the switch follows the order of the groups in
    /// the file, not the order the app ships them in.
    @Test("the groups keep the order of the config")
    func theGroupsKeepTheOrderOfTheConfig() {
        let views = BarViews(document: BarViewsFixtures.mediaFirst, frontBundleID: nil)
        #expect(views.groupIDs == [mediaKeys, functionKeys])
    }

    /// Input: the three-group document of function keys, media keys and the coding group, with Chrome in
    /// front. Expected: `ids` lists the three groups in config order and then the app view, `main` is the app
    /// view and `editGroup` is function keys. Why: the switch grows with the groups of the file, the app view
    /// still comes last, and it still never becomes the edit group.
    @Test("three groups in front of Chrome list every group in order with the app view last")
    func threeGroupsInFrontOfChromeListEveryGroupInOrderWithTheAppViewLast() throws {
        let document = try BarViewsFixtures.threeGroups()
        let views = BarViews(document: document, frontBundleID: chromeID)
        let coding = try BarViewsFixtures.groupID("coding")
        #expect(views.ids == [functionKeys, mediaKeys, coding, .appView])
        #expect(views.main == .appView)
        #expect(views.editGroup == functionKeys)
    }

    /// Input: the two prebuilt groups, first with Finder in front, which has no preset, and then with Chrome in
    /// front. Expected: the app key is Finder's bundle id for Finder and Chrome's bundle id for Chrome. Why: every
    /// app keeps its own saved choice, so the app key is the bundle id of the app in front, with or without
    /// a preset.
    @Test("the app key is the bundle id of the app in front, with or without a preset")
    func theAppKeyIsTheFrontBundleID() {
        let finder = BarViews(document: BarViewsFixtures.twoGroups, frontBundleID: finderID)
        let chrome = BarViews(document: BarViewsFixtures.twoGroups, frontBundleID: chromeID)
        #expect(finder.appKey == finderID, "Finder has no preset but keeps its own choice")
        #expect(chrome.appKey == chromeID)
    }

    /// Input: Chrome in front with take-over off and the two prebuilt groups. Expected: `ids` still ends with
    /// the app view, `app` is Chrome's preset and `main` is the whole bar's main view. Why: with take-over
    /// off the app view sits in the switch but is not the main view, and the app's preset still exists.
    @Test("with take-over off the app view stays in the switch but is not the main view")
    func takeOverOffKeepsTheAppViewInTheList() {
        let document = BarViewsFixtures.document(takeOver: false)
        let views = BarViews(document: document, frontBundleID: chromeID)
        #expect(views.ids == [functionKeys, mediaKeys, .appView])
        #expect(views.app?.bundleID == chromeID)
        #expect(views.main == functionKeys, "the whole bar's main view stands")
    }

    /// Input: Chrome in front, take-over on, and a plain document with no main view and no app pins.
    /// Expected: the main view is the app view, its key is Chrome's app key and the whole bar's main view is
    /// still function keys. Why: Chrome in front shows its own view, and the whole bar's main view does not
    /// move.
    @Test("Chrome in front with take-over on shows the Chrome view and keeps the main view")
    func s1ChromeInFrontShowsItsViewAndKeepsTheMainView() {
        let views = BarViews(document: BarViewsFixtures.twoGroups, frontBundleID: chromeID)
        #expect(views.main == .appView)
        #expect(views.mainKey == .app(chromeID))
        #expect(views.editGroup == functionKeys, "the whole bar's main view is unchanged")
    }

    /// Input: Finder in front, which has no preset, with Chrome's pin saved as media keys and no main view
    /// saved. Expected: the main view is function keys, the whole bar's main view, with that group's key.
    /// Why: an app with no preset takes the whole bar's main view and never another app's pin.
    @Test("Finder in front takes the whole bar's main view even with a pin for Chrome")
    func s2FinderInFrontTakesTheWholeBarMainView() {
        let document = BarViewsFixtures.document(appMainViews: [chromeID: "media-keys"])
        let views = BarViews(document: document, frontBundleID: finderID)
        #expect(views.main == functionKeys)
        #expect(views.mainKey == .group(functionKeys))
        #expect(views.app == nil)
    }

    /// Input: Chrome in front with take-over off, no pin, and the two prebuilt groups. Expected: the main
    /// view is the whole bar's main view and `ids` still ends with the app view. Why: with take-over
    /// off the app view is in the switch but not on the main view.
    @Test("Chrome in front with take-over off keeps the main view and lists the app view last")
    func s3ChromeInFrontWithTakeOverOffKeepsTheMainView() {
        let document = BarViewsFixtures.document(takeOver: false)
        let views = BarViews(document: document, frontBundleID: chromeID)
        #expect(views.main == functionKeys)
        #expect(views.ids.last == .appView)
    }

    /// Input: Chrome in front with take-over on, the whole bar's main view saved as media keys, and Chrome's
    /// pin saved as function keys. Expected: the main view is function keys with that group's key, and the
    /// whole bar's main view stays media keys. Why: a pin of a group for an app is that app's main view.
    @Test("a pin of function keys for Chrome is its main view and leaves the whole bar's view alone")
    func s4PinOfAGroupForChromeIsItsMainView() {
        let document = BarViewsFixtures.document(
            mainView: mediaKeys, appMainViews: [chromeID: "function-keys"], takeOver: true)
        let views = BarViews(document: document, frontBundleID: chromeID)
        #expect(views.main == functionKeys)
        #expect(views.mainKey == .group(functionKeys))
        #expect(views.editGroup == mediaKeys, "the whole bar's main view is unchanged")
    }

    /// Input: Chrome in front with take-over off and Chrome's pin saved as the app view. Expected: the main
    /// view is the app view and its key is Chrome's app key. Why: a pin of the app view is honoured even
    /// when take-over is off.
    @Test("a pin of the app view for Chrome is its main view with take-over off")
    func s5AppViewPinWithTakeOverOff() {
        let document = BarViewsFixtures.document(
            appMainViews: [chromeID: "touchbara-app-view"], takeOver: false)
        let views = BarViews(document: document, frontBundleID: chromeID)
        #expect(views.main == .appView)
        #expect(views.mainKey == .app(chromeID))
    }

    /// Input: the same pin of the app view for Chrome with take-over on. Expected: the main view is the app
    /// view and its key is Chrome's app key. Why: the pin gives the same main view whichever way take-over
    /// is set.
    @Test("a pin of the app view for Chrome is its main view with take-over on")
    func s5AppViewPinWithTakeOverOn() {
        let document = BarViewsFixtures.document(
            appMainViews: [chromeID: "touchbara-app-view"], takeOver: true)
        let views = BarViews(document: document, frontBundleID: chromeID)
        #expect(views.main == .appView)
        #expect(views.mainKey == .app(chromeID))
    }

    /// Input: Finder in front, the whole bar's main view saved as media keys, and two pins in the document:
    /// Chrome's app view and Safari's function keys. Expected: the main view is media keys and both pins are
    /// still in the document. Why: an app with no preset takes the whole bar's main view, and the per-app
    /// pins stay as they are in the file.
    @Test("Finder in front on media keys keeps the per-app pins untouched")
    func s6FinderInFrontKeepsThePerAppPinsUntouched() {
        let pins = [chromeID: "touchbara-app-view", safariID: "function-keys"]
        let document = BarViewsFixtures.document(mainView: mediaKeys, appMainViews: pins)
        let views = BarViews(document: document, frontBundleID: finderID)
        #expect(views.main == mediaKeys)
        #expect(document.appMainViews == pins, "the per-app pins are untouched")
    }

    /// Input: the two prebuilt groups with take-over on, first Chrome in front and then Safari. Expected: the
    /// main key for Chrome is Chrome's app key and the one for Safari is Safari's, so the two differ. Why:
    /// switching between two apps with a preset changes the main view.
    @Test("Chrome and Safari in front have different main keys")
    func s15ChromeAndSafariHaveDifferentMainKeys() {
        let chrome = BarViews(document: BarViewsFixtures.twoGroups, frontBundleID: chromeID)
        let safari = BarViews(document: BarViewsFixtures.twoGroups, frontBundleID: safariID)
        #expect(chrome.mainKey == .app(chromeID))
        #expect(safari.mainKey == .app(safariID))
        #expect(chrome.mainKey != safari.mainKey)
    }

    /// Input: the two prebuilt groups with take-over on, first Finder in front and then Mail. Expected: both
    /// main keys are the function-keys group's key and they are equal. Why: two apps with no preset show
    /// the same bar, so switching between them is no change of the view.
    @Test("Finder and Mail in front have equal main keys")
    func s16FinderAndMailHaveEqualMainKeys() {
        let finder = BarViews(document: BarViewsFixtures.twoGroups, frontBundleID: finderID)
        let mail = BarViews(document: BarViewsFixtures.twoGroups, frontBundleID: mailID)
        #expect(finder.mainKey == .group(functionKeys))
        #expect(finder.mainKey == mail.mainKey)
    }

    /// Input: Chrome's pin saved as "gone", an id of no group in the document, with take-over on. Expected:
    /// the main view is the app view and the document still holds "gone". Why: a pin of a removed group is
    /// ignored and never rewritten.
    @Test("a pin of a removed group is ignored and the app view stands with take-over on")
    func s18RemovedGroupPinWithTakeOverOn() {
        let document = BarViewsFixtures.document(appMainViews: [chromeID: "gone"], takeOver: true)
        let views = BarViews(document: document, frontBundleID: chromeID)
        #expect(views.main == .appView)
        #expect(document.appMainViews[chromeID] == "gone", "the skipped pin is not rewritten")
    }

    /// Input: the same pin of a removed group with take-over off. Expected: the main view is the whole bar's
    /// main view, function keys. Why: with the pin ignored take-over decides the answer, as with no pin.
    @Test("a pin of a removed group is ignored and the whole bar's view stands with take-over off")
    func s18RemovedGroupPinWithTakeOverOff() {
        let document = BarViewsFixtures.document(appMainViews: [chromeID: "gone"], takeOver: false)
        let views = BarViews(document: document, frontBundleID: chromeID)
        #expect(views.main == functionKeys)
    }

    /// Input: the group id function-keys with Chrome in front. Expected: `key(of:)` is that group's key. Why:
    /// a group is keyed by its own id, so the switch can tell each group from the others.
    @Test("a group id is keyed as a group")
    func aGroupIDIsKeyedAsAGroup() {
        let views = BarViews(document: BarViewsFixtures.twoGroups, frontBundleID: chromeID)
        #expect(views.key(of: functionKeys) == .group(functionKeys))
    }

    /// Input: the app view id with Chrome in front. Expected: `key(of:)` is an app key with Chrome's bundle
    /// id. Why: the app view is keyed by the app that owns it, so the bar can find that app's view.
    @Test("the app view with an app in front is keyed by that app")
    func theAppViewWithAnAppInFrontIsKeyedByThatApp() {
        let views = BarViews(document: BarViewsFixtures.twoGroups, frontBundleID: chromeID)
        #expect(views.key(of: .appView) == .app(chromeID))
    }

    /// Input: the app view id with Finder in front, which has no preset. Expected: `key(of:)` is a group key
    /// of the app view id. Why: with no app view in front the id names no app, so it is an ordinary group
    /// key.
    @Test("the app view with no preset in front is keyed as a group")
    func theAppViewWithNoPresetInFrontIsKeyedAsAGroup() {
        let views = BarViews(document: BarViewsFixtures.twoGroups, frontBundleID: finderID)
        #expect(views.key(of: .appView) == .group(.appView))
    }

    /// Input: a group key and an app key that carry the same text. Expected: the two keys are not equal. Why:
    /// a group and an app are different kinds of view, so their keys never collide even with the same text.
    @Test("a group key and an app key are never equal, even with the same text")
    func aGroupKeyAndAnAppKeyAreNeverEqual() {
        #expect(ViewKey.group(.appView) != .app("touchbara-app-view"))
        #expect(ViewKey.group(functionKeys) != .app("function-keys"))
    }

    /// Input: the two prebuilt groups in front of Chrome, and in front of Finder. Expected: `mainKey` is the
    /// key of the main view in both. Why: the main key is defined as the key of `main`, and the bar relies on
    /// it.
    @Test("the main key is the key of the main view")
    func theMainKeyIsTheKeyOfTheMainView() {
        let chrome = BarViews(document: BarViewsFixtures.twoGroups, frontBundleID: chromeID)
        let finder = BarViews(document: BarViewsFixtures.twoGroups, frontBundleID: finderID)
        #expect(chrome.mainKey == chrome.key(of: chrome.main))
        #expect(finder.mainKey == finder.key(of: finder.main))
    }

    /// Input: the two prebuilt groups with no main view, and Chrome in front with take-over on. Expected:
    /// `editGroup` is function keys, the whole bar's main view, and never the app view. Why: the edit
    /// sessions work on real groups, and the app view is not one of them.
    @Test("the edit group is the whole bar's main view and never the app view")
    func theEditGroupIsTheWholeBarMainViewAndNeverTheAppView() {
        let views = BarViews(document: BarViewsFixtures.twoGroups, frontBundleID: chromeID)
        #expect(views.editGroup == functionKeys)
        #expect(views.editGroup != .appView)
    }

    /// Input: Chrome in front with Chrome's pin saved as media keys and the whole bar's main view saved as
    /// function keys. Expected: `editGroup` is function keys and `main` is media keys. Why: the edit group
    /// follows the whole bar's main view only, so an app's own pin never moves the edit.
    @Test("an app's pin does not move the edit group")
    func anAppsPinDoesNotMoveTheEditGroup() {
        let document = BarViewsFixtures.document(
            mainView: functionKeys, appMainViews: [chromeID: "media-keys"])
        let views = BarViews(document: document, frontBundleID: chromeID)
        #expect(views.editGroup == functionKeys)
        #expect(views.main == mediaKeys)
    }

    /// Input: Chrome in front with the whole bar's main view saved as media keys. Expected: `editGroup` is
    /// media keys. Why: the edit group is the whole bar's main view, whichever app is in front.
    @Test("the edit group is the saved whole bar's main view")
    func theEditGroupIsTheSavedWholeBarMainView() {
        let document = BarViewsFixtures.document(mainView: mediaKeys)
        let views = BarViews(document: document, frontBundleID: chromeID)
        #expect(views.editGroup == mediaKeys)
    }

    /// Input: a document of no groups with Chrome in front. Expected: `editGroup` is the prebuilt
    /// function-keys id and `main` is the app view. Why: with no group the edit group falls back to the first
    /// group the app ships, and the app view stays the main view.
    @Test("the edit group of a document with no groups is the prebuilt function keys")
    func theEditGroupWithNoGroupsIsThePrebuiltGroup() {
        let views = BarViews(document: ConfigDocument(groups: []), frontBundleID: chromeID)
        #expect(views.editGroup == functionKeys)
        #expect(views.main == .appView)
    }

    /// Input: the two prebuilt groups and a third group whose id is the app view id, named "Touchbara App
    /// View", with Chrome in front and take-over on. Expected: `app` is nil and `appKey` is Chrome's bundle id,
    /// `ids` holds the app view id once, `main` is function keys, the whole bar's main view, and the app view id
    /// is keyed as a group. Why: a group that already has the id hides the app view, so the id names one view and
    /// never two; the app key still follows the app in front, since the app's saved choice is read with its key.
    @Test("a group that already has the app view id hides the app view")
    func aGroupWithTheAppViewIDHidesTheAppView() {
        let collision = BarGroup(id: .appView, name: "Touchbara App View", items: [])
        let document = ConfigDocument(groups: PrebuiltGroups.all + [collision])
        let views = BarViews(document: document, frontBundleID: chromeID)
        #expect(views.app == nil)
        #expect(views.appKey == chromeID, "the app key still follows the app in front")
        #expect(views.ids == [functionKeys, mediaKeys, .appView])
        #expect(views.ids.filter { $0 == .appView }.count == 1, "the id is listed once")
        #expect(views.main == functionKeys)
        #expect(views.key(of: .appView) == .group(.appView))
    }

    /// Input: the same document and the same front app, built twice. Expected: the two views are equal. Why:
    /// a view list is a value, so the same input always gives the same answer.
    @Test("two views built from the same input are equal")
    func twoViewsBuiltFromTheSameInputAreEqual() {
        let first = BarViews(document: BarViewsFixtures.twoGroups, frontBundleID: chromeID)
        let second = BarViews(document: BarViewsFixtures.twoGroups, frontBundleID: chromeID)
        #expect(first == second)
    }

    /// Input: the same document with Chrome in front and then with Safari in front. Expected: the two views
    /// are not equal. Why: a different front app is a different bar, so the view list changes with the app in
    /// front.
    @Test("two views with different front apps are not equal")
    func twoViewsWithDifferentFrontAppsAreNotEqual() {
        let chrome = BarViews(document: BarViewsFixtures.twoGroups, frontBundleID: chromeID)
        let safari = BarViews(document: BarViewsFixtures.twoGroups, frontBundleID: safariID)
        #expect(chrome != safari)
    }
}
