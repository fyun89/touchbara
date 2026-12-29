import Testing

@testable import TouchbaraCore

/// The bundle id of Chrome, the app with a preset that most of these tests put in front.
private let chromeID = BarViewsFixtures.chromeID

/// The bundle id of Finder, an app with no preset.
private let finderID = BarViewsFixtures.finderID

/// The bundle id of Mail, another app with no preset.
private let mailID = BarViewsFixtures.mailID

/// The group id of the prebuilt function-keys group, the first group of a new file.
private let functionKeys = BarViewsFixtures.functionKeys

/// The group id of the prebuilt media-keys group, the second group of a new file.
private let mediaKeys = BarViewsFixtures.mediaKeys

/// The id of the app view, which is the main view while take-over is on and an app with a preset is in front.
private let appView = GroupID.appView

/// The policy a state runs with: `seconds` to wait, and `clicks` for what a counted press does.
private func policy(_ seconds: Int = 5, _ clicks: ReturnClicks = .one) -> ReturnPolicy {
    ReturnPolicy(seconds: seconds, clicks: clicks)
}

/// The countdown of a focus change: the settings that a change of view carries into the timer. A policy that changes
/// takes effect at once and starts a whole new wait, and a policy that never returns stops the run.
@Suite("The countdown and the policy around a focus change")
struct GroupModeStateViewChangeCountdownTests {
    // Input: Finder in front with a temporary Media Keys view started at 100, then focus moves to Mail at 101 and
    // back to Finder at 103, all keeping the view. Expected: the countdown still ends at 105, the first deadline.
    // Why: a change that keeps the view only brings the timer in step, and a running timer keeps its deadline, so
    // repeated changes cannot push the return away.
    @Test("repeated focus changes that keep the temporary view leave the first deadline")
    func repeatedKeptFocusChangesLeaveTheFirstDeadline() {
        let document = BarViewsFixtures.document(takeOver: false)
        let finder = BarViews(document: document, frontBundleID: finderID)
        let mail = BarViews(document: document, frontBundleID: mailID)
        var state = GroupModeState(selected: mediaKeys)
        state.sync(main: finder.main, in: finder.ids, policy: policy(), now: 100)
        state.viewsChanged(from: finder, to: mail, policy: policy(), now: 101)
        state.viewsChanged(from: mail, to: finder, policy: policy(), now: 103)
        #expect(state.selected == mediaKeys)
        #expect(state.returnTimer.hasExpired(at: 104.9) == false)
        #expect(state.returnTimer.hasExpired(at: 105))
    }

    // Input: Finder in front with a temporary Media Keys view started at 100 on a five-second policy. Focus moves to
    // Mail at 101, which keeps the view, and the policy changes to ten seconds in the same change. Expected: the
    // countdown runs from 101 for ten seconds and ends at 111, not at 105. Why: a changed policy acts first, so the
    // new settings start a whole new wait.
    @Test("a policy change on a kept view restarts the countdown with the new seconds")
    func aPolicyChangeOnAKeptViewRestartsTheCountdown() {
        let document = BarViewsFixtures.document(takeOver: false)
        let finder = BarViews(document: document, frontBundleID: finderID)
        let mail = BarViews(document: document, frontBundleID: mailID)
        var state = GroupModeState(selected: mediaKeys)
        state.sync(main: finder.main, in: finder.ids, policy: policy(), now: 100)
        state.viewsChanged(from: finder, to: mail, policy: policy(10, .one), now: 101)
        #expect(state.selected == mediaKeys)
        #expect(state.returnTimer.hasExpired(at: 110.9) == false)
        #expect(state.returnTimer.hasExpired(at: 111))
    }

    // Input: Finder in front with a temporary Media Keys view started at 100, then focus moves to Mail at 101, which
    // keeps the view, under a policy that never returns on its own. Expected: the view stays on Media Keys and no
    // countdown runs. Why: a policy that never returns stops the run at once, so the view waits for the user.
    @Test("a policy that never returns stops the countdown of a kept view and the view stays")
    func aPolicyThatNeverReturnsStopsTheCountdown() {
        let document = BarViewsFixtures.document(takeOver: false)
        let finder = BarViews(document: document, frontBundleID: finderID)
        let mail = BarViews(document: document, frontBundleID: mailID)
        var state = GroupModeState(selected: mediaKeys)
        state.sync(main: finder.main, in: finder.ids, policy: policy(), now: 100)
        state.viewsChanged(from: finder, to: mail, policy: policy(5, .off), now: 101)
        #expect(state.selected == mediaKeys)
        #expect(state.returnTimer.isRunning == false)
        #expect(state.returnTimer.hasExpired(at: 1000) == false)
    }
}

/// The same app in front again, and the take-over setting turned on or off, around the view on screen. A change of
/// take-over follows the new main view; a change that leaves the main view as it was keeps the view on screen.
@Suite("The same app in front again and the take-over setting")
struct GroupModeStateViewChangeSettingsTests {
    // Input: Chrome in front with take-over on, so its app view is the main view, and a temporary Media Keys view
    // started at 100. Chrome is activated again at 103 with the same list. Expected: Media Keys stays on screen and
    // the countdown still ends at 105. Why: the same app in front again changes nothing, so the timer is left alone.
    @Test("the same app in front again leaves a temporary group and its countdown alone")
    func theSameAppInFrontAgainLeavesATemporaryGroup() {
        let document = BarViewsFixtures.document(takeOver: true)
        let chrome = BarViews(document: document, frontBundleID: chromeID)
        var state = GroupModeState(selected: mediaKeys)
        state.sync(main: chrome.main, in: chrome.ids, policy: policy(), now: 100)
        state.viewsChanged(from: chrome, to: chrome, policy: policy(), now: 103)
        #expect(state.selected == mediaKeys)
        #expect(state.returnTimer.hasExpired(at: 104.9) == false)
        #expect(state.returnTimer.hasExpired(at: 105))
    }

    // Input: Chrome in front with take-over off, so its main view is Function Keys, and the bar on Chrome's temporary
    // app view started at 100. Chrome is activated again at 103. Expected: the app view stays on screen and its
    // countdown still ends at 105. Why: the same app is still in front, so its temporary app view keeps its return.
    @Test("the same app in front again leaves a temporary app view and its countdown alone")
    func theSameAppInFrontAgainLeavesATemporaryAppView() {
        let document = BarViewsFixtures.document(takeOver: false)
        let chrome = BarViews(document: document, frontBundleID: chromeID)
        var state = GroupModeState(selected: appView)
        state.sync(main: chrome.main, in: chrome.ids, policy: policy(), now: 100)
        state.viewsChanged(from: chrome, to: chrome, policy: policy(), now: 103)
        #expect(state.selected == appView)
        #expect(state.returnTimer.hasExpired(at: 104.9) == false)
        #expect(state.returnTimer.hasExpired(at: 105))
    }

    // Input: Chrome in front with take-over off, so the main view is Function Keys, and the bar on Function Keys.
    // Take-over is turned on at 101, which makes Chrome's app view the main view.
    // Expected: the bar shows Chrome's app view and no countdown runs. Why: the take-over setting follows the new main
    // view, and a main view has nothing to return to.
    @Test("turning take-over on while the bar is on the group main moves it to the app view")
    func turningTakeOverOnMovesTheBarToTheAppView() {
        let before = BarViews(document: BarViewsFixtures.document(takeOver: false), frontBundleID: chromeID)
        let after = BarViews(document: BarViewsFixtures.document(takeOver: true), frontBundleID: chromeID)
        var state = GroupModeState(selected: functionKeys)
        state.sync(main: before.main, in: before.ids, policy: policy(), now: 100)
        state.viewsChanged(from: before, to: after, policy: policy(), now: 101)
        #expect(state.selected == appView)
        #expect(state.returnTimer.isRunning == false)
    }

    // Input: Chrome in front with take-over on, so the bar is on Chrome's app view as its main view. Take-over is
    // turned off at 101. Expected: the bar shows Function Keys and no countdown runs. Why: the main view is now
    // Function Keys, so the bar goes to the new main view.
    @Test("turning take-over off while the bar is on the app view moves it to the group main")
    func turningTakeOverOffMovesTheBarToTheGroupMain() {
        let before = BarViews(document: BarViewsFixtures.document(takeOver: true), frontBundleID: chromeID)
        let after = BarViews(document: BarViewsFixtures.document(takeOver: false), frontBundleID: chromeID)
        var state = GroupModeState(selected: appView)
        state.sync(main: before.main, in: before.ids, policy: policy(), now: 100)
        state.viewsChanged(from: before, to: after, policy: policy(), now: 101)
        #expect(state.selected == functionKeys)
        #expect(state.returnTimer.isRunning == false)
    }

    // Input: Chrome in front with take-over off, so the main view is Function Keys, and a temporary Media Keys view
    // started at 100. Take-over is turned on at 102, which makes the app view the main view. Expected: the bar shows
    // Chrome's app view and the countdown stops. Why: the main view changed key while the bar was on a temporary view,
    // so the bar goes to the new main view.
    @Test(
        "turning take-over on while a temporary group shows moves the bar to the app view and stops the countdown"
    )
    func turningTakeOverOnWhileATemporaryGroupShowsMovesTheBar() {
        let before = BarViews(document: BarViewsFixtures.document(takeOver: false), frontBundleID: chromeID)
        let after = BarViews(document: BarViewsFixtures.document(takeOver: true), frontBundleID: chromeID)
        var state = GroupModeState(selected: mediaKeys)
        state.sync(main: before.main, in: before.ids, policy: policy(), now: 100)
        state.viewsChanged(from: before, to: after, policy: policy(), now: 102)
        #expect(state.selected == appView)
        #expect(state.returnTimer.isRunning == false)
    }

    // Input: Chrome in front with take-over off, the bar on Chrome's temporary app view started at 100. Take-over is
    // turned on at 102, so the app view becomes the main view. Expected: the bar stays on the app view, which is now
    // its main view, and the countdown stops. Why: a temporary app view that becomes the main view has nothing to
    // return to.
    @Test(
        "turning take-over on while a temporary app view shows makes it the main view and stops the countdown"
    )
    func turningTakeOverOnMakesTheTemporaryAppViewTheMainView() {
        let before = BarViews(document: BarViewsFixtures.document(takeOver: false), frontBundleID: chromeID)
        let after = BarViews(document: BarViewsFixtures.document(takeOver: true), frontBundleID: chromeID)
        var state = GroupModeState(selected: appView)
        state.sync(main: before.main, in: before.ids, policy: policy(), now: 100)
        state.viewsChanged(from: before, to: after, policy: policy(), now: 102)
        #expect(after.main == appView)
        #expect(state.selected == appView)
        #expect(state.isTemporary(main: after.main, in: after.ids) == false)
        #expect(state.returnTimer.isRunning == false)
    }

    // Input: Chrome in front with a pin to Media Keys, so the main view is Media Keys whatever take-over says. The bar
    // is on a temporary Function Keys view started at 100. Take-over is turned off at 102. Expected: the bar stays on
    // Function Keys and the countdown still ends at 105. Why: the pin holds the main view, so the main view did not
    // change and the temporary view keeps its return.
    @Test("turning take-over while a pin holds the main view keeps a temporary group and its countdown")
    func turningTakeOverWhileAPinHoldsTheMainViewKeepsTheGroup() {
        let pins = [chromeID: mediaKeys.rawValue]
        let before = BarViews(
            document: BarViewsFixtures.document(appMainViews: pins, takeOver: true), frontBundleID: chromeID)
        let after = BarViews(
            document: BarViewsFixtures.document(appMainViews: pins, takeOver: false), frontBundleID: chromeID)
        #expect(before.main == mediaKeys)
        #expect(after.main == mediaKeys)
        var state = GroupModeState(selected: functionKeys)
        state.sync(main: before.main, in: before.ids, policy: policy(), now: 100)
        state.viewsChanged(from: before, to: after, policy: policy(), now: 102)
        #expect(state.selected == functionKeys)
        #expect(state.returnTimer.hasExpired(at: 104.9) == false)
        #expect(state.returnTimer.hasExpired(at: 105))
    }

    // Input: Chrome in front with take-over off, the bar on a temporary app view started at 100, and the Media Keys
    // group removed at 101, which leaves Function Keys as the only group and the main view. Expected: the app view
    // stays on screen and its countdown still ends at 105. Why: the main view and the app did not change, so the
    // temporary app view keeps its return.
    @Test("a group removed while a temporary app view shows keeps the app view when the main view stays")
    func aGroupRemovedWhileATemporaryAppViewShowsKeepsTheAppView() {
        let before = BarViews(document: BarViewsFixtures.document(takeOver: false), frontBundleID: chromeID)
        let after = BarViews(
            document: BarViewsFixtures.document(groups: [PrebuiltGroups.functionKeys], takeOver: false),
            frontBundleID: chromeID)
        var state = GroupModeState(selected: appView)
        state.sync(main: before.main, in: before.ids, policy: policy(), now: 100)
        state.viewsChanged(from: before, to: after, policy: policy(), now: 101)
        #expect(after.main == functionKeys)
        #expect(state.selected == appView)
        #expect(state.returnTimer.hasExpired(at: 104.9) == false)
        #expect(state.returnTimer.hasExpired(at: 105))
    }
}
