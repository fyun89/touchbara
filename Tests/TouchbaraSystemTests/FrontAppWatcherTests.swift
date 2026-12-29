import AppKit
import Foundation
import Testing
import TouchbaraCore

@testable import TouchbaraSystem

/// The process id every watcher in these tests is built with: Touchbara's own process.
private let ownProcessID: Int32 = 100

/// The bundle id of Chrome, the regular app most of these tests track.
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

/// A launcher as the workspace reports it: process 400 and an activation policy that is not regular.
private let launcher = FrontApp(bundleID: launcherID, processID: 400, isRegular: false)

/// The app the `frontmost()` reader of a watcher under test answers now. A class, because the reader is a closure
/// that outlives the variable a test writes into.
private final class FrontAppSource {
    /// The app in front now, or nil when there is none.
    var app: FrontApp?
}

/// The bundle ids a watcher under test gave to `onChange`, oldest first. A class, because the callback writes into
/// it while the test reads it afterwards.
private final class Reports {
    /// What `onChange` was given so far.
    private var values: [String?] = []

    /// What `onChange` was given so far, oldest first. No entry at all is no report at all.
    var all: [String?] { values }

    /// Records the bundle id of one `onChange` call, nil when the tracked app was cleared.
    func record(_ bundleID: String?) {
        values.append(bundleID)
    }
}

/// A watcher under test: the watcher itself, the private center it observes, the app its `frontmost()` reader
/// answers now, and what it gave to `onChange`.
private struct WatcherUnderTest {
    /// The watcher the tests exercise.
    let watcher: FrontAppWatcher
    /// The private notification center it observes, which no other code posts to.
    let center: NotificationCenter
    /// The app its `frontmost()` reader answers now, which a test sets to change the app in front.
    let front: FrontAppSource
    /// What `onChange` was given, in order.
    let reports: Reports

    /// Posts a workspace notification that carries `app`, or one with no app at all when `app` is nil. Input: the
    /// workspace notification name and the app it is about. Expected: the watcher sees it at once, because it
    /// registers with `queue: nil` and its observers run on the posting thread. Why: a test reads the result in
    /// the very next line, with no sleep and no turn of a run loop.
    func post(_ name: Notification.Name, _ app: FrontApp?) {
        var userInfo: [AnyHashable: Any] = [:]
        if let app {
            userInfo["app"] = app
        }
        center.post(Notification(name: name, object: nil, userInfo: userInfo))
    }
}

/// Builds a watcher under test. Input: the app in front, or nil for none, and nothing else. Expected: a watcher
/// that has not started, on a private notification center no other code posts to, whose `frontmost()` reader
/// answers `front` and whose `onChange` calls all land in its report. Why: the tests must never post on
/// `NotificationCenter.default` or on the workspace center, where a real activation would move the app in front
/// while the test runs.
@MainActor
private func makeWatcher(withFront front: FrontApp?) -> WatcherUnderTest {
    let source = FrontAppSource()
    source.app = front
    let reports = Reports()
    let center = NotificationCenter()
    let watcher = FrontAppWatcher(
        center: center,
        ownProcessID: ownProcessID,
        frontmost: { source.app },
        app: { $0.userInfo?["app"] as? FrontApp }
    )
    watcher.onChange = { reports.record($0) }
    return WatcherUnderTest(watcher: watcher, center: center, front: source, reports: reports)
}

/// The watcher that feeds the tracker from workspace notifications. Every test here builds its watcher on a
/// private notification center with both readers injected, posts the notifications a real workspace would post and
/// reads back the tracked bundle id and the report, so a lost observer or a report at the wrong moment is caught
/// before the bar is ever redrawn. Nothing here posts on the real centers and nothing types.
@MainActor
@Suite("The front app watcher")
struct FrontAppWatcherTests {
    /// Input: a watcher built with Chrome in front, which has not started, and one activate and one terminate
    /// notification posted on its center. Expected: `bundleID` stays nil and no `onChange` call happens. Why:
    /// `start()` is what reads the app in front and what adds the observers, so before it the watcher is neither
    /// reading nor listening.
    @Test("a watcher that has not started tracks nothing and hears nothing")
    func beforeStartNothingIsTrackedOrHeard() {
        let under = makeWatcher(withFront: chrome)
        #expect(under.watcher.bundleID == nil, "a watcher that has not started tracks no app")
        under.post(NSWorkspace.didActivateApplicationNotification, safari)
        under.post(NSWorkspace.didTerminateApplicationNotification, chrome)
        #expect(under.watcher.bundleID == nil, "a notification before start changes nothing")
        #expect(under.reports.all.isEmpty, "no callback before start")
    }

    /// Input: `start()` on a watcher whose `frontmost()` answers Chrome. Expected: `bundleID` is Chrome and
    /// `onChange` was never called. Why: the caller reads `bundleID` after `start()`, so the first read of the app
    /// in front is no change to report.
    @Test("start tracks the app in front and reports nothing")
    func startTracksTheFrontAppWithoutReporting() {
        let under = makeWatcher(withFront: chrome)
        under.watcher.start()
        #expect(under.watcher.bundleID == chromeID, "Chrome is in front, so Chrome is tracked")
        #expect(under.reports.all.isEmpty, "the first read of a start is no change")
    }

    /// Input: `start()` on three watchers whose `frontmost()` answers Touchbara's own process, a launcher, or
    /// nothing at all. Expected: `bundleID` nil each time and no callback each time. Why: Touchbara is the
    /// process the watcher was built with, an accessory app puts no app of its own in front, and no app in front
    /// names nothing, so all three leave the bar with no app to show.
    @Test("start with Touchbara, an accessory app or no app in front tracks nothing")
    func startWithAnUntrackableFrontAppTracksNothing() {
        let own = makeWatcher(withFront: touchbara)
        own.watcher.start()
        #expect(own.watcher.bundleID == nil, "Touchbara in front is no app of its own")
        #expect(own.reports.all.isEmpty, "Touchbara in front reports nothing")
        let accessory = makeWatcher(withFront: launcher)
        accessory.watcher.start()
        #expect(accessory.watcher.bundleID == nil, "a launcher in front is no app of its own")
        #expect(accessory.reports.all.isEmpty, "a launcher in front reports nothing")
        let nothing = makeWatcher(withFront: nil)
        nothing.watcher.start()
        #expect(nothing.watcher.bundleID == nil, "no app in front tracks nothing")
        #expect(nothing.reports.all.isEmpty, "no app in front reports nothing")
    }

    /// Input: a watcher started with Chrome in front, then an activate notification for Safari. Expected:
    /// `bundleID` is Safari and `onChange` was called once with "com.apple.Safari". Why: the app in front
    /// changed, so the bar is told which app to show its buttons for now.
    @Test("an activation of another app is tracked and reported")
    func activationOfAnotherAppIsTrackedAndReported() {
        let under = makeWatcher(withFront: chrome)
        under.watcher.start()
        under.post(NSWorkspace.didActivateApplicationNotification, safari)
        #expect(under.watcher.bundleID == safariID, "Safari is the app in front now")
        #expect(under.reports.all == [safariID], "the new app is reported once")
    }

    /// Input: a watcher started with Chrome in front, then two activate notifications for Safari. Expected:
    /// `bundleID` is Safari and `onChange` was called once. Why: only a change of the tracked app is reported, so
    /// the second activation of the same app reports nothing.
    @Test("the same app activating twice is reported once")
    func sameAppActivatingTwiceIsReportedOnce() {
        let under = makeWatcher(withFront: chrome)
        under.watcher.start()
        under.post(NSWorkspace.didActivateApplicationNotification, safari)
        under.post(NSWorkspace.didActivateApplicationNotification, safari)
        #expect(under.watcher.bundleID == safariID, "Safari is the app in front now")
        #expect(under.reports.all == [safariID], "one change of the tracked app is one callback")
    }

    /// Input: a watcher started with Chrome in front, then an activation of Touchbara's own process and one of a
    /// launcher. Expected: no callback and Chrome still tracked. Why: the tracker filters the own process and
    /// accessory apps, so nothing is reported for them and the bar keeps Chrome's buttons.
    @Test("Touchbara and an accessory app activating are neither tracked nor reported")
    func ownAndAccessoryActivationsAreIgnored() {
        let under = makeWatcher(withFront: chrome)
        under.watcher.start()
        under.post(NSWorkspace.didActivateApplicationNotification, touchbara)
        under.post(NSWorkspace.didActivateApplicationNotification, launcher)
        #expect(under.watcher.bundleID == chromeID, "Chrome is still the app in front")
        #expect(under.reports.all.isEmpty, "an ignored activation reports nothing")
    }

    /// Input: a watcher started with Chrome in front, then a terminate notification for Safari and one for Chrome.
    /// Expected: nothing for Safari, then a callback with nil and `bundleID` nil. Why: Safari is not the app whose
    /// buttons show, while Chrome is, and once Chrome has quit there is no app to show.
    @Test("the tracked app terminating is reported as nil and another app is not")
    func terminationOfTheTrackedAppIsReportedAsNil() {
        let under = makeWatcher(withFront: chrome)
        under.watcher.start()
        under.post(NSWorkspace.didTerminateApplicationNotification, safari)
        #expect(under.reports.all.isEmpty, "another app quitting is no change")
        #expect(under.watcher.bundleID == chromeID, "Chrome is still the tracked app")
        under.post(NSWorkspace.didTerminateApplicationNotification, chrome)
        #expect(under.watcher.bundleID == nil, "the app whose buttons showed quit")
        #expect(under.reports.all == [nil], "the clearing is reported as nil")
    }

    /// Input: a watcher started with Chrome in front, then an activate and a terminate notification that carry no
    /// app at all. Expected: no callback, Chrome still tracked and no crash. Why: a workspace notification says
    /// which app it is about, and one without an app says nothing about any app.
    @Test("a notification with no app in it is ignored")
    func notificationWithNoAppIsIgnored() {
        let under = makeWatcher(withFront: chrome)
        under.watcher.start()
        under.post(NSWorkspace.didActivateApplicationNotification, nil)
        under.post(NSWorkspace.didTerminateApplicationNotification, nil)
        #expect(under.watcher.bundleID == chromeID, "Chrome is still the tracked app")
        #expect(under.reports.all.isEmpty, "a notification with no app reports nothing")
    }

    /// Input: a watcher started with Chrome in front and then stopped, followed by an activate notification for
    /// Safari and a terminate notification for Chrome. Expected: no callback and `bundleID` still Chrome. Why:
    /// `stop()` removes the observers, so nothing is tracked or reported after it, and what was tracked stays so
    /// the bar keeps showing what it showed when the watching ended.
    @Test("stop ends the callbacks and leaves what was tracked")
    func stopEndsCallbacksAndLeavesWhatWasTracked() {
        let under = makeWatcher(withFront: chrome)
        under.watcher.start()
        under.watcher.stop()
        under.post(NSWorkspace.didActivateApplicationNotification, safari)
        under.post(NSWorkspace.didTerminateApplicationNotification, chrome)
        #expect(under.watcher.bundleID == chromeID, "the tracked app survives the stop")
        #expect(under.reports.all.isEmpty, "no callback after stop")
    }

    /// Input: a watcher built with Chrome in front and started twice, then one activate notification for Safari,
    /// then `stop()` and one activate notification for Chrome and one terminate notification for Safari.
    /// Expected: `bundleID` is Safari with one callback for it, and both stay as they are after the stop. Why: a
    /// second `start()` must leave one pair of observers, so one notification is handled once, and an observer the
    /// first `start()` leaked would answer the Chrome activation after the stop by tracking Chrome and reporting
    /// it, which the tracker's own dedup hides while the watching runs and the stop exposes.
    @Test("starting twice observes once and stop ends every callback")
    func startingTwiceLeavesOnePairOfObservers() {
        let under = makeWatcher(withFront: chrome)
        under.watcher.start()
        under.watcher.start()
        under.post(NSWorkspace.didActivateApplicationNotification, safari)
        #expect(under.watcher.bundleID == safariID, "Safari is the app in front now")
        #expect(under.reports.all == [safariID], "one notification is reported once")
        under.watcher.stop()
        under.post(NSWorkspace.didActivateApplicationNotification, chrome)
        under.post(NSWorkspace.didTerminateApplicationNotification, safari)
        #expect(under.watcher.bundleID == safariID, "the tracked app survives the stop")
        #expect(
            under.reports.all == [safariID],
            "no callback after stop, so no observer of the first start leaked"
        )
    }

    /// Input: a watcher built with Chrome in front and started, then the app in front set to Touchbara behind the
    /// watcher's back and a second `start()`, then the app in front set to Safari and a third `start()`. Expected:
    /// Chrome tracked after the first start, then no app at all and no callback at all after the second, and
    /// Safari with no callback after the third. Why: `start()` builds a fresh tracker, so a restart carries over
    /// nothing the old start tracked and reads the app in front without reporting it. Touchbara in front is what
    /// the tracker ignores, so a start that kept the old tracker would still hold Chrome here and this fails.
    @Test("starting again begins from a fresh tracker")
    func startingAgainForgetsWhatWasTracked() {
        let under = makeWatcher(withFront: chrome)
        under.watcher.start()
        #expect(under.watcher.bundleID == chromeID, "Chrome is in front, so Chrome is tracked")
        under.front.app = touchbara
        under.watcher.start()
        #expect(under.watcher.bundleID == nil, "a restart does not carry over what the old start tracked")
        #expect(under.reports.all.isEmpty, "the restart tracks no app yet and reports nothing")
        under.front.app = safari
        under.watcher.start()
        #expect(under.watcher.bundleID == safariID, "the restart reads the app in front now")
        #expect(under.reports.all.isEmpty, "the fresh read of a start reports nothing")
    }

    /// Input: a watcher started with Chrome in front, stopped, the app in front changed to Safari behind the
    /// watcher's back, and started again. Expected: `bundleID` is Safari after the second start, no callback for
    /// it, and notifications working again afterwards. Why: `start()` reads `frontmost()` once more, so a restart
    /// follows the app that is really in front.
    @Test("start after stop reads the app in front again")
    func startAfterStopReadsTheFrontAppAgain() {
        let under = makeWatcher(withFront: chrome)
        under.watcher.start()
        #expect(under.watcher.bundleID == chromeID, "Chrome is in front, so Chrome is tracked")
        under.watcher.stop()
        under.front.app = safari
        under.watcher.start()
        #expect(under.watcher.bundleID == safariID, "the restart follows the app in front now")
        #expect(under.reports.all.isEmpty, "the first read of a start is no change")
        under.post(NSWorkspace.didActivateApplicationNotification, chrome)
        #expect(under.watcher.bundleID == chromeID, "Chrome is the app in front again")
        #expect(under.reports.all == [chromeID], "the observers work again after the restart")
    }

    /// Input: a watcher that was never started, whose `frontmost()` answers Chrome, then Touchbara's own process,
    /// then a launcher, then nothing. Expected: the bundle id of each answer in turn, Touchbara's own and the
    /// launcher's included, and nil for no answer, with no callback at all. Why: `frontmostBundleID()` reads the
    /// system now and reports it as it is, so it filters nothing and it needs no `start()`.
    @Test("frontmostBundleID reads the front app now and filters nothing")
    func frontmostBundleIDReadsNowAndFiltersNothing() {
        let under = makeWatcher(withFront: chrome)
        #expect(under.watcher.frontmostBundleID() == chromeID, "Chrome is what the reader answers")
        under.front.app = touchbara
        #expect(under.watcher.frontmostBundleID() == touchbaraID, "Touchbara is reported as it is")
        under.front.app = launcher
        #expect(under.watcher.frontmostBundleID() == launcherID, "an accessory app is reported as it is")
        under.front.app = nil
        #expect(under.watcher.frontmostBundleID() == nil, "no app in front is nil")
        #expect(under.reports.all.isEmpty, "a live read reports nothing")
    }

    /// Input: the real `FrontAppWatcher()` of this machine, started, read and stopped. Expected: every call
    /// returns, no `onChange` call happens for the first read and `bundleID` is what it was after `stop()`. The
    /// values themselves are not asserted, because they are whatever this machine holds in front. Why: the
    /// `NSWorkspace` based initialiser is the one part the injected tests cannot cover, and a fault there would
    /// take the app down at launch.
    @Test("the watcher of the real workspace starts, reads and stops")
    func watcherOfTheRealWorkspaceStartsReadsAndStops() {
        let watcher = FrontAppWatcher()
        let reports = Reports()
        watcher.onChange = { reports.record($0) }
        watcher.start()
        let tracked = watcher.bundleID
        _ = watcher.frontmostBundleID()
        watcher.stop()
        #expect(watcher.bundleID == tracked, "stop leaves the tracked app as it was")
        #expect(reports.all.isEmpty, "the first read of a start is no change")
    }
}
