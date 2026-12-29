import Testing

@testable import TouchbaraCore

/// The apps the list tests name. Chrome, Safari, Herdr and Rex have a preset; Finder and Mail have none.
private let chromeID = BarViewsFixtures.chromeID
private let safariID = BarViewsFixtures.safariID
private let herdrID = BarViewsFixtures.herdrID
private let rexID = BarViewsFixtures.rexID
private let finderID = BarViewsFixtures.finderID
private let mailID = BarViewsFixtures.mailID
/// Touchbara's own bundle id in these tests, which the list is built to give no row. It has no preset.
private let touchbaraID = "com.example.touchbara"
private let functionKeys = BarViewsFixtures.functionKeys
private let mediaKeys = BarViewsFixtures.mediaKeys

/// The apps the test Mac has installed, keyed by bundle id. A bundle id that is not a key is not installed.
private let installedApps: [String: InstalledApp] = [
    chromeID: InstalledApp(name: "Google Chrome", iconPath: "/Applications/Google Chrome.app"),
    finderID: InstalledApp(name: "Finder", iconPath: "/System/Library/CoreServices/Finder.app"),
    mailID: InstalledApp(name: "mail", iconPath: "/System/Applications/Mail.app"),
    safariID: InstalledApp(name: "Safari", iconPath: "/Applications/Safari.app")
]

/// The lookup the list reads installed apps through: a fake over `apps`, which answers nil for any other bundle id.
private func lookup(_ apps: [String: InstalledApp]) -> (String) -> InstalledApp? {
    { apps[$0] }
}

/// The list of the apps with their own choice, built from `document` as Touchbara, with the apps of `installedApps`
/// installed.
private func list(_ document: ConfigDocument) -> AppChoicesModel {
    AppChoicesModel(document: document, ownBundleID: touchbaraID, installedApp: lookup(installedApps))
}

/// The group items of the prebuilt groups, as the pop-ups list them, with no mark: Function Keys and Media Keys.
private let prebuiltItems = [
    ViewMenuItem(
        view: functionKeys, title: "Function Keys", symbolCandidates: ["keyboard", "square.grid.2x2"]),
    ViewMenuItem(view: mediaKeys, title: "Media Keys", symbolCandidates: ["music.note", "square.grid.2x2"])
]

/// The list "Apps with their own choice" of the Bar block, as `AppChoicesModel` builds it from a config. Each row is
/// one saved choice that the bar still acts on, sorted by name. A stale entry is no row, and the list and the bar read
/// the saved choice through the same `MainView.savedChoice`. Nothing here reads or writes a file.
@Suite("The list of apps with their own choice in the Bar block")
struct AppChoicesModelTests {
    /// Input: saved choices for Google Chrome, Finder, mail and Safari, whose names sort case-insensitively. Expected:
    /// the rows are Finder, Google Chrome, mail, Safari, in that order. Why: rows are sorted by name without regard to
    /// case, so a lower-case name sorts with the others and not after them.
    @Test("the rows are sorted by name, without regard to case")
    func theRowsAreSortedByNameWithoutRegardToCase() {
        let document = BarViewsFixtures.document(appMainViews: [
            chromeID: mediaKeys.rawValue, finderID: functionKeys.rawValue, mailID: mediaKeys.rawValue,
            safariID: GroupID.appView.rawValue
        ])
        #expect(list(document).rows.map(\.bundleID) == [finderID, chromeID, mailID, safariID])
    }

    /// Input: two apps that both show the name "Tool", with bundle ids com.b.tool and com.a.tool. Expected: com.a.tool
    /// comes first. Why: rows with one name keep a fixed order by bundle id, so the list does not change between reads.
    @Test("rows with one name are sorted by bundle id")
    func rowsWithOneNameAreSortedByBundleID() {
        let document = BarViewsFixtures.document(appMainViews: [
            "com.b.tool": mediaKeys.rawValue, "com.a.tool": mediaKeys.rawValue
        ])
        let tool = AppChoicesModel(document: document, ownBundleID: touchbaraID) { _ in
            InstalledApp(name: "Tool", iconPath: "/Tool.app")
        }
        #expect(tool.rows.map(\.bundleID) == ["com.a.tool", "com.b.tool"])
    }

    /// Input: entries that name a group the config lacks (Chrome), text that is no group id (Finder), an app view for
    /// an app with no preset (Mail), and a valid choice (Rex, media keys). Expected: only the valid entry is a row.
    /// Why: the list skips what `MainView.savedChoice` skips, so a stale entry is no row and the bar shows its normal
    /// view.
    @Test("a stale entry is no row, and only the saved choices the bar acts on are listed")
    func aStaleEntryIsNoRow() {
        let document = BarViewsFixtures.document(appMainViews: [
            chromeID: "gone", finderID: "Not An Id!", mailID: GroupID.appView.rawValue,
            rexID: mediaKeys.rawValue
        ])
        #expect(list(document).rows.map(\.bundleID) == [rexID])
    }

    /// Input: a saved entry for Touchbara's own bundle id (media keys, as a hand edit could leave it) and one for
    /// Chrome (media keys), with Touchbara's bundle id given to the list. Expected: Chrome has a row and Touchbara has
    /// none. Why: the bar never acts on Touchbara's entry, since it builds no view list for Touchbara, so the list must
    /// not give it a pop-up or a remove button.
    @Test("Touchbara's own bundle id gets no row, and another app's saved choice still does")
    func touchbaraNeverGetsARow() {
        let document = BarViewsFixtures.document(appMainViews: [
            touchbaraID: mediaKeys.rawValue, chromeID: mediaKeys.rawValue
        ])
        #expect(list(document).rows.map(\.bundleID) == [chromeID])
    }

    /// Input: Chrome's choice is the app view, and a group the config holds has the app view's id, so that group hides
    /// the app view. Expected: Chrome has no row. Why: a group with the app view's id hides the app view for every app,
    /// so the choice is stale for the bar, and the list agrees with the bar.
    @Test("a group that takes the app view's id makes an app view choice stale")
    func aGroupThatHidesTheAppViewMakesItsChoiceStale() {
        let hidden = BarGroup(id: GroupID.appView, name: "Hidden", items: [])
        let document = BarViewsFixtures.document(
            groups: PrebuiltGroups.all + [hidden], appMainViews: [chromeID: GroupID.appView.rawValue])
        #expect(list(document).rows.isEmpty)
    }

    /// Input: take-over on, and Chrome's saved choice is its app view, which is also its normal view. Expected: the row
    /// is listed with the app view as its choice, and its pop-up marks "Chrome buttons (normal)". Why: an entry that
    /// equals the normal view stays listed, so a later change of the main view does not hide a choice that still acts.
    @Test("an entry equal to the normal view is still listed, and its pop-up marks it normal")
    func anEntryEqualToTheNormalViewIsListedWithTheMark() throws {
        let document = BarViewsFixtures.document(appMainViews: [chromeID: GroupID.appView.rawValue])
        let row = try #require(list(document).rows.first)
        #expect(row.choice == .appView)
        #expect(row.items.map(\.title) == ["Function Keys", "Media Keys", "Chrome buttons (normal)"])
    }

    /// Input: Chrome's choice is media keys with take-over on, so its normal view is its app view. Expected: the pop-up
    /// lists Function Keys and Media Keys with their icon names, then the app view with the app's icon, and only the
    /// app view is marked. Why: the pop-up lists the groups in config order and the app's own buttons after them.
    @Test(
        "the pop-up lists the groups in config order, then the app's own buttons, with the normal one marked")
    func thePopUpListsTheGroupsThenTheAppsOwnButtons() throws {
        let document = BarViewsFixtures.document(appMainViews: [chromeID: mediaKeys.rawValue])
        let row = try #require(list(document).rows.first)
        let appButtons = ViewMenuItem(view: .appView, title: "Chrome buttons (normal)", symbolCandidates: [])
        #expect(row.items == prebuiltItems + [appButtons])
    }

    /// Input: Chrome's choice is media keys with take-over off, so the main view, function keys, is its normal view.
    /// Expected: Function Keys is marked "(normal)" and the app's buttons are listed unmarked. Why: with take-over off
    /// the app view is an ordinary choice, and only the view the app shows with no choice carries the mark.
    @Test("with take-over off, the group the bar returns to is marked and the app's buttons are not")
    func withTakeOverOffTheGroupIsMarkedNotTheAppsButtons() throws {
        let document = BarViewsFixtures.document(
            mainView: functionKeys, appMainViews: [chromeID: mediaKeys.rawValue], takeOver: false)
        let row = try #require(list(document).rows.first)
        #expect(row.items.map(\.title) == ["Function Keys (normal)", "Media Keys", "Chrome buttons"])
    }

    /// Input: Finder has media keys as its choice and no preset, so it has no app view. Expected: the pop-up lists the
    /// two groups only, and marks Function Keys as the normal view. Why: an app with no buttons of its own has no app
    /// view to list, and the group the bar returns to is its normal view.
    @Test("an app with no buttons of its own has no app view in its pop-up")
    func anAppWithNoButtonsHasNoAppViewInItsPopUp() throws {
        let document = BarViewsFixtures.document(appMainViews: [finderID: mediaKeys.rawValue])
        let row = try #require(list(document).rows.first)
        #expect(row.items.map(\.title) == ["Function Keys (normal)", "Media Keys"])
    }

    /// Input: Finder's choice is function keys, read first with function keys as the main view and then with media
    /// keys as the main view. Expected: the mark moves to Media Keys, and the row keeps function keys as its choice.
    /// Why: the normal view is read now, so a change of the main view moves the mark and never changes a saved choice.
    @Test("the normal mark moves with the main view, and the row keeps its choice")
    func theNormalMarkMovesWithTheMainView() throws {
        let saved: [String: String] = [finderID: functionKeys.rawValue]
        let before = try #require(
            list(BarViewsFixtures.document(mainView: functionKeys, appMainViews: saved)).rows.first)
        let after = try #require(
            list(BarViewsFixtures.document(mainView: mediaKeys, appMainViews: saved)).rows.first)
        #expect(before.items.map(\.title) == ["Function Keys (normal)", "Media Keys"])
        #expect(after.items.map(\.title) == ["Function Keys", "Media Keys (normal)"])
        #expect(after.choice == functionKeys)
    }

    /// Input: an app view choice for each app with a preset, with take-over off and no app installed, so each row is
    /// named by its preset. Expected: the rows are Chrome, Herdr, Rex and Safari, and each pop-up's app view item is
    /// "<Short name> buttons". Why: the app view item is named by the short name of the preset.
    @Test("each app's own buttons are named by the short name of its preset")
    func eachAppsOwnButtonsAreNamedByTheShortNameOfItsPreset() {
        let views = [chromeID, safariID, herdrID, rexID].map { ($0, GroupID.appView.rawValue) }
        let document = BarViewsFixtures.document(
            mainView: functionKeys, appMainViews: Dictionary(uniqueKeysWithValues: views), takeOver: false)
        let rows = AppChoicesModel(document: document, ownBundleID: touchbaraID) { _ in nil }.rows
        #expect(rows.map(\.bundleID) == [chromeID, herdrID, rexID, safariID])
        #expect(
            rows.compactMap { $0.items.last?.title }
                == ["Chrome buttons", "Herdr buttons", "Rex buttons", "Safari buttons"])
    }

    /// Input: Google Chrome is installed under its own name and icon path, and its choice is media keys. Expected: the
    /// row shows "Google Chrome" with no mark, reads as installed, and carries the icon path of the installed app. Why:
    /// an installed app's name and icon come from the injected lookup, not from the preset.
    @Test("an installed app's row shows its own name and icon path, with no not-installed mark")
    func anInstalledAppsRowShowsItsOwnNameAndIconPath() throws {
        let document = BarViewsFixtures.document(appMainViews: [chromeID: mediaKeys.rawValue])
        let row = try #require(list(document).rows.first)
        #expect(row.name == "Google Chrome")
        #expect(row.label == "Google Chrome")
        #expect(row.isInstalled)
        #expect(row.iconPath == "/Applications/Google Chrome.app")
    }

    /// Input: Rex has a preset, is not installed, and its choice is media keys. Expected: the row is named "Rex", reads
    /// "Rex (not installed)", is not installed, and has no icon path. Why: an app that is not installed falls back to
    /// the short name of its preset, marks it as not installed, and gets the generic icon.
    @Test("an uninstalled app with a preset is named by its short name and says so")
    func anUninstalledAppWithAPresetIsNamedByItsShortName() throws {
        let document = BarViewsFixtures.document(appMainViews: [rexID: mediaKeys.rawValue])
        let row = try #require(list(document).rows.first)
        #expect(row.name == "Rex")
        #expect(row.label == "Rex (not installed)")
        #expect(row.isInstalled == false)
        #expect(row.iconPath == nil)
    }

    /// Input: an app with no preset that is not installed, with bundle id com.example.gone and media keys as its
    /// choice. Expected: the row is named by its bundle id and reads "com.example.gone (not installed)". Why: with no
    /// preset and no install, the bundle id is the only name the list has for the app.
    @Test("an uninstalled app with no preset is named by its bundle id and says so")
    func anUninstalledAppWithNoPresetIsNamedByItsBundleID() throws {
        let gone = "com.example.gone"
        let document = BarViewsFixtures.document(appMainViews: [gone: mediaKeys.rawValue])
        let row = try #require(list(document).rows.first)
        #expect(row.name == gone)
        #expect(row.label == "com.example.gone (not installed)")
    }

    /// Input: Rex is not installed, its choice is media keys, and a group holds the app view's id, which hides
    /// Rex's app view. Expected: the row is still named "Rex (not installed)". Why: the name comes from the app's
    /// preset, which Rex has even when the bar cannot show its app view.
    @Test("an uninstalled app keeps its preset's name when a group hides its app view")
    func anUninstalledAppKeepsItsPresetNameWhenAGroupHidesItsAppView() throws {
        let hidden = BarGroup(id: GroupID.appView, name: "Hidden", items: [])
        let document = BarViewsFixtures.document(
            groups: PrebuiltGroups.all + [hidden], appMainViews: [rexID: mediaKeys.rawValue])
        let row = try #require(list(document).rows.first)
        #expect(row.label == "Rex (not installed)")
    }

    /// Input: Google Chrome's row, with its name. Expected: the remove tooltip is "Use the normal view for Google
    /// Chrome", the pop-up's accessible name is "View for Google Chrome", and the remove button's is "Remove Google
    /// Chrome's choice". Why: the tooltip and the accessible names say which app they act on.
    @Test("the row names its app in the remove tooltip and the accessible names")
    func theRowNamesItsAppInTheTooltipAndTheAccessibleNames() throws {
        let document = BarViewsFixtures.document(appMainViews: [chromeID: mediaKeys.rawValue])
        let row = try #require(list(document).rows.first)
        #expect(row.removeTooltip == "Use the normal view for Google Chrome")
        #expect(row.popUpAccessibleName == "View for Google Chrome")
        #expect(row.removeAccessibleName == "Remove Google Chrome's choice")
    }

    /// Input: a new config with no saved choice, so no app has its own choice. Expected: the list has no
    /// rows, and it keeps its heading and empty text. Why: an empty list shows the empty text in place of
    /// its rows.
    @Test("with no saved choice the list has no rows, and it keeps its heading and empty text")
    func withNoSavedChoiceTheListIsEmptyWithItsWords() {
        #expect(list(.defaults).rows.isEmpty)
        #expect(AppChoicesModel.heading == "Apps with their own view")
        #expect(
            AppChoicesModel.emptyText
                == "No app has its own choice. To give one, pin a view on the bar while that app is in front."
        )
    }

    /// Input: Chrome's saved choice is media keys. Expected: the row carries Chrome's bundle id and that choice, which
    /// its pop-up and its remove button act on. Why: a pick or a removal needs the bundle id and the view the row
    /// shows.
    @Test("a row holds the bundle id and the saved choice that its pop-up and remove act on")
    func aRowHoldsTheBundleIDAndTheSavedChoice() throws {
        let document = BarViewsFixtures.document(appMainViews: [chromeID: mediaKeys.rawValue])
        let row = try #require(list(document).rows.first)
        #expect(row.bundleID == chromeID)
        #expect(row.choice == mediaKeys)
    }

    /// Input: several saved entries, some valid and some stale, with take-over on. Expected: for every entry, the view
    /// the bar shows for its app is the row's choice when it has a row, and the app's normal view when it has none.
    /// Why: the list and the bar read each saved entry the same way, so they never disagree about a stale entry.
    @Test("the list and the bar agree about every saved entry")
    func theListAndTheBarAgreeAboutEverySavedEntry() {
        let document = BarViewsFixtures.document(
            mainView: functionKeys,
            appMainViews: [
                chromeID: mediaKeys.rawValue, safariID: GroupID.appView.rawValue, finderID: "gone",
                mailID: GroupID.appView.rawValue, rexID: "Not An Id!"
            ])
        let rows = list(document).rows
        let chosen = Dictionary(uniqueKeysWithValues: rows.map { ($0.bundleID, $0.choice) })
        #expect(Set(chosen.keys) == [chromeID, safariID])
        for bundleID in document.appMainViews.keys {
            let preset = BarViews.appPreset(for: bundleID, in: document)
            let shown = MainView.resolve(in: document, frontBundleID: bundleID, app: preset)
            let expected = chosen[bundleID] ?? AppChoiceRule.normalView(for: bundleID, in: document)
            #expect(shown == expected, Comment(rawValue: bundleID))
        }
    }
}
