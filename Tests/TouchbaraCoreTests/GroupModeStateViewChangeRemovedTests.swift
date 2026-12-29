import Testing

@testable import TouchbaraCore

/// The bundle id of Finder, an app with no preset, so the view list of these tests is the groups alone.
private let finderID = BarViewsFixtures.finderID

/// The group id of the prebuilt function-keys group, the first group of a new file.
private let functionKeys = BarViewsFixtures.functionKeys

/// The group id of the prebuilt media-keys group, the second group of a new file.
private let mediaKeys = BarViewsFixtures.mediaKeys

/// The policy a state runs with: five seconds to wait and one counted press, the settings of a new file.
private func policy() -> ReturnPolicy {
    ReturnPolicy(seconds: 5, clicks: .one)
}

/// A temporary group that leaves the view list while the bar shows it has nothing left to show, so the bar goes to
/// the new main view and the countdown stops.
@Suite("A temporary group removed from the view list")
struct GroupModeStateViewChangeRemovedTests {
    // Input: Finder in front with take-over off, three groups (Function Keys, Media Keys and a coding group) and the
    // coding group saved as the main view. The bar is on a temporary Media Keys view started at 100. At 101 Media Keys
    // leaves the list and the main view stays the coding group. Expected: the bar goes to the coding group, the new
    // main view, and no countdown runs. Why: the view on screen is gone, so the bar goes back to the main view, not to
    // the first group of the new list.
    @Test(
        "a temporary group that the new list no longer has goes to the new main view and stops the countdown"
    )
    func aRemovedTemporaryGroupGoesToTheNewMainView() throws {
        let coding = try BarViewsFixtures.codingGroup()
        let before = BarViews(
            document: BarViewsFixtures.document(
                groups: PrebuiltGroups.all + [coding], mainView: coding.id, takeOver: false),
            frontBundleID: finderID)
        let after = BarViews(
            document: BarViewsFixtures.document(
                groups: [PrebuiltGroups.functionKeys, coding], mainView: coding.id, takeOver: false),
            frontBundleID: finderID)
        var state = GroupModeState(selected: mediaKeys)
        state.sync(main: before.main, in: before.ids, policy: policy(), now: 100)
        #expect(state.returnTimer.isRunning)
        state.viewsChanged(from: before, to: after, policy: policy(), now: 101)
        #expect(before.main == coding.id)
        #expect(after.main == coding.id)
        #expect(state.selected == coding.id)
        #expect(state.returnTimer.isRunning == false)
    }
}
