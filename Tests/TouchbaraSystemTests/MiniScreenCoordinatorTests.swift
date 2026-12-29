import CoreGraphics
import Testing

@testable import TouchbaraCore
@testable import TouchbaraSystem

@Suite("Mini screen coordinator")
struct MiniScreenCoordinatorTests {
    @Test("a bar reported before the start is kept, and shown when the coordinator starts")
    func barBeforeStartIsKept() {
        // Input: a bar reported before start, with the mini screen on and shown. Expected: nothing is presented and no
        // timer runs until the start, and the start then shows the panel.
        let rig = CoordinatorRig()
        rig.coordinator.setBar(MiniScreenFixtures.bar)
        #expect(rig.presenter.presentations.isEmpty)
        #expect(!rig.timer.isRunning)
        rig.coordinator.start()
        #expect(rig.presenter.last?.scene.visibility == .panel)
    }

    @Test("a start with the panel shown shows it without animation and refreshes every quarter second")
    func startShowsPanelAndTimer() {
        // Input: a bar, the mini screen on and shown, then start. Expected: the panel is presented without animation, the
        // timer runs every 0.25 seconds, and one window read happens at once so the map is filled.
        let rig = CoordinatorRig()
        rig.coordinator.setBar(MiniScreenFixtures.bar)
        rig.coordinator.start()
        #expect(rig.presenter.last?.scene.visibility == .panel)
        #expect(rig.presenter.last?.animated == false)
        #expect(rig.timer.intervals == [0.25])
        #expect(rig.timer.isRunning)
        #expect(rig.source.readCount == 1)
        #expect(rig.presenter.outlineShows.count == 1)
    }

    @Test("a mini screen that is off shows nothing and runs no timer or window read")
    func offStartsNothing() {
        // Input: the mini screen off, on a visible bar, then start. Expected: the nothing visibility, no timer, and no
        // window read.
        let rig = CoordinatorRig(stored: MiniScreenPreferences(isEnabled: false))
        rig.coordinator.setBar(MiniScreenFixtures.bar)
        rig.coordinator.start()
        #expect(rig.presenter.last?.scene.visibility == .nothing)
        #expect(rig.timer.intervals.isEmpty)
        #expect(rig.source.readCount == 0)
    }

    @Test(
        "hiding the panel saves only the shown choice, shows the notch, stops the timer and cancels touches")
    func hidingSavesShownOnly() {
        // Input: the panel shown, then the hide command. Expected: the saved preferences hold the hidden panel with
        // the other three values as they were, the notch is presented, the timer stops, touches are cancelled and the
        // coast is stopped.
        let rig = CoordinatorRig()
        rig.coordinator.setBar(MiniScreenFixtures.bar)
        rig.coordinator.start()
        rig.coordinator.handle(.hideMiniScreen)
        let hidden = MiniScreenPreferences(isEnabled: true, side: .right, width: 260, isShown: false)
        #expect(rig.store.saves.last == hidden)
        #expect(rig.presenter.last?.scene.visibility == .notch)
        #expect(!rig.timer.isRunning)
        #expect(rig.presenter.cancelCount >= 1)
        #expect(rig.session.log.contains("stopCoast"))
    }

    @Test("showing the panel saves the shown choice and starts the timer again")
    func showingSavesShownAndStartsTimer() {
        // Input: a hidden panel on a visible bar, then the show command. Expected: the saved preferences hold the
        // shown panel, the panel is presented, and the timer runs.
        let rig = CoordinatorRig(stored: MiniScreenPreferences(isShown: false))
        rig.coordinator.setBar(MiniScreenFixtures.bar)
        rig.coordinator.start()
        #expect(rig.presenter.last?.scene.visibility == .notch)
        rig.coordinator.handle(.showMiniScreen)
        #expect(rig.store.saves.last?.isShown == true)
        #expect(rig.presenter.last?.scene.visibility == .panel)
        #expect(rig.timer.isRunning)
    }

    @Test("a bar that is hidden shows nothing, stops the timer and cancels touches")
    func hiddenBarShowsNothing() {
        // Input: the panel shown, then the bar reported as hidden. Expected: the nothing visibility, the timer stops,
        // and touches are cancelled.
        let rig = CoordinatorRig()
        rig.coordinator.setBar(MiniScreenFixtures.bar)
        rig.coordinator.start()
        rig.coordinator.setBar(nil)
        #expect(rig.presenter.last?.scene.visibility == .nothing)
        #expect(!rig.timer.isRunning)
        #expect(rig.presenter.cancelCount >= 1)
    }

    @Test("reporting the same bar again presents nothing new, and a change of bar does")
    func sameBarPresentsNothingNew() {
        // Input: the panel shown, then the same bar again, then no bar, then the bar again. Expected: the same bar
        // adds no presentation, and each change adds one.
        let rig = CoordinatorRig()
        rig.coordinator.setBar(MiniScreenFixtures.bar)
        rig.coordinator.start()
        let started = rig.presenter.presentations.count
        rig.coordinator.setBar(MiniScreenFixtures.bar)
        #expect(rig.presenter.presentations.count == started)
        rig.coordinator.setBar(nil)
        rig.coordinator.setBar(MiniScreenFixtures.bar)
        #expect(rig.presenter.presentations.count == started + 2)
    }

    @Test(
        "a resize clamps the width and moves the map without animation, and saves only when the grip drag ends"
    )
    func resizeSavesAtTheEndOfTheDrag() {
        // Input: a width of 2000 during a grip drag on a 1736 point display, then a second drag end with no drag.
        // Expected: the map is presented at 868 points without animation, nothing is saved during the drag, the drag
        // end saves 868, and an end with no drag saves nothing more.
        let rig = CoordinatorRig()
        rig.coordinator.setBar(MiniScreenFixtures.bar)
        rig.coordinator.start()
        rig.coordinator.handle(.resize(width: 2000))
        #expect(rig.presenter.last?.scene.projection?.mapWidth == 868)
        #expect(rig.presenter.last?.animated == false)
        #expect(rig.store.saves.isEmpty)
        rig.coordinator.gripEnded()
        #expect(rig.store.saves.last?.width == 868)
        rig.coordinator.gripEnded()
        #expect(rig.store.saves.count == 1)
    }

    @Test("a width below the minimum is raised to the minimum")
    func resizeRaisesToMinimum() {
        // Input: a width of 50 during a grip drag. Expected: the map is 100 points wide, the minimum.
        let rig = CoordinatorRig()
        rig.coordinator.setBar(MiniScreenFixtures.bar)
        rig.coordinator.start()
        rig.coordinator.handle(.resize(width: 50))
        #expect(rig.presenter.last?.scene.projection?.mapWidth == 100)
    }

    @Test("a change written to the store reaches the panel when settings change, without a restart")
    func settingsChangeReachesPanel() {
        // Input: the panel on the right, then another writer stores the left side, then the settings change.
        // Expected: the panel is presented on the left edge.
        let rig = CoordinatorRig()
        rig.coordinator.setBar(MiniScreenFixtures.bar)
        rig.coordinator.start()
        rig.store.stored = MiniScreenPreferences(isEnabled: true, side: .left, width: 260, isShown: true)
        rig.coordinator.settingsChanged()
        #expect(rig.presenter.last?.scene.side == .left)
        #expect(rig.presenter.last?.scene.panelFrame?.minX == 0)
    }

    @Test("saving keeps the fields another writer changed, because each save loads the stored values first")
    func savingKeepsOtherFields() {
        // Input: the panel on the right, another writer stores the left side and width 300 without a notification,
        // then the hide command. Expected: the save keeps the left side and width 300, and changes only shown.
        let rig = CoordinatorRig()
        rig.coordinator.setBar(MiniScreenFixtures.bar)
        rig.coordinator.start()
        rig.store.stored = MiniScreenPreferences(isEnabled: true, side: .left, width: 300, isShown: true)
        rig.coordinator.handle(.hideMiniScreen)
        let kept = MiniScreenPreferences(isEnabled: true, side: .left, width: 300, isShown: false)
        #expect(rig.store.saves.last == kept)
    }

    @Test("stop turns the mini screen off: the timer stops, touches are cancelled, and nothing is shown")
    func stopTurnsEverythingOff() {
        // Input: the panel shown, then stop. Expected: the timer stops, touches are cancelled, the coast is stopped,
        // and the presented scene shows nothing.
        let rig = CoordinatorRig()
        rig.coordinator.setBar(MiniScreenFixtures.bar)
        rig.coordinator.start()
        rig.coordinator.stop()
        #expect(!rig.timer.isRunning)
        #expect(rig.presenter.cancelCount >= 1)
        #expect(rig.session.log.contains("stopCoast"))
        #expect(rig.presenter.last?.scene.visibility == .nothing)
    }

    @Test("a grip drag end keeps the side another writer stored and saves the width the drag reached")
    func gripEndKeepsOtherFields() {
        // Input: the panel on the right at the default width. Another writer stores the left side without
        // a notification, then a resize to 300 and the drag end. Expected: the save holds the left side
        // and width 300, because the drag end loads the stored values before it changes the width.
        let rig = CoordinatorRig()
        rig.coordinator.setBar(MiniScreenFixtures.bar)
        rig.coordinator.start()
        rig.store.stored = MiniScreenPreferences(isEnabled: true, side: .left, width: 260, isShown: true)
        rig.coordinator.handle(.resize(width: 300))
        rig.coordinator.gripEnded()
        let kept = MiniScreenPreferences(isEnabled: true, side: .left, width: 300, isShown: true)
        #expect(rig.store.saves.last == kept)
    }

    @Test("a grip drag cut short when the bar hides saves the start width, not the width the drag reached")
    func cutShortDragWhenBarHidesSavesStartWidth() {
        // Input: a stored width of 300, a grip drag out to 420, then the bar reported hidden mid-drag.
        // The touch adapter cancels the drag: it sends the start width back and ends the drag. Expected:
        // the save holds width 300, not 420. The restore arrives with no bar to show it on, so it must
        // still be recorded.
        let rig = CoordinatorRig(stored: MiniScreenPreferences(width: 300))
        rig.coordinator.setBar(MiniScreenFixtures.bar)
        rig.coordinator.start()
        rig.coordinator.handle(.resize(width: 420))
        playCutShortGripDrag(rig, startWidth: 300)
        rig.coordinator.setBar(nil)
        #expect(rig.store.saves.last?.width == 300)
    }

    @Test("a grip drag cut short by stop saves the start width, not the width the drag reached")
    func cutShortDragWhenStoppedSavesStartWidth() {
        // Input: a stored width of 300, a grip drag out to 420, then stop mid-drag. The touch adapter
        // cancels the drag: it sends the start width back and ends the drag. Expected: the save holds
        // width 300, not 420. Stop marks the coordinator not started before it cancels touches, so the
        // restore must be recorded even though no scene is shown.
        let rig = CoordinatorRig(stored: MiniScreenPreferences(width: 300))
        rig.coordinator.setBar(MiniScreenFixtures.bar)
        rig.coordinator.start()
        rig.coordinator.handle(.resize(width: 420))
        playCutShortGripDrag(rig, startWidth: 300)
        rig.coordinator.stop()
        #expect(rig.store.saves.last?.width == 300)
    }
}

@Suite("Mini screen coordinator refresh, timer and touches")
struct MiniScreenCoordinatorRefreshTests {
    @Test("a refresh reads the windows once and shows the outlines, the touch surface and the front app")
    func refreshShowsOutlines() {
        // Input: window 5 of regular app 10 on layer 0, window 6 of process 11 (not a regular app) on layer 25, and
        // Touchbara's own window 7 (process 77), which is click-through. Expected: the outlines hold window 5 only,
        // named for its app; the surface has the three windows with only window 7 click-through; the front app is 10.
        let rig = CoordinatorRig()
        let frame = CGRect(x: 0, y: 0, width: 800, height: 600)
        rig.source.reads = [
            MiniScreenFixtures.read(number: 5, pid: 10, bounds: frame),
            MiniScreenFixtures.read(number: 6, pid: 11, layer: 25),
            MiniScreenFixtures.read(number: 7, pid: 77)
        ]
        rig.source.regularApps = [10: "Mail"]
        rig.source.frontmost = 10
        rig.source.clickThrough = [7]
        rig.coordinator.setBar(MiniScreenFixtures.bar)
        rig.coordinator.start()
        let shown = rig.presenter.outlineShows.last
        #expect(shown?.outlines.map(\.windowNumber) == [5])
        #expect(shown?.outlines.first?.ownerPID == 10)
        #expect(shown?.outlines.first?.appName == "Mail")
        #expect(shown?.frontAppPID == 10)
        #expect(shown?.accessibilityMissing == false)
        #expect(shown?.surface.windows.map(\.isClickThrough) == [false, false, true])
        #expect(rig.windows.isListed(5))
        #expect(rig.windows.isListed(6))
    }

    @Test("a refresh with Accessibility off marks the map, and the outlines are still shown")
    func refreshMarksMissingAccessibility() {
        // Input: a refresh with Accessibility off. Expected: the map is told Accessibility is missing, and the
        // outlines it was given are still presented.
        let rig = CoordinatorRig()
        rig.source.reads = [MiniScreenFixtures.read(number: 5, pid: 10)]
        rig.source.regularApps = [10: "Mail"]
        rig.source.trusted = false
        rig.coordinator.setBar(MiniScreenFixtures.bar)
        rig.coordinator.start()
        #expect(rig.presenter.outlineShows.last?.accessibilityMissing == true)
        #expect(rig.presenter.outlineShows.last?.outlines.count == 1)
    }

    @Test("a refresh asks the session to end a swipe whose window has left the list")
    func refreshChecksTheSwipe() {
        // Input: a refresh while the panel is shown. Expected: the session is asked to check its swipe, last.
        let rig = CoordinatorRig()
        rig.coordinator.setBar(MiniScreenFixtures.bar)
        rig.coordinator.start()
        rig.coordinator.refresh()
        #expect(rig.session.log.last == "endIfTargetGone")
    }

    @Test("a refresh does nothing while the panel is hidden")
    func refreshWaitsForThePanel() {
        // Input: the panel hidden, then a refresh. Expected: no window read and no outlines shown.
        let rig = CoordinatorRig(stored: MiniScreenPreferences(isShown: false))
        rig.coordinator.setBar(MiniScreenFixtures.bar)
        rig.coordinator.start()
        rig.coordinator.refresh()
        #expect(rig.source.readCount == 0)
        #expect(rig.presenter.outlineShows.isEmpty)
    }

    @Test("a timer tick refreshes the map while the panel is shown, and does nothing after the timer stops")
    func timerTickRefreshesTheMap() {
        // Input: the panel shown, one tick, then the bar hidden and another tick. Expected: the first tick reads the
        // windows again, and the second tick, with the timer stopped, reads nothing.
        let rig = CoordinatorRig()
        rig.coordinator.setBar(MiniScreenFixtures.bar)
        rig.coordinator.start()
        rig.timer.tick()
        #expect(rig.source.readCount == 2)
        rig.coordinator.setBar(nil)
        rig.timer.tick()
        #expect(rig.source.readCount == 2)
    }

    @Test("a touch that begins stops any coast under way")
    func touchStopsCoast() {
        // Input: a touch beginning on the map while the panel is shown. Expected: the session is asked to stop its
        // coast.
        let rig = CoordinatorRig()
        rig.coordinator.setBar(MiniScreenFixtures.bar)
        rig.coordinator.start()
        rig.coordinator.touchBegan()
        #expect(rig.session.log.last == "stopCoast")
    }

    @Test("a raise and a swipe begin reach the raiser and the session, with the listed bounds")
    func raiseAndBeginAreRouted() {
        // Input: window 42 of process 99 listed on the map, then a raise of it, and a begin of a swipe on it.
        // Expected: the raiser is called once with the listed bounds, and the session is asked to begin once.
        let rig = CoordinatorRig()
        let bounds = CGRect(x: 10, y: 20, width: 300, height: 200)
        rig.source.reads = [MiniScreenFixtures.read(number: 42, pid: 99, bounds: bounds)]
        rig.coordinator.setBar(MiniScreenFixtures.bar)
        rig.coordinator.start()
        let target = MiniScreenTarget(windowNumber: 42, ownerPID: 99)
        rig.coordinator.handle(.raise(target))
        rig.coordinator.handle(.beginSwipe(target: target, spot: CGPoint(x: 120, y: 301)))
        #expect(rig.raiser.calls == [FakeRaiser.Call(windowNumber: 42, bounds: bounds, ownerPID: 99)])
        #expect(rig.session.begins.count == 1)
    }

    @Test("a scroll with no swipe under way reaches nothing")
    func scrollWithoutSwipeIsIgnored() {
        // Input: a scroll command with no swipe begun. Expected: the session is not asked to scroll.
        let rig = CoordinatorRig()
        rig.coordinator.setBar(MiniScreenFixtures.bar)
        rig.coordinator.start()
        rig.coordinator.handle(.scroll(delta: CGVector(dx: 0, dy: -5)))
        #expect(rig.session.scrolls.isEmpty)
    }
}

/// Plays the touch adapter for a cut-short grip drag. Each cancel sends the start width back,
/// then ends the drag, as the adapter does when the drag had moved the map.
private func playCutShortGripDrag(_ rig: CoordinatorRig, startWidth: CGFloat) {
    let coordinator = rig.coordinator
    rig.presenter.onCancelTouches = {
        coordinator.handle(.resize(width: startWidth))
        coordinator.gripEnded()
    }
}
