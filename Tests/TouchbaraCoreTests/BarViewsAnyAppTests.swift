import Testing

@testable import TouchbaraCore

/// The bar view tests for apps with no preset. Every app keeps its own saved choice in `bar.appMainViews`, the
/// apps without their own buttons included, so such an app answers with its saved choice and is keyed by its
/// bundle id, while it still has no app view to join the switch.
@Suite("The view list of the bar for an app with no preset")
struct BarViewsAnyAppTests {
    /// Input: the whole bar's main view saved as function keys, Finder's saved choice saved as media keys, and
    /// Finder in front with no preset. Expected: the bar's main view is media keys, and the switch still holds
    /// the two groups only. Why: an app with no preset keeps its own saved choice, and it still has no app view
    /// to add to the switch.
    @Test("an app with no preset answers with its own saved choice")
    func anAppWithNoPresetAnswersWithItsOwnSavedChoice() {
        let document = BarViewsFixtures.document(
            mainView: BarViewsFixtures.functionKeys,
            appMainViews: [BarViewsFixtures.finderID: BarViewsFixtures.mediaKeys.rawValue])
        let views = BarViews(document: document, frontBundleID: BarViewsFixtures.finderID)
        #expect(views.main == BarViewsFixtures.mediaKeys)
        #expect(views.ids == [BarViewsFixtures.functionKeys, BarViewsFixtures.mediaKeys])
    }

    /// Input: Finder in front with no preset, take-over on, and Finder's saved choice saved as the app view text.
    /// Expected: the whole bar's main view, function keys, and the switch holds the two groups only. Why: the app
    /// view is only for an app with a preset, so a saved app view names nothing for Finder and the normal view
    /// answers.
    @Test("a saved app view of an app with no preset is skipped")
    func aSavedAppViewOfAnAppWithNoPresetIsSkipped() {
        let document = BarViewsFixtures.document(
            appMainViews: [BarViewsFixtures.finderID: "touchbara-app-view"], takeOver: true)
        let views = BarViews(document: document, frontBundleID: BarViewsFixtures.finderID)
        #expect(views.main == BarViewsFixtures.functionKeys)
        #expect(views.ids == [BarViewsFixtures.functionKeys, BarViewsFixtures.mediaKeys])
    }

    /// Input: Finder in front with no preset, and Finder's saved choice naming "gone", which no group of the
    /// document has. Expected: function keys, the whole bar's main view, and the saved text is still "gone".
    /// Why: a saved choice of a removed group is skipped for every app, and reading the answer never rewrites it.
    @Test("a saved choice of a removed group is skipped for an app with no preset")
    func aRemovedGroupChoiceOfAnAppWithNoPresetIsSkipped() {
        let document = BarViewsFixtures.document(appMainViews: [BarViewsFixtures.finderID: "gone"])
        let views = BarViews(document: document, frontBundleID: BarViewsFixtures.finderID)
        #expect(views.main == BarViewsFixtures.functionKeys)
        #expect(
            document.appMainViews[BarViewsFixtures.finderID] == "gone", "the skipped choice is not rewritten")
    }

    /// Input: the whole bar's main view saved as function keys, Finder's saved choice saved as media keys, and no
    /// app in front. Expected: function keys and no app key. Why: with no app in front no app's saved choice is
    /// read, so the whole bar's main view stands.
    @Test("with no app in front no app's saved choice is read")
    func withNoAppInFrontNoAppChoiceIsRead() {
        let document = BarViewsFixtures.document(
            mainView: BarViewsFixtures.functionKeys,
            appMainViews: [BarViewsFixtures.finderID: BarViewsFixtures.mediaKeys.rawValue])
        let views = BarViews(document: document, frontBundleID: nil)
        #expect(views.main == BarViewsFixtures.functionKeys)
        #expect(views.appKey == nil)
    }

    /// Input: Finder and then Mail in front, both with no preset, on the two prebuilt groups with no saved choice.
    /// Expected: the two views are equal, while their app keys are each app's own bundle id and differ. Why: an app
    /// with no preset has a key of its own, but the bundle id is left out of equality, so moving between two such
    /// apps changes nothing a held slider depends on.
    @Test("two apps with no preset give equal views though their app keys differ")
    func twoAppsWithNoPresetGiveEqualViewsThoughTheirKeysDiffer() {
        let finder = BarViews(document: BarViewsFixtures.twoGroups, frontBundleID: BarViewsFixtures.finderID)
        let mail = BarViews(document: BarViewsFixtures.twoGroups, frontBundleID: BarViewsFixtures.mailID)
        #expect(finder == mail, "the bundle id is not part of equality")
        #expect(finder.appKey == BarViewsFixtures.finderID)
        #expect(mail.appKey == BarViewsFixtures.mailID)
    }

    /// Input: Chrome in front with take-over on, Chrome's saved choice saved as the app view text, and a group
    /// that holds the app view id, which hides the app view. Expected: no app, and function keys as the bar's
    /// main view. Why: a hidden app view is no app view for the bar, so the app's saved app view is skipped.
    @Test("a saved app view is skipped while a group hides the app view")
    func aSavedAppViewIsSkippedWhileAGroupHidesTheAppView() {
        let collision = BarGroup(id: .appView, name: "Touchbara App View", items: [])
        let document = ConfigDocument(
            groups: PrebuiltGroups.all + [collision],
            appMainViews: [BarViewsFixtures.chromeID: "touchbara-app-view"], appViewsTakeOver: true)
        let views = BarViews(document: document, frontBundleID: BarViewsFixtures.chromeID)
        #expect(views.app == nil)
        #expect(views.main == BarViewsFixtures.functionKeys)
    }
}
