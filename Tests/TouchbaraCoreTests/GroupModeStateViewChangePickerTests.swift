import Testing

@testable import TouchbaraCore

// These tests need the picker pause of the groups lane: `ReturnPause.picker` and
// `GroupModeState.setPickerOpen(_:now:)`. They sit in their own file, so the rest of the tests do not wait
// on them.

/// The bundle id of Chrome, the app with a preset whose app view is on screen in the first test.
private let chromeID = BarViewsFixtures.chromeID

/// The bundle id of Finder, an app with no preset.
private let finderID = BarViewsFixtures.finderID

/// The bundle id of Mail, another app with no preset.
private let mailID = BarViewsFixtures.mailID

/// The group id of the prebuilt function-keys group, the first group of a new file.
private let functionKeys = BarViewsFixtures.functionKeys

/// The group id of the prebuilt media-keys group, the second group of a new file.
private let mediaKeys = BarViewsFixtures.mediaKeys

/// The id of the app view, the view on screen while a temporary app view shows.
private let appView = GroupID.appView

/// The policy a state runs with: five seconds to wait and one counted press to return.
private func policy() -> ReturnPolicy {
    ReturnPolicy(seconds: 5, clicks: .one)
}

/// The group picker's pause around a focus change. While the picker is open it holds a temporary view, and a change
/// of view leaves the pause in place, since the controller closes the picker itself.
@Suite("The picker pause around a focus change")
struct GroupModeStateViewChangePickerTests {
    // Input: Chrome in front with take-over off, so its main view is Function Keys, and the bar on Chrome's temporary
    // app view started at 100. The group picker opens at 101. Focus moves at 102 to Mail, which returns the bar to
    // Function Keys. The picker closes at 103. Expected: the bar is on Function Keys and no countdown runs, and the
    // picker pause stays until the picker closes. Why: the picker pause outlives a change of view, so the controller
    // can still close the picker that the change left open.
    @Test(
        "a picker open when a focus change returns the bar to the main view stays open and the countdown stops"
    )
    func aPickerOpenWhenTheBarReturnsStaysOpen() {
        let document = BarViewsFixtures.document(takeOver: false)
        let chrome = BarViews(document: document, frontBundleID: chromeID)
        let mail = BarViews(document: document, frontBundleID: mailID)
        var state = GroupModeState(selected: appView)
        state.sync(main: chrome.main, in: chrome.ids, policy: policy(), now: 100)
        state.setPickerOpen(true, now: 101)
        state.viewsChanged(from: chrome, to: mail, policy: policy(), now: 102)
        #expect(state.selected == functionKeys)
        #expect(state.returnTimer.isRunning == false)
        #expect(state.returnTimer.pauses == Set([ReturnPause.picker]))
        state.setPickerOpen(false, now: 103)
        #expect(state.returnTimer.pauses.isEmpty)
        #expect(state.returnTimer.isRunning == false)
    }

    // Input: Finder in front with a temporary Media Keys view started at 100 and the picker opened at 101. Focus
    // moves at 102 to Mail, which keeps the view, and the picker closes at 200. Expected: while the picker is open the
    // countdown never runs out, and closing it starts the full countdown from 200, so it ends at 205. Why: a temporary
    // view never returns while the picker holds the bar, and the full time starts again once the picker closes.
    @Test("a picker open holds a kept temporary view, and closing it starts the full countdown")
    func aPickerOpenHoldsAKeptTemporaryView() {
        let document = BarViewsFixtures.document(takeOver: false)
        let finder = BarViews(document: document, frontBundleID: finderID)
        let mail = BarViews(document: document, frontBundleID: mailID)
        var state = GroupModeState(selected: mediaKeys)
        state.sync(main: finder.main, in: finder.ids, policy: policy(), now: 100)
        state.setPickerOpen(true, now: 101)
        state.viewsChanged(from: finder, to: mail, policy: policy(), now: 102)
        #expect(state.selected == mediaKeys)
        #expect(state.returnTimer.hasExpired(at: 1000) == false)
        state.setPickerOpen(false, now: 200)
        #expect(state.returnTimer.hasExpired(at: 204.9) == false)
        #expect(state.returnTimer.hasExpired(at: 205))
    }
}
