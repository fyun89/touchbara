import Testing

@testable import TouchbaraCore

/// The bundle id of Chrome, the app with a preset that most of these tests put in front.
private let chromeID = BarViewsFixtures.chromeID

/// The bundle id of Safari, the second app with a preset.
private let safariID = BarViewsFixtures.safariID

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

/// The set of pauses `reasons`, written as a literal so a test can compare the pauses of a timer with one.
private func pauses(_ reasons: ReturnPause...) -> Set<ReturnPause> {
    Set(reasons)
}

/// A focus change moves the bar to the new main view when the main view changes key, or when the app view it was on
/// goes. Otherwise the view on screen is kept, with its countdown.
@Suite("A focus change moves the bar to the new main view")
struct GroupModeStateViewChangeMainTests {
    // Input: Chrome in front with take-over on, so its app view is the main view, and a temporary Function Keys view
    // that a switch press started at 100. Focus moves at 102 to Safari, which also has a preset and take-over on, so
    // its app view is the new main view. Expected: the bar shows Safari's app view and no countdown runs. Why: the
    // main view changed key, so the bar follows the new main view, and a main view has nothing to return to.
    @Test("a main view that changes key sends a temporary group to the new main view and stops the countdown")
    func aMainViewThatChangesKeySendsTheBarToTheNewMain() {
        let document = BarViewsFixtures.document(takeOver: true)
        let chrome = BarViews(document: document, frontBundleID: chromeID)
        let safari = BarViews(document: document, frontBundleID: safariID)
        var state = GroupModeState(selected: functionKeys)
        state.sync(main: chrome.main, in: chrome.ids, policy: policy(), now: 100)
        #expect(state.returnTimer.isRunning)
        state.viewsChanged(from: chrome, to: safari, policy: policy(), now: 102)
        #expect(safari.key(of: state.effectiveSelected(in: safari.ids)) == .app(safariID))
        #expect(state.isTemporary(main: safari.main, in: safari.ids) == false)
        #expect(state.returnTimer.isRunning == false)
    }

    // Input: Chrome in front with take-over on and the bar on Chrome's app view, which is its main view. Focus moves
    // at 101 to Safari, whose app view is the new main view. Expected: the bar shows Safari's app view and no
    // countdown runs. Why: the bar was on its main view, so the move leaves nothing to return to.
    @Test("a focus change on the main view moves to the new app view without a countdown")
    func aFocusChangeOnTheMainViewMovesWithoutACountdown() {
        let document = BarViewsFixtures.document(takeOver: true)
        let chrome = BarViews(document: document, frontBundleID: chromeID)
        let safari = BarViews(document: document, frontBundleID: safariID)
        var state = GroupModeState(selected: appView)
        state.sync(main: chrome.main, in: chrome.ids, policy: policy(), now: 100)
        state.viewsChanged(from: chrome, to: safari, policy: policy(), now: 101)
        #expect(safari.key(of: state.effectiveSelected(in: safari.ids)) == .app(safariID))
        #expect(state.returnTimer.isRunning == false)
    }

    // Input: Chrome in front with take-over off, so its main view is Function Keys, and the bar on Chrome's temporary
    // app view, started at 100. Focus moves at 102 to Safari, which has a preset but no pin, so its main view is also
    // Function Keys. Expected: the bar returns to Function Keys and no countdown runs. Why: the app changed under a
    // temporary app view, so the bar goes to the new app's main view.
    @Test("a focus change from a temporary app view to another app goes to that app's main view")
    func aFocusChangeFromATemporaryAppViewGoesToTheNewAppsMain() {
        let document = BarViewsFixtures.document(takeOver: false)
        let chrome = BarViews(document: document, frontBundleID: chromeID)
        let safari = BarViews(document: document, frontBundleID: safariID)
        var state = GroupModeState(selected: appView)
        state.sync(main: chrome.main, in: chrome.ids, policy: policy(), now: 100)
        state.viewsChanged(from: chrome, to: safari, policy: policy(), now: 102)
        #expect(state.selected == functionKeys)
        #expect(state.returnTimer.isRunning == false)
    }

    // Input: as above, but Safari is pinned to Media Keys, so its main view is Media Keys while Chrome's stays
    // Function Keys. Expected: the bar goes to Media Keys and no countdown runs. Why: the new app's own main view
    // wins, so a pin sends the bar to the pinned group and not to the main view it had before.
    @Test("a focus change from a temporary app view to an app pinned to a group goes to that group")
    func aFocusChangeToAnAppPinnedToAGroupGoesToThatGroup() {
        let document = BarViewsFixtures.document(
            appMainViews: [safariID: mediaKeys.rawValue], takeOver: false)
        let chrome = BarViews(document: document, frontBundleID: chromeID)
        let safari = BarViews(document: document, frontBundleID: safariID)
        var state = GroupModeState(selected: appView)
        state.sync(main: chrome.main, in: chrome.ids, policy: policy(), now: 100)
        state.viewsChanged(from: chrome, to: safari, policy: policy(), now: 102)
        #expect(safari.main == mediaKeys)
        #expect(state.selected == mediaKeys)
        #expect(state.returnTimer.isRunning == false)
    }

    // Input: Chrome in front with take-over off and the bar on its temporary app view, started at 100. Focus moves at
    // 102 to Mail, which has no preset. Expected: the bar returns to Function Keys and no countdown runs. Why: with no
    // app view in front the temporary app view has nothing to show, so the bar goes back to the main view.
    @Test("a focus change from a temporary app view to an app without a preset goes to the main view")
    func aFocusChangeFromATemporaryAppViewToAnAppWithoutAPresetGoesToTheMain() {
        let document = BarViewsFixtures.document(takeOver: false)
        let chrome = BarViews(document: document, frontBundleID: chromeID)
        let mail = BarViews(document: document, frontBundleID: mailID)
        var state = GroupModeState(selected: appView)
        state.sync(main: chrome.main, in: chrome.ids, policy: policy(), now: 100)
        state.viewsChanged(from: chrome, to: mail, policy: policy(), now: 102)
        #expect(state.selected == functionKeys)
        #expect(state.returnTimer.isRunning == false)
    }

    // Input: Finder in front, which has no preset, and a temporary Media Keys view started at 100 with the main view
    // Function Keys. Focus moves at 102 to Mail, which has no preset either, so the main view is unchanged. Expected:
    // Media Keys stays on screen and its countdown is untouched, so it still ends at 105, not at 107. Why: neither app
    // changes the bar, so the temporary view keeps its own return.
    @Test("a focus change to an app without a preset keeps a temporary group when the main view stays")
    func aFocusChangeWithNoPresetKeepsATemporaryGroup() {
        let document = BarViewsFixtures.document(takeOver: false)
        let finder = BarViews(document: document, frontBundleID: finderID)
        let mail = BarViews(document: document, frontBundleID: mailID)
        var state = GroupModeState(selected: mediaKeys)
        state.sync(main: finder.main, in: finder.ids, policy: policy(), now: 100)
        state.viewsChanged(from: finder, to: mail, policy: policy(), now: 102)
        #expect(state.selected == mediaKeys)
        #expect(state.returnTimer.isRunning)
        #expect(state.returnTimer.hasExpired(at: 104.9) == false)
        #expect(state.returnTimer.hasExpired(at: 105))
    }

    // Input: Finder in front with a temporary Media Keys view started at 100, the main view Function Keys. Focus moves
    // at 102 to Safari, which has a preset with take-over off, so its main view is Function Keys too and its app view
    // joins the switch. Expected: Media Keys stays on screen and still ends at 105, and the new list holds the app
    // view. Why: the main view did not change, so the temporary group keeps its return while the list of views
    // updates.
    @Test("a focus change between apps keeps a temporary group when the main view does not change")
    func aFocusChangeBetweenAppsKeepsATemporaryGroup() {
        let document = BarViewsFixtures.document(takeOver: false)
        let finder = BarViews(document: document, frontBundleID: finderID)
        let safari = BarViews(document: document, frontBundleID: safariID)
        var state = GroupModeState(selected: mediaKeys)
        state.sync(main: finder.main, in: finder.ids, policy: policy(), now: 100)
        state.viewsChanged(from: finder, to: safari, policy: policy(), now: 102)
        #expect(state.selected == mediaKeys)
        #expect(safari.ids == [functionKeys, mediaKeys, appView])
        #expect(state.returnTimer.hasExpired(at: 104.9) == false)
        #expect(state.returnTimer.hasExpired(at: 105))
    }

    // Input: Chrome in front with take-over on, so the main view is Chrome's app view, and a temporary Media Keys view
    // started at 100. Focus moves at 102 to Finder, which has no preset, so the main view becomes Function Keys.
    // Expected: the bar goes to Function Keys and the countdown stops. Why: the main view changed from an app view to
    // a group, so the bar goes to the new main view.
    @Test("a focus change from an app view main to an app without a preset goes to the group main view")
    func aFocusChangeFromAnAppViewMainGoesToTheGroupMain() {
        let document = BarViewsFixtures.document(takeOver: true)
        let chrome = BarViews(document: document, frontBundleID: chromeID)
        let finder = BarViews(document: document, frontBundleID: finderID)
        var state = GroupModeState(selected: mediaKeys)
        state.sync(main: chrome.main, in: chrome.ids, policy: policy(), now: 100)
        state.viewsChanged(from: chrome, to: finder, policy: policy(), now: 102)
        #expect(state.selected == functionKeys)
        #expect(state.returnTimer.isRunning == false)
    }

    // Input: three groups, Function Keys, Media Keys and a coding group, with Finder in front and no saved main view,
    // so the main view is Function Keys. The bar is on a temporary Media Keys view started at 100. At 101 Settings
    // saves the coding group as the main view while the focus stays on Finder. Expected: the bar goes to the coding
    // group and the countdown stops. Why: the main view changed, so the bar goes to the new main view, neither the
    // old main view nor the temporary view it was on.
    @Test("a new main view chosen while a temporary view shows goes to the new main view")
    func aNewMainViewGoesToTheNewMainView() throws {
        let coding = try BarViewsFixtures.codingGroup()
        let groups = PrebuiltGroups.all + [coding]
        let before = BarViews(
            document: BarViewsFixtures.document(groups: groups, takeOver: false), frontBundleID: finderID)
        let after = BarViews(
            document: BarViewsFixtures.document(groups: groups, mainView: coding.id, takeOver: false),
            frontBundleID: finderID)
        var state = GroupModeState(selected: mediaKeys)
        state.sync(main: before.main, in: before.ids, policy: policy(), now: 100)
        state.viewsChanged(from: before, to: after, policy: policy(), now: 101)
        #expect(before.main == functionKeys)
        #expect(after.main == coding.id)
        #expect(state.selected == coding.id)
        #expect(state.returnTimer.isRunning == false)
    }

    // Input: Chrome in front with take-over on and a pin that sends Chrome to Media Keys, so the bar's main view is
    // Media Keys. The bar is on Media Keys, and focus moves at 101 to Safari, which has a preset and no pin, so its app
    // view is its main view with take-over on. Expected: the bar goes to Safari's app view and no countdown runs. Why:
    // the bar was on a group main view, and the new app's own main view is its app view, so the bar follows that.
    @Test("a focus change from a group main view to an app with a preset goes to that app's app view")
    func aFocusChangeFromAGroupMainViewGoesToTheNewAppView() {
        let document = BarViewsFixtures.document(appMainViews: [chromeID: mediaKeys.rawValue], takeOver: true)
        let chrome = BarViews(document: document, frontBundleID: chromeID)
        let safari = BarViews(document: document, frontBundleID: safariID)
        var state = GroupModeState(selected: mediaKeys)
        state.sync(main: chrome.main, in: chrome.ids, policy: policy(), now: 100)
        state.viewsChanged(from: chrome, to: safari, policy: policy(), now: 101)
        #expect(chrome.main == mediaKeys)
        #expect(safari.key(of: state.effectiveSelected(in: safari.ids)) == .app(safariID))
        #expect(state.returnTimer.isRunning == false)
    }

    // Input: Chrome in front with take-over on, so the main view is Chrome's app view, and the bar is on that app view.
    // Focus moves at 101 to Finder, which has no preset, so its main view is the global main view, Function Keys.
    // Expected: the bar goes to Function Keys and no countdown runs. Why: the bar was on its main view, so the move
    // goes to the new main view, which for an app with no preset is the global main group.
    @Test("a focus change from the app view main to an app without a preset goes to the global main view")
    func aFocusChangeFromTheAppViewMainToAnAppWithoutAPresetGoesToTheGlobalMain() {
        let document = BarViewsFixtures.document(takeOver: true)
        let chrome = BarViews(document: document, frontBundleID: chromeID)
        let finder = BarViews(document: document, frontBundleID: finderID)
        var state = GroupModeState(selected: appView)
        state.sync(main: chrome.main, in: chrome.ids, policy: policy(), now: 100)
        state.viewsChanged(from: chrome, to: finder, policy: policy(), now: 101)
        #expect(finder.main == functionKeys)
        #expect(state.selected == functionKeys)
        #expect(state.returnTimer.isRunning == false)
    }

    // Input: Finder in front with take-over off, so the main view is Function Keys, and the bar on that main view.
    // Focus moves at 101 to Mail, which has no preset, so its main view is also Function Keys. Expected: the bar stays
    // on Function Keys and no countdown runs. Why: the bar was on its main view and the new app's main view is the same
    // group, so the move leaves nothing to return to.
    @Test("a focus change from a group main view to an app without a preset stays on the global main view")
    func aFocusChangeFromAGroupMainViewToAnAppWithoutAPresetStaysOnTheMain() {
        let document = BarViewsFixtures.document(takeOver: false)
        let finder = BarViews(document: document, frontBundleID: finderID)
        let mail = BarViews(document: document, frontBundleID: mailID)
        var state = GroupModeState(selected: functionKeys)
        state.sync(main: finder.main, in: finder.ids, policy: policy(), now: 100)
        state.viewsChanged(from: finder, to: mail, policy: policy(), now: 101)
        #expect(mail.main == functionKeys)
        #expect(state.selected == functionKeys)
        #expect(state.returnTimer.isRunning == false)
    }
}

/// The pauses of the countdown around a focus change: fn, the pointer, the editor and a slider. A pause outlives a
/// change of view, and a held slider is let go as no press before the view is worked out.
@Suite("Fn and the pauses around a focus change")
struct GroupModeStateViewChangePauseTests {
    // Input: Chrome in front with take-over on, the bar on Chrome's app view as its main view, and fn held at 100.
    // Focus moves at 101 to Safari, whose app view becomes the main view. Expected: fn is still held, the bar is on
    // Safari's app view, and the view fn shows is the first group, the one after Safari's app view in the new list.
    // Why: fn stays held through a focus change, and what it shows is worked out again from the new list.
    @Test("fn held across a focus change on the main view stays held and shows the next view of the new list")
    func fnHeldAcrossAFocusChangeShowsTheNextViewOfTheNewList() {
        let document = BarViewsFixtures.document(takeOver: true)
        let chrome = BarViews(document: document, frontBundleID: chromeID)
        let safari = BarViews(document: document, frontBundleID: safariID)
        var state = GroupModeState(selected: appView)
        state.sync(main: chrome.main, in: chrome.ids, policy: policy(), now: 100)
        state.setFnHeld(true, now: 100)
        state.viewsChanged(from: chrome, to: safari, policy: policy(), now: 101)
        #expect(state.isFnHeld)
        #expect(state.selected == appView)
        #expect(state.visible(in: safari.ids, choice: .nextGroup) == functionKeys)
        #expect(state.returnTimer.isRunning == false)
    }

    // Input: Chrome in front with take-over off and the bar on its temporary app view, started at 100. Fn is held at
    // 101, focus moves at 102 to Mail, which returns the bar to Function Keys, and fn is released at 103. Expected:
    // the bar is on Function Keys, no countdown runs and no pause is left. Why: releasing fn on a bar that is already
    // on its main view starts nothing, so the return stays until the next temporary view starts.
    @Test("fn down and up around a focus change that returns to the main view starts no countdown")
    func fnDownAndUpAroundAFocusChangeToTheMainViewStartsNoCountdown() {
        let document = BarViewsFixtures.document(takeOver: false)
        let chrome = BarViews(document: document, frontBundleID: chromeID)
        let mail = BarViews(document: document, frontBundleID: mailID)
        var state = GroupModeState(selected: appView)
        state.sync(main: chrome.main, in: chrome.ids, policy: policy(), now: 100)
        state.setFnHeld(true, now: 101)
        state.viewsChanged(from: chrome, to: mail, policy: policy(), now: 102)
        state.setFnHeld(false, now: 103)
        #expect(state.selected == functionKeys)
        #expect(state.returnTimer.isRunning == false)
        #expect(state.returnTimer.pauses.isEmpty)
        #expect(state.returnTimer.hasExpired(at: 1000) == false)
    }

    // Input: Finder in front and a temporary Media Keys view started at 100 with the main view Function Keys. Fn is
    // held at 101, focus moves at 102 to Mail, which keeps the view, and fn is released at 103. Expected: Media Keys
    // stays on screen and the countdown runs in full from the release, so it ends at 108, not at 105. Why: the fn pause
    // held the countdown through the focus change, and the release starts it again in full.
    @Test("fn down and up around a kept focus change restarts the countdown in full at the release")
    func fnDownAndUpAroundAKeptFocusChangeRestartsTheCountdown() {
        let document = BarViewsFixtures.document(takeOver: false)
        let finder = BarViews(document: document, frontBundleID: finderID)
        let mail = BarViews(document: document, frontBundleID: mailID)
        var state = GroupModeState(selected: mediaKeys)
        state.sync(main: finder.main, in: finder.ids, policy: policy(), now: 100)
        state.setFnHeld(true, now: 101)
        state.viewsChanged(from: finder, to: mail, policy: policy(), now: 102)
        state.setFnHeld(false, now: 103)
        #expect(state.selected == mediaKeys)
        #expect(state.returnTimer.hasExpired(at: 107.9) == false)
        #expect(state.returnTimer.hasExpired(at: 108))
    }

    // Input: Finder in front and a temporary Media Keys view started at 100 with the main view Function Keys. Focus
    // moves to Mail at 102, which returns the bar to Function Keys, after the pointer went onto the bar and the Edit
    // Bar opened at 101. The pointer leaves and the Edit Bar closes at 103, and a Media Keys view starts again at 200.
    // Expected: the return leaves both pauses in place, so no countdown runs; then the next temporary view counts from
    // its own start and ends at 205. Why: the pointer and the editor pauses belong to those states and outlive a view
    // change.
    @Test("pointer and editing pauses survive a return to the main view and hold the next countdown")
    func pointerAndEditingPausesSurviveAReturnToTheMainView() {
        let document = BarViewsFixtures.document(takeOver: false)
        let chrome = BarViews(document: document, frontBundleID: chromeID)
        let mail = BarViews(document: document, frontBundleID: mailID)
        var state = GroupModeState(selected: appView)
        state.sync(main: chrome.main, in: chrome.ids, policy: policy(), now: 100)
        state.setPointerOnBar(true, now: 101)
        state.setEditing(true, now: 101)
        state.viewsChanged(from: chrome, to: mail, policy: policy(), now: 102)
        #expect(state.selected == functionKeys)
        #expect(state.returnTimer.isRunning == false)
        #expect(state.returnTimer.pauses == pauses(.pointer, .editing))
        state.setPointerOnBar(false, now: 103)
        state.setEditing(false, now: 103)
        state.select(mediaKeys)
        state.sync(main: mail.main, in: mail.ids, policy: policy(), now: 200)
        #expect(state.returnTimer.hasExpired(at: 204.9) == false)
        #expect(state.returnTimer.hasExpired(at: 205))
    }

    // Input: Finder in front and a temporary Media Keys view started at 100. The pointer goes onto the bar at 101,
    // which holds the countdown. Focus moves at 102 to Mail, which keeps the view. Expected: the pointer pause still
    // holds the countdown, so it never runs out and its line stands still. Why: a pause that is set survives a kept
    // focus change, and while it is set the countdown does not move.
    @Test("a pointer pause survives a kept temporary view and holds its countdown still")
    func aPointerPauseSurvivesAKeptTemporaryView() {
        let document = BarViewsFixtures.document(takeOver: false)
        let finder = BarViews(document: document, frontBundleID: finderID)
        let mail = BarViews(document: document, frontBundleID: mailID)
        var state = GroupModeState(selected: mediaKeys)
        state.sync(main: finder.main, in: finder.ids, policy: policy(), now: 100)
        state.setPointerOnBar(true, now: 101)
        state.viewsChanged(from: finder, to: mail, policy: policy(), now: 102)
        #expect(state.selected == mediaKeys)
        #expect(state.returnTimer.pauses == pauses(.pointer))
        #expect(state.returnTimer.hasExpired(at: 1000) == false)
        #expect(state.returnTimer.countdown(at: 102)?.isMoving == false)
    }

    // Input: Finder in front and a temporary Media Keys view started at 100. A finger goes onto a slider at 101, and
    // focus moves at 102 to Mail, which keeps the view. The policy is five seconds and one counted press. Expected:
    // Media Keys is still on screen, since the release counts as no press, no pause is left, and the countdown runs in
    // full from 102, so it ends at 107. Why: a held slider is let go first, and a let go counts nothing, so the view
    // is never sent back by it.
    @Test("a held slider is let go as no press when a focus change keeps the temporary view")
    func aHeldSliderIsLetGoAsNoPressOnAKeptView() {
        let document = BarViewsFixtures.document(takeOver: false)
        let finder = BarViews(document: document, frontBundleID: finderID)
        let mail = BarViews(document: document, frontBundleID: mailID)
        var state = GroupModeState(selected: mediaKeys)
        state.sync(main: finder.main, in: finder.ids, policy: policy(5, .one), now: 100)
        state.sliderPressed(now: 101)
        state.viewsChanged(from: finder, to: mail, policy: policy(5, .one), now: 102)
        #expect(state.selected == mediaKeys)
        #expect(state.returnTimer.pauses.isEmpty)
        #expect(state.returnTimer.hasExpired(at: 106.9) == false)
        #expect(state.returnTimer.hasExpired(at: 107))
    }

    // Input: Finder in front with take-over on, so the main view is Function Keys, and a temporary Media Keys view
    // started at 100. A finger goes onto a slider at 101 and focus moves at 102 to Chrome, whose app view is the new
    // main view. Expected: the bar goes to Chrome's app view, no countdown runs and the slider pause is gone. Why: the
    // held slider is let go first, and the view moves to the new main view in the same change.
    @Test("a held slider is let go and the bar returns when the focus change moves the main view")
    func aHeldSliderIsLetGoWhenTheMainViewMoves() {
        let document = BarViewsFixtures.document(takeOver: true)
        let finder = BarViews(document: document, frontBundleID: finderID)
        let chrome = BarViews(document: document, frontBundleID: chromeID)
        var state = GroupModeState(selected: mediaKeys)
        state.sync(main: finder.main, in: finder.ids, policy: policy(), now: 100)
        state.sliderPressed(now: 101)
        state.viewsChanged(from: finder, to: chrome, policy: policy(), now: 102)
        #expect(state.selected == appView)
        #expect(state.returnTimer.isRunning == false)
        #expect(state.returnTimer.pauses.isEmpty)
    }
}
