import CoreGraphics
import Testing

@testable import TouchbaraCore
@testable import TouchbaraSystem

/// A touch that begins while a coast runs. The coordinator answers whether that touch stopped the coast, and the
/// touch rule takes the answer as `stoppedCoast`: the tap then raises nothing, while a drag from the same touch still
/// swipes. The session, the router and the window list are fakes, and nothing posts an event.
@Suite("mini screen coast stop by a touch")
struct MiniScreenCoastStopTouchTests {
    /// A coordinator with the panel shown over the bar, started and ready to take touches.
    private func startedCoordinatorRig() -> CoordinatorRig {
        let rig = CoordinatorRig()
        rig.coordinator.setBar(MiniScreenFixtures.bar)
        rig.coordinator.start()
        return rig
    }

    /// A touch rule on the test display, where a movement of 4 map points or more is a swipe.
    private func makeRule() throws -> MiniScreenTouchRule {
        let projection = try #require(MiniScreenProjection(display: MiniScreenFixtures.screen, mapWidth: 256))
        return MiniScreenTouchRule(projection: projection, threshold: 4)
    }

    @Test("the coordinator answers true when a touch stops a coast")
    func coordinatorAnswersTrueWhenItStopsACoast() {
        // Input: a coast is under way (the session says it stopped one), and a touch begins on the map. Expected:
        // the touch answers true. Why: the answer tells the tap that it only stopped the coast, so it raises nothing.
        let rig = startedCoordinatorRig()
        rig.session.stopsCoast = true
        #expect(rig.coordinator.touchBegan() == true)
    }

    @Test("the coordinator answers false when no coast is under way")
    func coordinatorAnswersFalseWithNoCoast() {
        // Input: no coast is under way, and a touch begins on the map. Expected: false, so the tap raises as usual.
        // Why: a touch that stops nothing must not change how its tap behaves.
        let rig = startedCoordinatorRig()
        rig.session.stopsCoast = false
        #expect(!rig.coordinator.touchBegan())
    }

    @Test("the router answers the session's answer when it stops a coast")
    func routerAnswersTheSessionAnswer() {
        // Input: the session stops a coast. Expected: the router answers true, and the session was asked once. Why:
        // the coordinator's answer comes from the router, which must pass the session's answer on.
        let rig = RouterRig()
        rig.session.stopsCoast = true
        #expect(rig.router.stopCoast())
        #expect(rig.session.log == ["stopCoast"])
    }

    @Test("a tap that stopped a coast raises nothing, with the coordinator's answer given to the rule")
    func tapThatStoppedACoastRaisesNothing() throws {
        // Input: a coast is under way, a touch begins on the map and the coordinator's answer is given to the touch
        // rule, then the finger lifts without moving. Expected: no command, so the window is not raised. Why: a tap
        // during a coast only stops the scrolling.
        let rig = startedCoordinatorRig()
        rig.session.stopsCoast = true
        let stopped = rig.coordinator.touchBegan()
        var rule = try makeRule()
        let surface = StubSurface(hit: target)
        let point = CGPoint(x: 50, y: 50)
        _ = rule.began(at: point, on: surface, stoppedCoast: stopped)
        #expect(rule.ended(at: point, on: surface).isEmpty)
    }

    @Test("a drag from a touch that stopped a coast still swipes")
    func dragFromATouchThatStoppedACoastSwipes() throws {
        // Input: the same touch moves 20 map points down, past the threshold, with the coordinator's answer given to
        // the rule. Expected: the first command begins a swipe on the window. Why: the stop covers the tap only, so a
        // drag from the same touch still scrolls.
        let rig = startedCoordinatorRig()
        rig.session.stopsCoast = true
        let stopped = rig.coordinator.touchBegan()
        var rule = try makeRule()
        let surface = StubSurface(hit: target)
        _ = rule.began(at: CGPoint(x: 50, y: 50), on: surface, stoppedCoast: stopped)
        let commands = rule.moved(to: CGPoint(x: 50, y: 70), on: surface)
        guard let first = commands.first, case .beginSwipe(let swipeTarget, _) = first else {
            Issue.record("a drag from a coast-stop touch should begin a swipe, got \(commands)")
            return
        }
        #expect(swipeTarget == target)
    }

    @Test("the next tap raises the window once the coast-stop touch is over")
    func nextTapRaisesAfterTheCoastStopTouch() throws {
        // Input: a coast-stop touch is lifted, then a new touch with no coast to stop taps the same window.
        // Expected: the new tap raises the window. Why: the answer covers the touch that stopped the coast, and
        // nothing after it.
        let rig = startedCoordinatorRig()
        rig.session.stopsCoast = true
        var rule = try makeRule()
        let surface = StubSurface(hit: target)
        let point = CGPoint(x: 50, y: 50)
        _ = rule.began(at: point, on: surface, stoppedCoast: rig.coordinator.touchBegan())
        _ = rule.ended(at: point, on: surface)
        rig.session.stopsCoast = false
        _ = rule.began(at: point, on: surface, stoppedCoast: rig.coordinator.touchBegan())
        #expect(rule.ended(at: point, on: surface) == [.raise(target)])
    }

    @Test("a touch during a swipe with no coast stops nothing, and the swipe goes on to its end")
    func touchDuringARunningSwipeLeavesItRunning() {
        // Input: a swipe is under way on a listed window through the coordinator, and no coast runs. Then a touch
        // begins, through the coordinator's touchBegan over the real session, and the finger scrolls 40 points down and
        // lifts. Expected: the touch answers false and posts nothing, and the swipe posts its scroll and its end in
        // order, as if the touch had not come. Why: a touch that stops no coast must not cut the swipe the finger is
        // still making.
        let rig = Rig()
        let windows = MiniScreenWindowList()
        windows.update([MiniScreenFixtures.read(number: 42, pid: 99)])
        let router = MiniScreenGestureRouter(
            raiser: FakeRaiser(), session: rig.session, dot: FakeDot(), windows: windows, isTrusted: { true },
            dotLead: 24, report: { _ in })
        let environment = MiniScreenEnvironment(
            windowReads: { [] }, regularApps: { [:] }, frontmostPID: { nil }, ownPID: 77,
            isTrusted: { true }, clickThroughNumbers: { [] })
        let coordinator = MiniScreenCoordinator(
            store: MemoryPreferenceStore(), presenter: FakePresenter(), timer: FakeRefreshTimer(),
            router: router, windows: windows, environment: environment, gap: CoordinatorRig.gap)
        coordinator.handle(.beginSwipe(target: target, spot: spot))
        let beforeTouch = rig.trace.entries
        #expect(coordinator.touchBegan() == false)
        #expect(rig.trace.entries == beforeTouch)
        coordinator.handle(.scroll(delta: CGVector(dx: 0, dy: 40)))
        coordinator.handle(.endSwipe)
        #expect(rig.trace.entries == wholeSwipe("scroll changed 40"))
        #expect(!rig.session.isActive)
    }
}
