import Testing

@testable import TouchbaraCore

/// The bundle id of Chrome, the app with a preset whose app view joins the switch in these tests.
private let chromeID = BarViewsFixtures.chromeID

/// The group id of the prebuilt function-keys group, the first group of a new file.
private let functionKeys = BarViewsFixtures.functionKeys

/// The group id of the prebuilt media-keys group, the second group of a new file.
private let mediaKeys = BarViewsFixtures.mediaKeys

/// The id of the app view, which the switch reaches last while an app with a preset is in front.
private let appView = GroupID.appView

/// The group id of `text`. A text that is not an id fails the test loudly and names it, so a typo in a test
/// id cannot pass quietly as nil.
private func groupID(_ text: String) throws -> GroupID {
    try #require(GroupID(text), "'\(text)' is not a group id")
}

/// The group ids of `texts`, in the order given.
private func groupIDs(_ texts: [String]) throws -> [GroupID] {
    try texts.map { try groupID($0) }
}

/// The policy a state runs with: `seconds` to wait, and `clicks` for what a counted press does.
private func policy(_ seconds: Int = 5, _ clicks: ReturnClicks = .one) -> ReturnPolicy {
    ReturnPolicy(seconds: seconds, clicks: clicks)
}

/// The list the switch sees while an app with a preset is in front: the groups in order, then the app view.
private func listWithAppView(_ groups: [GroupID]) -> [GroupID] {
    groups + [appView]
}

/// The views the switch lands on in `steps` presses from `state`, in order. Each press selects the next view the
/// way the switch button does, so the walk shows the whole cycle and where it stops.
private func switchWalk(from state: GroupModeState, in ids: [GroupID], steps: Int) -> [GroupID] {
    var walker = state
    var landed: [GroupID] = []
    for _ in 0..<steps {
        guard let next = walker.nextGroup(in: ids) else { break }
        walker.select(next)
        landed.append(next)
    }
    return landed
}

/// The app view as the last view of the switch, and the view that fn steps past while an app with a preset is in
/// front. The switch and fn both go from the app view to the first group.
@Suite("The app view in the switch and in fn")
struct GroupModeStateAppViewCycleTests {
    // Input: one group `alpha` and the app view, the bar on `alpha`, pressing the switch twice. Expected: the switch
    // lands on the app view, then back on `alpha`. Why: the app view is the last view of the switch, so the wrap rule
    // returns to the first group, and one group plus the app view is a cycle of two.
    @Test("one group and the app view cycle group, app view, group")
    func oneGroupAndTheAppViewCycle() throws {
        let alpha = try groupID("alpha")
        let ids = listWithAppView([alpha])
        #expect(switchWalk(from: GroupModeState(selected: alpha), in: ids, steps: 2) == [appView, alpha])
    }

    // Input: two groups `alpha` and `beta` and the app view, the bar on `alpha`, pressing the switch three times.
    // Expected: the switch lands on `beta`, then the app view, then back on `alpha`. Why: with two groups the app view
    // is the third view, and the wrap rule returns the cycle to the first group.
    @Test("two groups and the app view run through the three views and wrap to the first group")
    func twoGroupsAndTheAppViewRunThroughAndWrap() throws {
        let alpha = try groupID("alpha")
        let beta = try groupID("beta")
        let ids = listWithAppView([alpha, beta])
        let walk = switchWalk(from: GroupModeState(selected: alpha), in: ids, steps: 3)
        #expect(walk == [beta, appView, alpha])
    }

    // Input: three groups `alpha`, `beta` and `gamma` and the app view, the bar on `alpha`, pressing the switch four
    // times. Expected: the switch lands on `beta`, `gamma`, the app view, then `alpha` again. Why: the app view joins
    // the wrap rule as the last view, so no view of the list is skipped on the way round.
    @Test("three groups and the app view run through the four views and wrap")
    func threeGroupsAndTheAppViewRunThroughAndWrap() throws {
        let alpha = try groupID("alpha")
        let beta = try groupID("beta")
        let gamma = try groupID("gamma")
        let ids = listWithAppView([alpha, beta, gamma])
        let walk = switchWalk(from: GroupModeState(selected: alpha), in: ids, steps: 4)
        #expect(walk == [beta, gamma, appView, alpha])
    }

    // Input: Function Keys, Media Keys and a coding group, Chrome in front with take-over on and pinned to Media
    // Keys, so the bar's main view is Media Keys. The bar starts on that main view and presses the switch four
    // times. Expected: the switch lands on the coding group, the app view, Function Keys and Media Keys. Why:
    // the switch goes from the app view to the first group. Before this the switch went back to the main view
    // from the app view and skipped Function Keys.
    @Test("from a pinned main view the switch reaches every view, the first group included")
    func theSwitchFromTheAppViewReachesTheFirstGroup() throws {
        let coding = try BarViewsFixtures.codingGroup()
        let groups = PrebuiltGroups.all + [coding]
        let document = BarViewsFixtures.document(
            groups: groups, appMainViews: [chromeID: mediaKeys.rawValue], takeOver: true)
        let views = BarViews(document: document, frontBundleID: chromeID)
        #expect(views.main == mediaKeys)
        let walk = switchWalk(from: GroupModeState(selected: views.main), in: views.ids, steps: 4)
        #expect(walk == [coding.id, appView, functionKeys, mediaKeys])
    }

    // Input: the app view selected with fn held, over a list of one, two or three groups and the app view.
    // Expected: the bar shows the first group. Why: fn steps forward from the app view, the last view of the list,
    // and wraps to the first group, the same rule the switch follows.
    @Test("fn held on the app view shows the first group", arguments: [1, 2, 3])
    func fnHeldOnTheAppViewShowsTheFirstGroup(groupCount: Int) throws {
        let groups = try groupIDs(Array(["alpha", "beta", "gamma"].prefix(groupCount)))
        let state = GroupModeState(selected: appView, isFnHeld: true)
        #expect(state.visible(in: listWithAppView(groups), choice: .nextGroup) == groups[0])
    }

    // Input: two groups with the bar on the second group and fn held, and one group with the bar on that group and
    // fn held, each with the app view in the list. Expected: fn shows the app view in both lists. Why: fn holds the
    // next view of the switch, and the app view comes next after the last group.
    @Test("fn held on the last group shows the app view")
    func fnHeldOnTheLastGroupShowsTheAppView() throws {
        let alpha = try groupID("alpha")
        let beta = try groupID("beta")
        let onLast = GroupModeState(selected: beta, isFnHeld: true)
        #expect(onLast.visible(in: listWithAppView([alpha, beta]), choice: .nextGroup) == appView)
        let onOnly = GroupModeState(selected: alpha, isFnHeld: true)
        #expect(onOnly.visible(in: listWithAppView([alpha]), choice: .nextGroup) == appView)
    }

    // Input: one group and no app view, the bar on that group, with fn up and with fn held. Expected: there is no
    // next group, and fn shows that same group. Why: with no app with a preset in front the list holds one view, so
    // the switch has nothing to switch to and fn has nothing to step to.
    @Test("one group without an app view has no switch and fn shows that group")
    func oneGroupWithoutAnAppViewHasNoSwitch() throws {
        let group = try groupID("alpha")
        let ids = [group]
        #expect(GroupModeState(selected: group).nextGroup(in: ids) == nil)
        #expect(GroupModeState(selected: group, isFnHeld: true).visible(in: ids, choice: .nextGroup) == group)
    }

    // Input: a document of no groups with Chrome in front, so the list holds the app view alone, the bar on the app
    // view, with fn up and with fn held. Expected: the list is the app view alone, the switch has no next view, and
    // fn leaves the app view on screen. Why: a list of one view has nothing to switch to and nothing for fn to step to.
    @Test("with no group the app view alone has no switch and fn leaves it on screen")
    func noGroupLeavesTheAppViewAlone() {
        let views = BarViews(document: BarViewsFixtures.document(groups: []), frontBundleID: chromeID)
        #expect(views.ids == [appView])
        #expect(GroupModeState(selected: appView).nextGroup(in: views.ids) == nil)
        #expect(
            GroupModeState(selected: appView, isFnHeld: true).visible(in: views.ids, choice: .nextGroup)
                == appView)
    }

    // Input: one group and the app view with fn held and the bar on the group. The group is shown, then the app
    // view is shown. Expected: showing the group under fn selects the app view and the bar shows the group, and
    // showing the app view under fn selects the group and the bar shows the app view. Why: showing a view under fn
    // selects the view before it in the cycle, and with one group the cycle is two views that wrap both ways.
    @Test("with one group and the app view, showing either view under fn shows that view")
    func showingEitherViewUnderFnShowsIt() throws {
        let group = try groupID("alpha")
        let ids = listWithAppView([group])
        var state = GroupModeState(selected: group, isFnHeld: true)
        state.show(group, in: ids, choice: .nextGroup)
        #expect(state.selected == appView)
        #expect(state.visible(in: ids, choice: .nextGroup) == group)
        state.show(appView, in: ids, choice: .nextGroup)
        #expect(state.selected == group)
        #expect(state.visible(in: ids, choice: .nextGroup) == appView)
    }

    // Input: two groups and the app view with fn up and the bar on the first group, then the app view is shown.
    // Expected: the app view is selected and shown. Why: with fn up, showing a view selects it, as it does for a
    // group.
    @Test("showing the app view with fn up selects it")
    func showingTheAppViewWithFnUpSelectsIt() throws {
        let alpha = try groupID("alpha")
        let beta = try groupID("beta")
        let ids = listWithAppView([alpha, beta])
        var state = GroupModeState(selected: alpha)
        state.show(appView, in: ids, choice: .nextGroup)
        #expect(state.selected == appView)
        #expect(state.visible(in: ids, choice: .nextGroup) == appView)
    }

    // Input: three groups and the app view with fn held and the bar on the second group. The first group is shown,
    // then the app view. Expected: showing the first group selects the app view, which is the view before it, so the
    // bar shows the first group; showing the app view selects the last group, so the bar shows the app view. Why:
    // the step back under fn wraps over the whole cycle, the app view included.
    @Test("with three groups and the app view, showing a view under fn steps back and wraps")
    func showingUnderFnWrapsOverTheWholeCycle() throws {
        let alpha = try groupID("alpha")
        let beta = try groupID("beta")
        let gamma = try groupID("gamma")
        let ids = listWithAppView([alpha, beta, gamma])
        var state = GroupModeState(selected: beta, isFnHeld: true)
        state.show(alpha, in: ids, choice: .nextGroup)
        #expect(state.selected == appView)
        #expect(state.visible(in: ids, choice: .nextGroup) == alpha)
        state.show(appView, in: ids, choice: .nextGroup)
        #expect(state.selected == gamma)
        #expect(state.visible(in: ids, choice: .nextGroup) == appView)
    }
}

/// The switch pressed from the app view with take-over on and off. It goes to the first group, and that
/// group counts down only when it is not the main view.
@Suite("The switch from the app view with take-over on and off")
struct GroupModeStateAppViewSwitchTests {
    // Input: Chrome in front with take-over on over the two prebuilt groups, so the main view is the app view. The
    // bar is on the app view and the switch is pressed at 100. Expected: the switch lands on Function Keys, the first
    // group, which is not the main view, so it is temporary and counts down a policy from the press. Why: the switch
    // from the app view goes to the first group, and a temporary group returns to the main view after its countdown.
    @Test("take-over on: the switch from the app view lands on the first group and counts down")
    func takeOverOnSwitchLandsOnTheFirstGroupAndCountsDown() throws {
        let views = BarViews(document: BarViewsFixtures.document(takeOver: true), frontBundleID: chromeID)
        var state = GroupModeState(selected: appView)
        #expect(views.main == appView)
        let next = try #require(state.nextGroup(in: views.ids))
        #expect(next == functionKeys)
        state.select(next)
        state.sync(main: views.main, in: views.ids, policy: policy(), now: 100)
        #expect(state.isTemporary(main: views.main, in: views.ids))
        #expect(state.returnTimer.hasExpired(at: 104.9) == false)
        #expect(state.returnTimer.hasExpired(at: 105))
    }

    // Input: as above, with the saved main view set to Media Keys, so the app view is still the main view while
    // Chrome is in front with take-over on. Expected: the switch from the app view lands on Function Keys, the first
    // group, and not on the saved main view. Why: the switch goes from the app view to the first group
    // whatever the main view is.
    @Test("take-over on with a saved main view: the switch from the app view still lands on the first group")
    func takeOverOnSwitchIgnoresTheSavedMainView() {
        let document = BarViewsFixtures.document(mainView: mediaKeys, takeOver: true)
        let views = BarViews(document: document, frontBundleID: chromeID)
        #expect(views.main == appView)
        #expect(GroupModeState(selected: appView).nextGroup(in: views.ids) == functionKeys)
    }

    // Input: Chrome in front with take-over off over the two prebuilt groups, so the main view is Function Keys. The
    // bar is on Chrome's temporary app view, which is started at 100, and the switch is pressed at 101. Expected: the
    // switch lands on Function Keys, which is the main view, so the countdown stops. Why: a switch that lands on the
    // main view has nothing to return to, so no countdown runs.
    @Test("take-over off: the switch from the app view lands on the main view and stops the countdown")
    func takeOverOffSwitchToTheMainViewStopsTheCountdown() throws {
        let views = BarViews(document: BarViewsFixtures.document(takeOver: false), frontBundleID: chromeID)
        var state = GroupModeState(selected: appView)
        #expect(views.main == functionKeys)
        state.sync(main: views.main, in: views.ids, policy: policy(), now: 100)
        #expect(state.returnTimer.isRunning)
        let next = try #require(state.nextGroup(in: views.ids))
        #expect(next == functionKeys)
        state.select(next)
        state.sync(main: views.main, in: views.ids, policy: policy(), now: 101)
        #expect(state.isTemporary(main: views.main, in: views.ids) == false)
        #expect(state.returnTimer.isRunning == false)
    }

    // Input: Chrome in front with take-over off and the saved main view set to Media Keys. The bar is on Chrome's
    // temporary app view and the switch is pressed at 100. Expected: the switch lands on Function Keys, the first
    // group, which is not the main view, so the countdown runs from the press. Why: the switch goes from
    // the app view to the first group whatever the main view is, and that group is temporary here.
    @Test(
        "take-over off with a saved main view: the switch from the app view lands on the first group and counts down"
    )
    func takeOverOffSwitchWithASavedMainCountsDown() throws {
        let document = BarViewsFixtures.document(mainView: mediaKeys, takeOver: false)
        let views = BarViews(document: document, frontBundleID: chromeID)
        var state = GroupModeState(selected: appView)
        #expect(views.main == mediaKeys)
        let next = try #require(state.nextGroup(in: views.ids))
        #expect(next == functionKeys)
        state.select(next)
        state.sync(main: views.main, in: views.ids, policy: policy(), now: 100)
        #expect(state.isTemporary(main: views.main, in: views.ids))
        #expect(state.returnTimer.isRunning)
        #expect(state.returnTimer.hasExpired(at: 104.9) == false)
        #expect(state.returnTimer.hasExpired(at: 105))
    }
}
