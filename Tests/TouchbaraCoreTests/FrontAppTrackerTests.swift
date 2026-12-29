import Testing

@testable import TouchbaraCore

/// The process id every tracker in these tests is built with: Touchbara's own process.
private let ownProcessID: Int32 = 100

/// The bundle id of Chrome, the regular app that most of these tests track.
private let chromeID = "com.google.Chrome"

/// The bundle id of Safari, the other regular app these tests use.
private let safariID = "com.apple.Safari"

/// The bundle id of Touchbara itself. Touchbara is told apart by its process id alone, never by this.
private let touchbaraID = "dev.touchbara.app"

/// The bundle id of a launcher, an accessory app of the Spotlight or Raycast kind.
private let launcherID = "com.raycast.macos"

/// Chrome as the workspace reports it: a regular app in process 200.
private let chrome = FrontApp(bundleID: chromeID, processID: 200)

/// Safari as the workspace reports it: a regular app in process 300.
private let safari = FrontApp(bundleID: safariID, processID: 300)

/// Touchbara as the workspace reports it: the own process, carrying a bundle id of its own.
private let touchbara = FrontApp(bundleID: touchbaraID, processID: ownProcessID)

/// A regular app with no bundle id, in process 500: the app in front that cannot be named.
private let unnamed = FrontApp(bundleID: nil, processID: 500)

/// A launcher as the workspace reports it: process 400 and an activation policy that is not regular.
private let launcher = FrontApp(bundleID: launcherID, processID: 400, isRegular: false)

/// A launcher with no bundle id, which an accessory app may report.
private let unnamedLauncher = FrontApp(bundleID: nil, processID: 400, isRegular: false)

/// Which app the bar shows its buttons for: the last regular app in front that is not Touchbara. Every test here
/// feeds the tracker the apps the workspace reports and reads back the tracked bundle id and the answer of each
/// call, so a wrong filter, a lost change or a clearing that never happens is caught before anything is drawn.
@Suite("The front app tracker")
struct FrontAppTrackerTests {
    /// Input: a fresh tracker built with own process id 100. Expected: `bundleID` is nil. Why: nothing has been
    /// in front yet, so no app is tracked and the bar has nothing to show until an app comes to the front.
    @Test("a new tracker tracks no app")
    func newTrackerTracksNoApp() {
        let tracker = FrontAppTracker(ownProcessID: ownProcessID)
        #expect(tracker.bundleID == nil, "a fresh tracker tracks no app")
    }

    /// Input: a fresh tracker and one activation of Chrome, a regular app in process 200. Expected: the call
    /// answers true and `bundleID` becomes "com.google.Chrome". Why: a regular app in front is the app whose
    /// buttons the bar shows, and moving to it from nothing is a change.
    @Test("a regular app activating sets the tracked app and reports a change")
    func regularAppActivationSetsTheTrackedApp() {
        var tracker = FrontAppTracker(ownProcessID: ownProcessID)
        let changed = tracker.activated(chrome)
        #expect(changed, "the app in front moved from nothing to Chrome")
        #expect(tracker.bundleID == chromeID, "Chrome is the app whose buttons show")
    }

    /// Input: a fresh tracker and the same regular app activated twice. Expected: true the first time and false
    /// the second, with Chrome tracked both times. Why: only a change of the tracked app is a change, so a
    /// repeated activation reports nothing and the bar is not told the same app twice.
    @Test("the same app activating twice reports a change once")
    func sameAppActivatedTwiceReportsOnce() {
        var tracker = FrontAppTracker(ownProcessID: ownProcessID)
        let first = tracker.activated(chrome)
        let second = tracker.activated(chrome)
        #expect(first, "the first activation of Chrome is a change")
        #expect(!second, "the app in front again is no change")
        #expect(tracker.bundleID == chromeID, "Chrome is still the tracked app")
    }

    /// Input: Chrome tracked, then Safari, another regular app in process 300, activating. Expected: true, and
    /// `bundleID` is "com.apple.Safari". Why: the user switched apps, so the buttons of Chrome give way to those
    /// of the app now in front.
    @Test("another regular app activating changes the tracked app")
    func otherRegularAppActivationChangesTheTrackedApp() {
        var tracker = FrontAppTracker(ownProcessID: ownProcessID)
        tracker.activated(chrome)
        let changed = tracker.activated(safari)
        #expect(changed, "the app in front moved from Chrome to Safari")
        #expect(tracker.bundleID == safariID, "Safari is the app whose buttons show")
    }

    /// Input: Chrome tracked, then two activations of process 100: one carrying the bundle id of Touchbara and one
    /// carrying no bundle id at all. Expected: both are ignored, false each time, and Chrome stays tracked. Why:
    /// Touchbara is the process the tracker was built with, so its activations are the bar taking and giving back
    /// focus and must not move the tracked app in either direction.
    @Test("Touchbara's own process activating is ignored")
    func ownProcessActivationIsIgnored() {
        var tracker = FrontAppTracker(ownProcessID: ownProcessID)
        tracker.activated(chrome)
        let withID = tracker.activated(touchbara)
        #expect(!withID, "Touchbara in front is no other app")
        #expect(tracker.bundleID == chromeID, "Touchbara's own bundle id does not become the tracked app")
        let ownWithoutID = FrontApp(bundleID: nil, processID: ownProcessID)
        let withoutID = tracker.activated(ownWithoutID)
        #expect(!withoutID, "the own process is ignored whatever it carries")
        #expect(tracker.bundleID == chromeID, "no bundle id from the own process does not clear it")
    }

    /// Input: Chrome tracked, then an app in process 500 carrying the very bundle id Touchbara uses. Expected: it
    /// is tracked like any other regular app, true, and `bundleID` is "dev.touchbara.app". Why: Touchbara is told
    /// apart by its process id alone, so another process may carry the same bundle id without being Touchbara.
    @Test("another process carrying Touchbara's bundle id is tracked like any other app")
    func anotherProcessWithTouchbaraBundleIDIsTracked() {
        var tracker = FrontAppTracker(ownProcessID: ownProcessID)
        tracker.activated(chrome)
        let lookAlike = FrontApp(bundleID: touchbaraID, processID: 500)
        let changed = tracker.activated(lookAlike)
        #expect(changed, "another process is another app, whatever its bundle id")
        #expect(tracker.bundleID == touchbaraID, "the bundle id of the app in front is the tracked one")
    }

    /// Input: Chrome tracked, then a regular app with no bundle id, then that app again, then the same app on a
    /// fresh tracker. Expected: the first activation clears the tracked app and answers true, the second answers
    /// false, and on the fresh tracker the answer is false with nothing tracked. Why: a regular app with no
    /// bundle id is the app in front that cannot be named, so it takes the tracking away instead of keeping the
    /// app that is no longer there.
    @Test("a regular app with no bundle id clears the tracked app")
    func regularAppWithoutBundleIDClearsTheTrackedApp() {
        var tracker = FrontAppTracker(ownProcessID: ownProcessID)
        tracker.activated(chrome)
        let clearing = tracker.activated(unnamed)
        let again = tracker.activated(unnamed)
        #expect(clearing, "the app in front changed to one with no bundle id")
        #expect(tracker.bundleID == nil, "the tracked app is cleared")
        #expect(!again, "that app in front again is no change")
        var fresh = FrontAppTracker(ownProcessID: ownProcessID)
        let fromNothing = fresh.activated(unnamed)
        #expect(!fromNothing, "from nothing to nothing is no change")
        #expect(fresh.bundleID == nil, "a fresh tracker stays on no app")
    }

    /// Input: Chrome tracked, then a launcher, an accessory app in process 400, activating with its own bundle id
    /// and with none, then that launcher on a fresh tracker. Expected: false each time; Chrome stays tracked, a
    /// nil bundle id does not clear it and the fresh tracker stays on no app. Why: Spotlight, Raycast and the
    /// other accessory apps put no app of their own in front, so the bar keeps the app behind them.
    @Test("an accessory app activating leaves the tracked app alone")
    func accessoryActivationLeavesTheTrackedAppAlone() {
        var tracker = FrontAppTracker(ownProcessID: ownProcessID)
        tracker.activated(chrome)
        let named = tracker.activated(launcher)
        #expect(!named, "a launcher is no app to show buttons for")
        #expect(tracker.bundleID == chromeID, "Chrome is still the app behind the launcher")
        let unnamedAccessory = tracker.activated(unnamedLauncher)
        #expect(!unnamedAccessory, "an accessory app is ignored whatever it carries")
        #expect(tracker.bundleID == chromeID, "no bundle id from an accessory app does not clear it")
        var fresh = FrontAppTracker(ownProcessID: ownProcessID)
        let startsNothing = fresh.activated(launcher)
        #expect(!startsNothing, "an accessory app cannot start the tracking")
        #expect(fresh.bundleID == nil, "a fresh tracker stays on no app")
    }

    /// Input: Chrome tracked, then Chrome terminating. Expected: true and `bundleID` nil. Why: the app whose
    /// buttons are shown quit, so no app is tracked until another one comes to the front.
    @Test("the tracked app terminating clears the tracked app")
    func trackedAppTerminatingClearsTheTrackedApp() {
        var tracker = FrontAppTracker(ownProcessID: ownProcessID)
        tracker.activated(chrome)
        let changed = tracker.terminated(chrome)
        #expect(changed, "the app whose buttons show quit")
        #expect(tracker.bundleID == nil, "nothing is tracked once that app is gone")
    }

    /// Input: Chrome tracked, then Safari terminating, then a regular app with no bundle id terminating, then the
    /// same terminations on a fresh tracker. Expected: false each time, Chrome stays tracked, and the fresh
    /// tracker stays on no app. Why: another app quitting is not a change of the app in front, and clearing the
    /// tracking for it would empty the bar while Chrome is still there.
    @Test("another app terminating changes nothing")
    func otherAppTerminatingChangesNothing() {
        var tracker = FrontAppTracker(ownProcessID: ownProcessID)
        tracker.activated(chrome)
        let otherQuit = tracker.terminated(safari)
        let unnamedQuit = tracker.terminated(unnamed)
        #expect(!otherQuit, "Safari quitting is nothing of the tracked app")
        #expect(!unnamedQuit, "an app with no bundle id is not the tracked app")
        #expect(tracker.bundleID == chromeID, "Chrome is still tracked")
        var fresh = FrontAppTracker(ownProcessID: ownProcessID)
        let fromNothing = fresh.terminated(chrome)
        #expect(!fromNothing, "nothing was tracked, so nothing is cleared")
        #expect(fresh.bundleID == nil, "a fresh tracker stays on no app")
    }

    /// Input: Chrome tracked, then an accessory app in process 700 carrying the bundle id of Chrome terminating,
    /// then Touchbara's own process terminating with the same bundle id. Expected: false both times and Chrome
    /// stays tracked. Why: the same two filters as an activation apply here, so an accessory app and Touchbara
    /// never clear the bar, whichever bundle id they carry.
    @Test("an accessory app or Touchbara terminating changes nothing")
    func accessoryOrOwnProcessTerminatingChangesNothing() {
        var tracker = FrontAppTracker(ownProcessID: ownProcessID)
        tracker.activated(chrome)
        let accessoryQuit = FrontApp(bundleID: chromeID, processID: 700, isRegular: false)
        let ownQuit = FrontApp(bundleID: chromeID, processID: ownProcessID)
        let accessoryAnswer = tracker.terminated(accessoryQuit)
        let ownAnswer = tracker.terminated(ownQuit)
        #expect(!accessoryAnswer, "an accessory app is no app to show buttons for")
        #expect(!ownAnswer, "Touchbara quitting is not the tracked app")
        #expect(tracker.bundleID == chromeID, "Chrome is still the app in front")
    }

    /// Input: Chrome tracked, Chrome terminating, then Chrome activating again. Expected: true, and `bundleID` is
    /// "com.google.Chrome" again. Why: after the clearing nothing is tracked, so an app that comes back is a
    /// change and the bar shows its buttons once more.
    @Test("the tracked app activating again after it terminated reports a change")
    func appActivatingAgainAfterTerminatingReportsAChange() {
        var tracker = FrontAppTracker(ownProcessID: ownProcessID)
        tracker.activated(chrome)
        tracker.terminated(chrome)
        let back = tracker.activated(chrome)
        #expect(back, "the app came back to the front")
        #expect(tracker.bundleID == chromeID, "Chrome is the app whose buttons show again")
    }

    /// Input: a `FrontApp` built without `isRegular` and one built with `isRegular: false`, and four trackers.
    /// Expected: the first app is regular by default and the second keeps `isRegular` false; two trackers of the
    /// same own process that track the same app are equal, and each of them differs from a tracker of another
    /// app and from a tracker of another own process. Why: most apps are regular, so regular is the default, and
    /// a tracker is worth the app it tracks and the process it runs for.
    @Test("a FrontApp is regular by default and trackers differ by app and by own process")
    func appDefaultsAndTrackerEquality() {
        #expect(FrontApp(bundleID: chromeID, processID: 200).isRegular, "regular is the default")
        let accessory = FrontApp(bundleID: chromeID, processID: 200, isRegular: false)
        #expect(!accessory.isRegular, "isRegular false is kept")
        var trackedChrome = FrontAppTracker(ownProcessID: ownProcessID)
        var sameAgain = FrontAppTracker(ownProcessID: ownProcessID)
        var tracksSafari = FrontAppTracker(ownProcessID: ownProcessID)
        var otherOwnProcess = FrontAppTracker(ownProcessID: ownProcessID + 1)
        trackedChrome.activated(chrome)
        sameAgain.activated(chrome)
        tracksSafari.activated(safari)
        otherOwnProcess.activated(chrome)
        #expect(trackedChrome == sameAgain, "the same own process and the same tracked app")
        #expect(trackedChrome != tracksSafari, "a tracker of another app is another tracker")
        #expect(trackedChrome != otherOwnProcess, "a tracker of another own process is another tracker")
    }
}
