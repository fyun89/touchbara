import Testing

@testable import TouchbaraCore

/// The bundle id of Chrome, an app with a preset, whose list has an app view.
private let chromeID = BarViewsFixtures.chromeID

/// The bundle id of Finder, an app with no preset.
private let finderID = BarViewsFixtures.finderID

/// The bundle id of Mail, another app with no preset, whose list equals Finder's.
private let mailID = BarViewsFixtures.mailID

/// What one refresh of the stored view list does. The stored list always becomes the fresh one, so its app key
/// follows the app in front; the view state moves only when the list itself changed.
@Suite("Refreshing the stored view list")
struct ViewListRefreshTests {
    /// Input: Finder stored and Mail fresh, both with no preset on the two prebuilt groups, so the lists are equal.
    /// Expected: the list to store carries Mail's app key, and no view state moves. Why: an app switch between two
    /// apps with no preset must leave the key of the app in front in the stored list, since the pin is saved
    /// under the app's bundle id, which is that stored key, and a stale key would name the app before.
    @Test("an equal list stores the fresh app key and moves no view state")
    func anEqualListStoresTheFreshAppKeyAndMovesNoViewState() {
        let stored = BarViews(document: BarViewsFixtures.twoGroups, frontBundleID: finderID)
        let fresh = BarViews(document: BarViewsFixtures.twoGroups, frontBundleID: mailID)
        let refresh = ViewListRefresh(stored: stored, fresh: fresh)
        #expect(refresh.next.appKey == mailID, "the stored key follows the app in front")
        #expect(refresh.movesViewState == false, "an equal list moves no view state")
    }

    /// Input: the launch list with no app in front, then Finder fresh with no preset, so the lists are equal.
    /// Expected: the list to store carries Finder's app key, and no view state moves. Why: at launch no app is known
    /// yet, so the first app in front must still be stored with its key.
    @Test("the first app in front after launch gets its key with no view state moved")
    func theFirstAppInFrontAfterLaunchGetsItsKeyWithNoViewStateMoved() {
        let stored = BarViews(document: BarViewsFixtures.twoGroups, frontBundleID: nil)
        let fresh = BarViews(document: BarViewsFixtures.twoGroups, frontBundleID: finderID)
        let refresh = ViewListRefresh(stored: stored, fresh: fresh)
        #expect(refresh.next.appKey == finderID, "the first app in front is keyed")
        #expect(refresh.movesViewState == false, "the lists are equal, so no view state moves")
    }

    /// Input: Chrome stored and Finder fresh, so the lists differ, since Chrome's app view leaves the list.
    /// Expected: the fresh list is stored and the view state moves. Why: a changed list is the one change that moves
    /// the view state, which is how the bar sends a view that no longer holds to its main view.
    @Test("a changed list is stored and moves the view state")
    func aChangedListIsStoredAndMovesTheViewState() {
        let stored = BarViews(document: BarViewsFixtures.twoGroups, frontBundleID: chromeID)
        let fresh = BarViews(document: BarViewsFixtures.twoGroups, frontBundleID: finderID)
        let refresh = ViewListRefresh(stored: stored, fresh: fresh)
        #expect(refresh.next == fresh, "the fresh list is stored")
        #expect(refresh.movesViewState, "a changed list moves the view state")
    }

    /// Input: Finder stored and Finder fresh, the same list with the same key. Expected: that list is stored and no
    /// view state moves. Why: a rebuild with nothing changed must never let a held slider go by itself.
    @Test("an unchanged list stores itself and moves no view state")
    func anUnchangedListStoresItselfAndMovesNoViewState() {
        let finder = BarViews(document: BarViewsFixtures.twoGroups, frontBundleID: finderID)
        let refresh = ViewListRefresh(stored: finder, fresh: finder)
        #expect(refresh.next == finder)
        #expect(refresh.next.appKey == finderID)
        #expect(refresh.movesViewState == false, "nothing changed, so no view state moves")
    }
}
