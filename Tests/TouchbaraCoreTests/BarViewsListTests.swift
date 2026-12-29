import Testing

@testable import TouchbaraCore

/// Whether the switch lists one view. The bar's switch and the status menu both ask this, so the app view is on
/// the list by one rule in both places: an app with a preset in front lists it, and so does a group of the file
/// that holds its id, since that group hides the app view and takes its place.
@Suite("Whether the switch lists a view")
struct BarViewsListTests {
    /// Input: the two prebuilt groups and a third group whose id is the app view id, with no app in front.
    /// Expected: `lists` is true for the app view id and `app` is nil. Why: the group is a row of the status
    /// menu, so a choice of it must reach the bar as the switch does.
    @Test("a group that holds the app view id lists it with no app in front")
    func aGroupWithTheAppViewIDListsItWithNoAppInFront() {
        let views = BarViews(document: collisionDocument(), frontBundleID: nil)
        #expect(views.app == nil)
        #expect(views.lists(.appView))
    }

    /// Input: the same document with Chrome in front, which has a preset. Expected: `lists` is true for the app
    /// view id and `app` is still nil. Why: the group hides the app view, so Chrome adds no second view for the
    /// one id.
    @Test("a group that holds the app view id lists it with Chrome in front")
    func aGroupWithTheAppViewIDListsItWithChromeInFront() {
        let views = BarViews(document: collisionDocument(), frontBundleID: BarViewsFixtures.chromeID)
        #expect(views.app == nil)
        #expect(views.lists(.appView))
    }

    /// Input: the two prebuilt groups with Chrome in front. Expected: `lists` is true for the app view id and for
    /// both prebuilt group ids. Why: an app with a preset adds its view to the list and keeps the groups on it.
    @Test("Chrome in front lists the app view and both prebuilt groups")
    func chromeInFrontListsTheAppViewAndBothGroups() {
        let views = BarViews(document: BarViewsFixtures.twoGroups, frontBundleID: BarViewsFixtures.chromeID)
        #expect(views.lists(.appView))
        #expect(views.lists(BarViewsFixtures.functionKeys))
        #expect(views.lists(BarViewsFixtures.mediaKeys))
    }

    /// Input: the two prebuilt groups with Finder in front, which has no preset, and then with no app in front.
    /// Expected: in both, `lists` is false for the app view id and true for both group ids. Why: an app with no
    /// preset adds no app view, so the app view is listed only when a group of the file holds its id.
    @Test("no preset in front keeps the app view off the list and the groups on it")
    func noPresetInFrontKeepsTheAppViewOffTheList() {
        let finder = BarViews(document: BarViewsFixtures.twoGroups, frontBundleID: BarViewsFixtures.finderID)
        let noApp = BarViews(document: BarViewsFixtures.twoGroups, frontBundleID: nil)
        #expect(!finder.lists(.appView))
        #expect(finder.lists(BarViewsFixtures.functionKeys))
        #expect(finder.lists(BarViewsFixtures.mediaKeys))
        #expect(!noApp.lists(.appView))
        #expect(noApp.lists(BarViewsFixtures.functionKeys))
        #expect(noApp.lists(BarViewsFixtures.mediaKeys))
    }

    /// Input: the two prebuilt groups with Chrome in front, and the id `coding`, which no view of the bar holds.
    /// Expected: `lists` is false for `coding`. Why: the list holds only the ids of the bar's views, so a choice of
    /// any other id is not listed.
    @Test("an id that no view of the bar holds is not listed")
    func anIDNoViewOfTheBarHoldsIsNotListed() throws {
        let coding = try BarViewsFixtures.groupID("coding")
        let views = BarViews(document: BarViewsFixtures.twoGroups, frontBundleID: BarViewsFixtures.chromeID)
        #expect(!views.lists(coding))
    }

    /// The two prebuilt groups and a third group whose id is the app view id, named "Touchbara App View", the way
    /// a config file written by hand can hold it.
    private func collisionDocument() -> ConfigDocument {
        let collision = BarGroup(id: .appView, name: "Touchbara App View", items: [])
        return ConfigDocument(groups: PrebuiltGroups.all + [collision])
    }
}
