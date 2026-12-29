import Testing

@testable import TouchbaraCore

/// What Edit Bar opens when it starts, and which view the bar shows when it ends. The app's
/// built-in view on screen opens the app's copy when the file holds one, and a provisional app tab when it
/// holds none, while any group on screen is opened as a group, as today. Only a group that carries an app
/// in `BarGroup.app` is that app's copy, so a group named like an app and a group carrying
/// another app are never opened as one, and an app's saved pin picks which of two copies of it opens.
///
/// Every value here is pure: the fixture groups, the shipped presets and the inputs of the rule, with no
/// clock, no session and no file.

/// The bundle id of Safari, the second built-in view, which no fixture of these tests names.
private let safariBundleID = "com.apple.Safari"

@Suite("What Edit Bar opens for the app view, and what the bar shows when Edit Bar ends")
struct AppEditEntryTests {
    /// Input: the app view on screen, Chrome's preset in front, and a config whose groups are the three
    /// plain fixture groups and no copy at all. Expected: `.appTab(Chrome)`, a provisional app tab. Why:
    /// nothing in the file is Chrome's copy yet, so Edit Bar has to open a tab that makes one.
    @Test("the app view on screen with no copy in the file opens a provisional app tab")
    func theAppViewWithNoCopyOpensAnAppTab() throws {
        let config = try Self.config()
        let chrome = try EditAppTabFixtures.chrome()
        let entry = AppEditEntry.resolve(onScreen: .appView, preset: chrome, in: config)
        #expect(entry == .appTab(chrome))
    }

    /// Input: the app view on screen, each of the four presets in turn, and a config that holds no copy.
    /// Expected: `.appTab(that preset)`, the preset of the app in front. Why: a copy is found by the bundle
    /// id of the app in front, so an app with no copy of its own opens its own tab, never another app's.
    @Test("every app preset opens an app tab of its own when no copy exists", arguments: AppPresets.all)
    func everyAppPresetOpensAnAppTabWhenNoCopyExists(preset: AppPreset) throws {
        let config = try Self.config()
        let entry = AppEditEntry.resolve(onScreen: .appView, preset: preset, in: config)
        #expect(entry == .appTab(preset), "preset \(preset.name) has no copy in the config")
    }

    /// Input: the app view on screen, Chrome's preset in front, a config whose groups hold Chrome's copy,
    /// and Chrome's pin naming that copy. Expected: `.copyTab(the copy)`. Why: the app's saved view is the
    /// copy Edit Bar opens, and an existing copy is never made a second time.
    @Test("the app view opens the copy the app's pin names")
    func theAppViewOpensTheCopyThePinned() throws {
        let copy = try Self.chromeCopy()
        let config = try Self.config(extra: copy, pin: copy.id.rawValue)
        let chrome = try EditAppTabFixtures.chrome()
        let entry = AppEditEntry.resolve(onScreen: .appView, preset: chrome, in: config)
        #expect(entry == .copyTab(copy.id))
    }

    /// Input: the app view on screen, Chrome's preset in front, a config that holds Chrome's copy and no
    /// pin entry for Chrome. Expected: `.copyTab(the copy)`. Why: a copy needs no pin to be found, so the
    /// group that carries the app opens whatever the saved pin says.
    @Test("the app view opens the copy an app has no pin entry for")
    func theAppViewOpensTheCopyFoundUnpinned() throws {
        let copy = try Self.chromeCopy()
        let config = try Self.config(extra: copy)
        let chrome = try EditAppTabFixtures.chrome()
        let entry = AppEditEntry.resolve(onScreen: .appView, preset: chrome, in: config)
        #expect(entry == .copyTab(copy.id))
    }

    /// Input: two copies of Chrome in the file, and Chrome's pin naming the second of them. Expected:
    /// `.copyTab(the second)`. Why: the app's saved view wins over file order, so the copy the user pinned
    /// is the copy Edit Bar opens.
    @Test("two copies of an app open the one the app's pin names")
    func twoCopiesOpenTheOneThePinNames() throws {
        let first = try Self.chromeCopy(id: "chrome-one")
        let second = try Self.chromeCopy(id: "chrome-two")
        let config = try Self.config(extra: first, extraToo: second, pin: second.id.rawValue)
        let chrome = try EditAppTabFixtures.chrome()
        let entry = AppEditEntry.resolve(onScreen: .appView, preset: chrome, in: config)
        #expect(entry == .copyTab(second.id))
    }

    /// Input: two copies of Chrome in the file and no pin entry for Chrome. Expected: `.copyTab(the
    /// first)`, the copy earlier in file order. Why: with no saved view to read, the lookup takes the first
    /// group in file order that carries the app.
    @Test("two copies of an app with no pin open the first one in file order")
    func twoCopiesWithNoPinOpenTheFirstInFileOrder() throws {
        let first = try Self.chromeCopy(id: "chrome-one")
        let second = try Self.chromeCopy(id: "chrome-two")
        let config = try Self.config(extra: first, extraToo: second)
        let chrome = try EditAppTabFixtures.chrome()
        let entry = AppEditEntry.resolve(onScreen: .appView, preset: chrome, in: config)
        #expect(entry == .copyTab(first.id))
    }

    /// Input: two copies of Chrome in the file and Chrome's pin holding the text of the app view id,
    /// `GroupID.appView.rawValue`. Expected: `.copyTab(the first)`. Why: that text names no group of the
    /// file, so it picks no copy and the lookup falls back to the first carrier in file order.
    @Test("a pin that holds the app view id names no copy and opens the first in file order")
    func aPinHoldingTheAppViewIDNamesNoCopy() throws {
        let first = try Self.chromeCopy(id: "chrome-one")
        let second = try Self.chromeCopy(id: "chrome-two")
        let config = try Self.config(extra: first, extraToo: second, pin: GroupID.appView.rawValue)
        let chrome = try EditAppTabFixtures.chrome()
        let entry = AppEditEntry.resolve(onScreen: .appView, preset: chrome, in: config)
        #expect(entry == .copyTab(first.id))
    }

    /// Input: the app view on screen, Chrome's preset in front, and a config whose last group is named
    /// "Chrome" and carries no app. Expected: `.appTab(Chrome)`. Why: the `app` mark is the only thing that
    /// makes a group a copy, so a group that only looks like one is never opened as one.
    @Test("a group named like the app with no app mark is no copy")
    func aGroupNamedLikeTheAppIsNoCopy() throws {
        let named = try Self.group(id: "chrome-named", name: "Chrome")
        let config = try Self.config(extra: named)
        let chrome = try EditAppTabFixtures.chrome()
        let entry = AppEditEntry.resolve(onScreen: .appView, preset: chrome, in: config)
        #expect(entry == .appTab(chrome))
    }

    /// Input: the app view on screen, Chrome's preset in front, and a config whose last group carries
    /// Safari's bundle id. Expected: `.appTab(Chrome)`. Why: a group is a copy only of the app it carries,
    /// so a copy of another app is no copy of Chrome, and Chrome opens its own tab.
    @Test("a group that carries another app is no copy of the app on screen")
    func aGroupCarryingAnotherAppIsNoCopy() throws {
        let safari = try #require(AppPresets.preset(for: safariBundleID), "Safari ships a built-in view")
        let other = try Self.group(id: "safari-copy", name: "Safari", app: safari.bundleID)
        let config = try Self.config(extra: other)
        let chrome = try EditAppTabFixtures.chrome()
        let entry = AppEditEntry.resolve(onScreen: .appView, preset: chrome, in: config)
        #expect(entry == .appTab(chrome))
    }

    /// Input: Chrome's copy on screen and Chrome's preset nil, which is an app with no built-in view in
    /// front or no app in front at all. Expected: `.group(the copy)`. Why: a copy is an ordinary group, so
    /// a group on screen is edited as the group it is and never turns into an app tab.
    @Test("the copy on screen is opened as its own group")
    func theCopyOnScreenIsOpenedAsItsOwnGroup() throws {
        let copy = try Self.chromeCopy()
        let config = try Self.config(extra: copy)
        let entry = AppEditEntry.resolve(onScreen: copy.id, preset: nil, in: config)
        #expect(entry == .group(copy.id))
    }

    /// Input: a plain group on screen, Chrome's preset in front and Chrome's copy in the file, which is
    /// what a view pinned to that other group and take-over off leave on screen. Expected: `.group(that
    /// group)`. Why: what the bar shows decides, not the app in front and not the copies in the file.
    @Test("a group on screen is opened as its own group with an app in front")
    func aGroupOnScreenIsOpenedAsItsOwnGroupWithAnAppInFront() throws {
        let copy = try Self.chromeCopy()
        let config = try Self.config(extra: copy)
        let chrome = try EditAppTabFixtures.chrome()
        let shown = try EditAppTabFixtures.groupID("group-2")
        let entry = AppEditEntry.resolve(onScreen: shown, preset: chrome, in: config)
        #expect(entry == .group(shown))
    }

    /// Input: a plain group on screen, Chrome's preset nil and Chrome's copy in the file. Expected:
    /// `.group(that group)`, the same answer as with the app in front. Why: a group on screen is edited as
    /// a group whatever the app in front is, so take-over off changes nothing here.
    @Test("a group on screen is opened as its own group with no app in front")
    func aGroupOnScreenIsOpenedAsItsOwnGroupWithNoAppInFront() throws {
        let copy = try Self.chromeCopy()
        let config = try Self.config(extra: copy)
        let shown = try EditAppTabFixtures.groupID("group-2")
        let entry = AppEditEntry.resolve(onScreen: shown, preset: nil, in: config)
        #expect(entry == .group(shown))
    }

    /// Input: the app view on screen, no app in front, and a config whose saved main view names "Group 2".
    /// Expected: `.group(group-2)`. Why: with no app in front there is no app view to open, so Edit Bar
    /// opens the group the bar's main view is, as `MainView.resolve(in:)` reads it.
    @Test("the app view with no app in front opens the saved main group")
    func theAppViewWithNoAppInFrontOpensTheSavedMainGroup() throws {
        var config = try Self.config()
        let saved = try EditAppTabFixtures.groupID("group-2")
        config.mainView = saved
        let entry = AppEditEntry.resolve(onScreen: .appView, preset: nil, in: config)
        #expect(entry == .group(saved))
    }

    /// Input: the app view on screen, no app in front and a config that names no main view. Expected:
    /// `.group(group-1)`, the first group of the file. Why: `MainView.resolve(in:)` falls to the first
    /// group that may be the Default Group, so Edit Bar opens the group the bar returns to.
    @Test("the app view with no app in front and no saved main view opens the first group")
    func theAppViewWithNoAppInFrontOpensTheFirstGroup() throws {
        let config = try Self.config()
        let first = try EditAppTabFixtures.groupID("group-1")
        let entry = AppEditEntry.resolve(onScreen: .appView, preset: nil, in: config)
        #expect(entry == .group(first))
    }

    /// Input: Safari's preset on screen, a Chrome copy in the file and Chrome pinned to it, so the only
    /// copy the file holds is Chrome's. Expected: `.appTab(Safari)`. Why: a copy is found by the bundle id
    /// of the app in front, so another app's copy is no copy of Safari and Safari opens its own tab.
    @Test("a copy of another app is no copy for the app on screen")
    func aCopyOfAnotherAppIsNoCopyForTheAppOnScreen() throws {
        let safari = try #require(AppPresets.preset(for: safariBundleID), "Safari ships a built-in view")
        let copy = try Self.chromeCopy()
        let config = try Self.config(extra: copy, pin: copy.id.rawValue)
        let entry = AppEditEntry.resolve(onScreen: .appView, preset: safari, in: config)
        #expect(entry == .appTab(safari))
    }

    /// Input: an app tab entry that ends discarded, and the tab open when it ended: the provisional app tab
    /// and another group. Expected: `GroupID.appView` for both. Why: Cancel, Esc and Discard throw the edit
    /// away and bring the bar back to the app's built-in view, whatever the session had open.
    @Test("discarding an app tab edit returns the app view whatever tab was open")
    func discardingAnAppTabEditReturnsTheAppViewWhateverTabWasOpen() throws {
        let chrome = try EditAppTabFixtures.chrome()
        let appTab = try EditAppTabFixtures.groupID("chrome")
        let other = try EditAppTabFixtures.groupID("group-2")
        let exit: AppEditExit = .discarded
        let entry = AppEditEntry.appTab(chrome)
        for tab in [appTab, other] {
            let after = entry.viewAfterLeaving(exit, openTab: tab, appTabID: appTab, appTabWritten: false)
            #expect(after == .appView, "the tab that was open was \(tab.rawValue)")
        }
    }

    /// Input: a copy tab entry that ends discarded, with the copy open. Expected: `GroupID.appView`. Why: a
    /// discarded edit leaves nothing changed, so the bar leaves the copy and shows the app's built-in view.
    @Test("discarding a copy tab edit returns the app view")
    func discardingACopyTabEditReturnsTheAppView() throws {
        let copy = try EditAppTabFixtures.groupID("chrome-copy")
        let entry = AppEditEntry.copyTab(copy)
        let after = entry.viewAfterLeaving(
            .discarded, openTab: copy, appTabID: nil, appTabWritten: false)
        #expect(after == .appView)
    }

    /// Input: a group entry, the open tab "Group 2", ended discarded. Expected: "Group 2", the tab that was
    /// open. Why: a group on screen is edited as today, and a discarded edit only leaves that group as it
    /// was.
    @Test("discarding a group edit keeps the group that was open")
    func discardingAGroupEditKeepsTheGroupThatWasOpen() throws {
        let g = try EditAppTabFixtures.groupID("group-1")
        let h = try EditAppTabFixtures.groupID("group-2")
        let after = AppEditEntry.group(g).viewAfterLeaving(
            .discarded, openTab: h, appTabID: nil, appTabWritten: false)
        #expect(after == h)
    }

    /// Input: an app tab entry that ends saved with the app tab open, and a saved file that holds a group
    /// with the app tab's id. Expected: the app tab, which is the copy now. Why: Done saves the copy, so
    /// the bar stays on the tab that shows what it wrote.
    @Test("saving an app tab edit that wrote its copy shows the app tab")
    func savingAnAppTabEditThatWroteItsCopyShowsTheAppTab() throws {
        let chrome = try EditAppTabFixtures.chrome()
        let appTab = try EditAppTabFixtures.groupID("chrome")
        let after = AppEditEntry.appTab(chrome).viewAfterLeaving(
            .saved, openTab: appTab, appTabID: appTab, appTabWritten: true)
        #expect(after == appTab)
    }

    /// Input: an app tab entry that ends saved with the app tab open and nothing of it in the saved file.
    /// Expected: `GroupID.appView`. Why: nothing changed means no copy was made, so the tab that was open
    /// holds nothing and the bar shows the app's built-in view instead.
    @Test("saving an app tab edit that changed nothing shows the app view")
    func savingAnAppTabEditThatChangedNothingShowsTheAppView() throws {
        let chrome = try EditAppTabFixtures.chrome()
        let appTab = try EditAppTabFixtures.groupID("chrome")
        let after = AppEditEntry.appTab(chrome).viewAfterLeaving(
            .saved, openTab: appTab, appTabID: appTab, appTabWritten: false)
        #expect(after == .appView)
    }

    /// Input: an app tab entry that ends saved with another group open and the app tab not written.
    /// Expected: that other group. Why: the session had moved to another tab, and an unchanged app tab
    /// makes no copy the bar would have to show.
    @Test("saving an app tab edit with another tab open shows that tab")
    func savingAnAppTabEditWithAnotherTabOpenShowsThatTab() throws {
        let chrome = try EditAppTabFixtures.chrome()
        let appTab = try EditAppTabFixtures.groupID("chrome")
        let other = try EditAppTabFixtures.groupID("group-2")
        let after = AppEditEntry.appTab(chrome).viewAfterLeaving(
            .saved, openTab: other, appTabID: appTab, appTabWritten: false)
        #expect(after == other)
    }

    /// Input: an app tab entry that ends saved with another group open and the app tab written. Expected:
    /// that other group, as it is when nothing was written. Why: the copy is in the file now, but the bar
    /// shows the tab that was open at Done.
    @Test("saving an app tab edit that wrote its copy with another tab open shows that tab")
    func savingAnAppTabEditThatWroteItsCopyWithAnotherTabOpenShowsThatTab() throws {
        let chrome = try EditAppTabFixtures.chrome()
        let appTab = try EditAppTabFixtures.groupID("chrome")
        let other = try EditAppTabFixtures.groupID("group-2")
        let after = AppEditEntry.appTab(chrome).viewAfterLeaving(
            .saved, openTab: other, appTabID: appTab, appTabWritten: true)
        #expect(after == other)
    }

    /// Input: a copy tab entry that ends saved with the copy itself open, no provisional app tab and
    /// nothing written. Expected: the copy. Why: Done saves and pins the copy again, so the bar stays on
    /// the copy the session opened for the app.
    @Test("saving a copy tab edit that had the copy open shows the copy")
    func savingACopyTabEditThatHadTheCopyOpenShowsTheCopy() throws {
        let copy = try EditAppTabFixtures.groupID("chrome-copy")
        let after = AppEditEntry.copyTab(copy).viewAfterLeaving(
            .saved, openTab: copy, appTabID: nil, appTabWritten: false)
        #expect(after == copy)
    }

    /// Input: a copy tab entry that ends saved with another group open. Expected: that other group. Why:
    /// the bar shows the tab that was open at Done, which is a group the user had moved to.
    @Test("saving a copy tab edit with another tab open shows that tab")
    func savingACopyTabEditWithAnotherTabOpenShowsThatTab() throws {
        let copy = try EditAppTabFixtures.groupID("chrome-copy")
        let other = try EditAppTabFixtures.groupID("group-3")
        let after = AppEditEntry.copyTab(copy).viewAfterLeaving(
            .saved, openTab: other, appTabID: nil, appTabWritten: false)
        #expect(after == other)
    }

    /// Input: a group entry, the open tab "Group 2", ended saved. Expected: "Group 2". Why: a group on
    /// screen is edited and left as today, so the bar shows the group the user was on.
    @Test("saving a group edit keeps the group that was open")
    func savingAGroupEditKeepsTheGroupThatWasOpen() throws {
        let g = try EditAppTabFixtures.groupID("group-1")
        let h = try EditAppTabFixtures.groupID("group-2")
        let after = AppEditEntry.group(g).viewAfterLeaving(
            .saved, openTab: h, appTabID: nil, appTabWritten: false)
        #expect(after == h)
    }

    /// Chrome's copy: a group named "Chrome" that carries Chrome's bundle id in `app`, the one mark that
    /// makes a group the copy of that app.
    ///
    /// - Parameter id: the text of the group id, which has to be a valid `GroupID`.
    /// - Returns: the group that carries Chrome.
    private static func chromeCopy(id: String = "chrome-copy") throws -> BarGroup {
        try group(id: id, name: "Chrome", app: EditAppTabFixtures.chromeBundleID)
    }

    /// One group these tests put next to the plain fixture groups.
    ///
    /// - Parameters:
    ///   - id: the text of the group id, which has to be a valid `GroupID`.
    ///   - name: the name the group shows.
    ///   - app: the bundle id the group carries under `app`, nil for an ordinary group.
    /// - Returns: the group.
    private static func group(id: String, name: String, app: String? = nil) throws -> BarGroup {
        BarGroup(id: try EditAppTabFixtures.groupID(id), name: name, items: [], app: app)
    }

    /// A config of the three plain fixture groups, "Group 1" to "Group 3", with `extra` and `extraToo`
    /// appended and Chrome's saved view set to `pin`. No group carries an app unless a test passes one, so
    /// the config holds no copy of any app unless a test adds it.
    ///
    /// - Parameters:
    ///   - extra: the group appended after the plain ones, nil for none.
    ///   - extraToo: a second group appended after `extra`, nil for none, which the two-copy tests need.
    ///   - pin: the text saved as the view Chrome opens, nil for no pin entry at all.
    /// - Returns: the config.
    private static func config(
        extra: BarGroup? = nil, extraToo: BarGroup? = nil, pin: String? = nil
    ) throws -> ConfigDocument {
        var document = try EditAppTabFixtures.plainConfig(groups: 3)
        if let extra {
            document.groups.append(extra)
        }
        if let extraToo {
            document.groups.append(extraToo)
        }
        if let pin {
            document.appMainViews[EditAppTabFixtures.chromeBundleID] = pin
        }
        return document
    }
}
