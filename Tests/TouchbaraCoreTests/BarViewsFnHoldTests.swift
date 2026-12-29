import Testing

@testable import TouchbaraCore

/// The group id of the prebuilt media-keys group.
private let mediaKeys = PrebuiltGroups.mediaKeys.id

/// The group id of the prebuilt function-keys group.
private let functionKeys = PrebuiltGroups.functionKeys.id

@Suite("The holding-fn choice carried by the bar's view list")
struct BarViewsFnHoldTests {
    // Input: the two prebuilt groups with media keys as the saved choice, and no app in front. Expected: the
    // list carries media keys. Why: the list holds the choice the file names, the way the bar reads it.
    @Test("the list carries the choice the file names")
    func carriesTheSavedChoice() {
        let document = ConfigDocument(groups: PrebuiltGroups.all, fnHold: .group(mediaKeys))
        #expect(BarViews(document: document, frontBundleID: nil).fnHold == .group(mediaKeys))
    }

    // Input: the two prebuilt groups and no saved choice. Expected: the list carries Function Keys. Why: a
    // file that names no choice holds the default, and the list shows it.
    @Test("the list carries Function Keys when the file names no choice")
    func carriesTheDefaultWhenNoneIsSaved() {
        let bar = BarViews(document: BarViewsFixtures.twoGroups, frontBundleID: nil)
        #expect(bar.fnHold == .group(functionKeys))
    }

    // Input: the two prebuilt groups, Chrome in front so the app view is on the list, and a saved choice that
    // is the app view's id. Expected: the app view is on the list, and the choice is Function Keys. Why: the
    // choice is read against the file's groups only, so the app view can never be the choice that a hand edit
    // names.
    @Test("a saved app view id falls back to Function Keys, though the app view is on the list")
    func aSavedAppViewIdFallsBackToFunctionKeys() {
        let document = ConfigDocument(groups: PrebuiltGroups.all, fnHold: .group(GroupID.appView))
        let bar = BarViews(document: document, frontBundleID: BarViewsFixtures.chromeID)
        #expect(bar.ids.contains(GroupID.appView), "the app view is on the list")
        #expect(bar.fnHold == .group(functionKeys))
    }

    // Input: a file whose own group has the app view's id, so that group hides the app view, and the same
    // saved choice. Expected: the choice is kept, since the file has a group with that id. Why: a group the
    // file holds is a group, whatever its id, so the choice is the group the file names.
    @Test("a saved app view id that a group of the file holds is kept")
    func aSavedAppViewIdThatAGroupHoldsIsKept() {
        let hidden = BarGroup(
            id: GroupID.appView, name: "Hidden", symbol: PrebuiltGroups.mediaKeys.symbol, items: [])
        let document = ConfigDocument(groups: PrebuiltGroups.all + [hidden], fnHold: .group(GroupID.appView))
        let bar = BarViews(document: document, frontBundleID: BarViewsFixtures.chromeID)
        #expect(bar.fnHold == .group(GroupID.appView))
    }

    // Input: two lists over the same groups that differ only in the saved choice. Expected: the two are
    // equal, though their choices differ. Why: the choice moves no view state, so a change of it lets no held
    // slider go.
    @Test("two lists that differ only in the choice are equal")
    func listsThatDifferOnlyInTheChoiceAreEqual() {
        let nextGroup = ConfigDocument(groups: PrebuiltGroups.all, fnHold: .nextGroup)
        let mediaChoice = ConfigDocument(groups: PrebuiltGroups.all, fnHold: .group(mediaKeys))
        let before = BarViews(document: nextGroup, frontBundleID: nil)
        let after = BarViews(document: mediaChoice, frontBundleID: nil)
        #expect(before.fnHold != after.fnHold)
        #expect(before == after)
    }

    // Input: a stored list with the Next group choice, and a fresh list over the same groups with media keys.
    // Expected: the list to store is the fresh one, and the view state does not move. Why: the stored list
    // takes the fresh choice on every refresh, and an equal list moves nothing.
    @Test("a refresh stores the fresh choice and moves no view state")
    func aRefreshStoresTheFreshChoice() {
        let nextGroup = ConfigDocument(groups: PrebuiltGroups.all, fnHold: .nextGroup)
        let mediaChoice = ConfigDocument(groups: PrebuiltGroups.all, fnHold: .group(mediaKeys))
        let stored = BarViews(document: nextGroup, frontBundleID: nil)
        let fresh = BarViews(document: mediaChoice, frontBundleID: nil)
        let refresh = ViewListRefresh(stored: stored, fresh: fresh)
        #expect(refresh.next.fnHold == .group(mediaKeys))
        #expect(refresh.movesViewState == false)
    }
}
