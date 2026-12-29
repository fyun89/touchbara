import Testing

@testable import TouchbaraCore

/// The bundle id of Chrome, the app with a preset whose app view these tests read.
private let chromeID = BarViewsFixtures.chromeID

/// The bundle id of Finder, an app with no preset, whose saved choice these tests read.
private let finderID = BarViewsFixtures.finderID

/// The group id of the prebuilt function-keys group, the first group of a new file.
private let functionKeys = BarViewsFixtures.functionKeys

/// The group id of the prebuilt media-keys group, the group these tests save as a choice.
private let mediaKeys = BarViewsFixtures.mediaKeys

/// The rules every app shares: `savedChoice(in:bundleID:app:)` is the one reader of an app's saved choice,
/// `normalView(in:for:)` is the view an app shows with no saved choice, and `resolve(in:frontBundleID:app:)` answers
/// the saved choice first and the normal view after it.
@Suite("The saved choice of an app and its normal view")
struct MainViewSavedChoiceTests {
    /// Input: Chrome's preset, take-over on, and the two prebuilt groups with no main view. Expected: the app view.
    /// Why: an app with a preset takes the bar over by default, so its normal view is its app view.
    @Test("the normal view of an app with a preset and take-over on is the app view")
    func theNormalViewOfAPresetWithTakeOverOnIsTheAppView() throws {
        let chrome = try BarViewsFixtures.preset(chromeID)
        #expect(MainView.normalView(in: BarViewsFixtures.twoGroups, for: chrome) == .appView)
    }

    /// Input: Chrome's preset, take-over off, and the whole bar's main view saved as media keys. Expected: media
    /// keys. Why: with take-over off the app view is not the normal view, so the whole bar's main view answers.
    @Test("the normal view of an app with a preset and take-over off is the whole bar's main view")
    func theNormalViewOfAPresetWithTakeOverOffIsTheWholeBarMainView() throws {
        let chrome = try BarViewsFixtures.preset(chromeID)
        let document = BarViewsFixtures.document(mainView: mediaKeys, takeOver: false)
        #expect(MainView.normalView(in: document, for: chrome) == mediaKeys)
    }

    /// Input: no preset for the app (nil), take-over on, and the whole bar's main view saved as media keys.
    /// Expected: media keys. Why: an app with no preset has no app view, so take-over never makes one its normal view.
    @Test("the normal view of an app with no preset is the whole bar's main view, even with take-over on")
    func theNormalViewWithNoPresetIsTheWholeBarMainView() {
        let document = BarViewsFixtures.document(mainView: mediaKeys, takeOver: true)
        #expect(MainView.normalView(in: document, for: nil) == mediaKeys)
    }

    /// Input: Finder's saved choice saved as media keys, read for Finder with no preset. Expected: media keys.
    /// Why: the one reader honours a saved group choice for any app, the apps without a preset included.
    @Test("the saved choice of an app with no preset is its saved group")
    func theSavedChoiceOfAnAppWithNoPresetIsItsSavedGroup() {
        let document = BarViewsFixtures.document(appMainViews: [finderID: mediaKeys.rawValue])
        #expect(MainView.savedChoice(in: document, bundleID: finderID, app: nil) == mediaKeys)
    }

    /// Input: Chrome's saved choice saved as the app view text, read once with Chrome's preset and once with no app
    /// view (`app` nil). Expected: the app view with the preset, and no choice without it. Why: the app view is a
    /// choice only for an app that has one to show, so with none the entry is skipped and the reader answers nil.
    @Test("a saved app view is a choice only for an app that has an app view")
    func aSavedAppViewIsAChoiceOnlyWithAnAppView() throws {
        let chrome = try BarViewsFixtures.preset(chromeID)
        let document = BarViewsFixtures.document(appMainViews: [chromeID: "touchbara-app-view"])
        #expect(MainView.savedChoice(in: document, bundleID: chromeID, app: chrome) == .appView)
        #expect(MainView.savedChoice(in: document, bundleID: chromeID, app: nil) == nil)
    }

    /// Input: Chrome's saved choice naming "gone", which no group has, then text that is no group id, then no entry
    /// at all, each read with Chrome's preset. Expected: nil for all three. Why: a removed group, text that is no id
    /// and a missing entry are no saved choice, so the reader answers nil and never rewrites the file.
    @Test("a removed group, text that is no id and a missing entry are no saved choice")
    func aSkippedEntryIsNoSavedChoice() throws {
        let chrome = try BarViewsFixtures.preset(chromeID)
        let removed = BarViewsFixtures.document(appMainViews: [chromeID: "gone"])
        let noID = BarViewsFixtures.document(appMainViews: [chromeID: "Not An Id!"])
        let missing = BarViewsFixtures.document(appMainViews: [:])
        #expect(MainView.savedChoice(in: removed, bundleID: chromeID, app: chrome) == nil)
        #expect(MainView.savedChoice(in: noID, bundleID: chromeID, app: chrome) == nil)
        #expect(MainView.savedChoice(in: missing, bundleID: chromeID, app: chrome) == nil)
    }

    /// Input: Finder's saved choice saved as media keys, and the same document answered for Finder in front and for
    /// no app in front. Expected: media keys for Finder and function keys with no app. Why: the answer reads the
    /// saved choice of the app in front only, so with no app in front no choice is read.
    @Test("the answer reads the saved choice of the app in front only")
    func theAnswerReadsOnlyTheFrontAppsChoice() {
        let document = BarViewsFixtures.document(
            mainView: functionKeys, appMainViews: [finderID: mediaKeys.rawValue])
        #expect(MainView.resolve(in: document, frontBundleID: finderID, app: nil) == mediaKeys)
        #expect(MainView.resolve(in: document, frontBundleID: nil, app: nil) == functionKeys)
    }
}
