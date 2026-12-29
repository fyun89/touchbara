// Fakes for the mini screen controller tests: the raiser, the swipe driver, the on-screen dot, the presenter, the
// refresh timer, the preference store and the window source. Each conforms to the real protocol and records what it
// was asked, in order. Nothing here posts an event, raises a window or touches UserDefaults.
import CoreGraphics
import Foundation

@testable import TouchbaraCore
@testable import TouchbaraSystem

/// Fixtures shared by the controller tests: the built-in display, the bar above its bottom edge and window reads.
enum MiniScreenFixtures {
    /// The built-in display: 1736 by 1133 points, from the origin.
    static let screen = CGRect(x: 0, y: 0, width: 1736, height: 1133)

    /// The bar over the bottom of `screen`: its row is 40 points high, with its top edge at y 1093.
    static let bar = MiniScreenBar(display: screen, row: CGRect(x: 0, y: 1093, width: 1736, height: 40))

    /// A window-list read of a window with number `number`, owned by `pid`, on `layer`, at `bounds`, with `alpha`.
    static func read(
        number: CGWindowID?, pid: pid_t = 10, layer: Int = 0,
        bounds: CGRect = CGRect(x: 10, y: 20, width: 300, height: 200), alpha: Double? = 1
    ) -> MiniScreenWindowRead {
        MiniScreenWindowRead(
            window: OnScreenWindow(ownerPID: pid, layer: layer, bounds: bounds, windowNumber: number),
            alpha: alpha, sharingState: nil)
    }
}

/// The Accessibility trust the tests set. The closures the controller is given read it at each call.
final class TrustFlag {
    var isTrusted = true
}

/// The messages a router reported, in order.
final class ReportBox {
    var lines: [String] = []
}

/// Records each raise and returns the outcome the test sets.
final class FakeRaiser: MiniScreenRaising {
    struct Call: Equatable {
        let windowNumber: CGWindowID
        let bounds: CGRect
        let ownerPID: pid_t
    }

    var outcome: MiniScreenRaiseOutcome = .raised
    private(set) var calls: [Call] = []

    func raise(windowNumber: CGWindowID, bounds: CGRect, ownerPID: pid_t) -> MiniScreenRaiseOutcome {
        calls.append(Call(windowNumber: windowNumber, bounds: bounds, ownerPID: ownerPID))
        return outcome
    }
}

/// Records each swipe call as a word in `log`: begin, scroll, end, cancel, stopCoast or endIfTargetGone. Throws the
/// error a test sets for that call.
final class FakeSwipeDriver: MiniScreenSwipeDriving {
    struct Begin: Equatable {
        let target: MiniScreenTarget
        let spot: CGPoint
    }

    var beginAccepts = true
    var beginError: Error?
    var scrollError: Error?
    var endError: Error?
    var cancelError: Error?
    var stopCoastError: Error?
    var refreshError: Error?
    private(set) var log: [String] = []
    private(set) var begins: [Begin] = []
    private(set) var scrolls: [CGVector] = []

    func begin(target: MiniScreenTarget, spot: CGPoint) throws -> Bool {
        log.append("begin")
        begins.append(Begin(target: target, spot: spot))
        if let beginError { throw beginError }
        return beginAccepts
    }

    func scroll(by delta: CGVector) throws {
        log.append("scroll")
        scrolls.append(delta)
        if let scrollError { throw scrollError }
    }

    func end() throws {
        log.append("end")
        if let endError { throw endError }
    }

    func cancel() throws {
        log.append("cancel")
        if let cancelError { throw cancelError }
    }

    /// What `stopCoast` reports: true when the fake had a coast to stop.
    var stopsCoast = false

    func stopCoast() throws -> Bool {
        log.append("stopCoast")
        if let stopCoastError { throw stopCoastError }
        return stopsCoast
    }

    func endIfTargetGone() throws {
        log.append("endIfTargetGone")
        if let refreshError { throw refreshError }
    }
}

/// Records what the on-screen dot was asked to do, in `log`, with the frames and centres it was given.
final class FakeDot: MiniScreenDotDisplaying {
    private(set) var log: [String] = []
    private(set) var frames: [CGRect] = []
    private(set) var centres: [CGPoint] = []

    func begin(displayFrame: CGRect) {
        log.append("begin")
        frames.append(displayFrame)
    }

    func follow(at centre: CGPoint) {
        log.append("follow")
        centres.append(centre)
    }

    func finish() {
        log.append("finish")
    }

    func cancel() {
        log.append("cancel")
    }
}

/// Records each presentation and each outline refresh, in order.
final class FakePresenter: MiniScreenPresenting {
    struct Presentation {
        let scene: MiniScreenScene
        let animated: Bool
    }

    struct OutlineShow {
        let outlines: [MiniScreenOutline]
        let surface: MiniScreenSurface
        let frontAppPID: pid_t?
        let accessibilityMissing: Bool
    }

    private(set) var presentations: [Presentation] = []
    private(set) var outlineShows: [OutlineShow] = []
    private(set) var cancelCount = 0

    /// Runs each time the coordinator cancels touches, after the count goes up. A test sets it to play the touch
    /// adapter, which sends a cut-short grip drag's start width back from inside the cancel. Nil by default.
    var onCancelTouches: (() -> Void)?

    /// The last presentation, or nil when none was made.
    var last: Presentation? {
        presentations.last
    }

    func present(_ scene: MiniScreenScene, animated: Bool) {
        presentations.append(Presentation(scene: scene, animated: animated))
    }

    func showOutlines(
        _ outlines: [MiniScreenOutline], surface: MiniScreenSurface, frontAppPID: pid_t?,
        accessibilityMissing: Bool
    ) {
        outlineShows.append(
            OutlineShow(
                outlines: outlines, surface: surface, frontAppPID: frontAppPID,
                accessibilityMissing: accessibilityMissing))
    }

    func cancelTouches() {
        cancelCount += 1
        onCancelTouches?()
    }
}

/// A refresh timer that runs only when the test ticks it. It records each interval it was started with.
final class FakeRefreshTimer: MiniScreenRefreshTiming {
    private(set) var intervals: [TimeInterval] = []
    private(set) var isRunning = false
    private var action: (() -> Void)?

    func start(every interval: TimeInterval, _ action: @escaping () -> Void) {
        intervals.append(interval)
        isRunning = true
        self.action = action
    }

    func stop() {
        isRunning = false
        action = nil
    }

    /// Runs the action the timer holds once, as one tick would. Does nothing when the timer is stopped.
    func tick() {
        action?()
    }
}

/// An in-memory preference store. `saves` holds each save, in order, so a test can see what was written.
final class MemoryPreferenceStore: MiniScreenPreferenceStore {
    var stored: MiniScreenPreferences
    private(set) var saves: [MiniScreenPreferences] = []

    init(_ stored: MiniScreenPreferences = MiniScreenPreferences()) {
        self.stored = stored
    }

    func load() -> MiniScreenPreferences {
        stored
    }

    func save(_ preferences: MiniScreenPreferences) {
        stored = preferences
        saves.append(preferences)
    }
}

/// The window source the controller reads: the windows, the regular apps, the front app, the trust and the
/// click-through numbers. A test sets the values, and `readCount` counts the window reads.
final class FakeWindowSource {
    var reads: [MiniScreenWindowRead] = []
    var regularApps: [pid_t: String] = [:]
    var frontmost: pid_t?
    var trusted = true
    var clickThrough: Set<CGWindowID> = []
    private(set) var readCount = 0

    /// The environment the controller is given, with `ownPID` as Touchbara's own process.
    func environment(ownPID: pid_t) -> MiniScreenEnvironment {
        MiniScreenEnvironment(
            windowReads: {
                self.readCount += 1
                return self.reads
            },
            regularApps: { self.regularApps },
            frontmostPID: { self.frontmost },
            ownPID: ownPID,
            isTrusted: { self.trusted },
            clickThroughNumbers: { self.clickThrough })
    }
}

/// A router with fakes for every collaborator. Window 42 is listed with its bounds unless `listed` is false.
final class RouterRig {
    let raiser: FakeRaiser
    let session: FakeSwipeDriver
    let dot: FakeDot
    let windows: MiniScreenWindowList
    let trust: TrustFlag
    let reports: ReportBox
    let router: MiniScreenGestureRouter

    init(listed: Bool = true) {
        let raiser = FakeRaiser()
        let session = FakeSwipeDriver()
        let dot = FakeDot()
        let windows = MiniScreenWindowList()
        let trust = TrustFlag()
        let reports = ReportBox()
        if listed {
            windows.update([MiniScreenFixtures.read(number: 42, pid: 99)])
        }
        let router = MiniScreenGestureRouter(
            raiser: raiser, session: session, dot: dot, windows: windows, isTrusted: { trust.isTrusted },
            dotLead: 24, report: { reports.lines.append($0) })
        router.displayFrame = MiniScreenFixtures.screen
        self.raiser = raiser
        self.session = session
        self.dot = dot
        self.windows = windows
        self.trust = trust
        self.reports = reports
        self.router = router
    }
}

/// A coordinator with a fake for each collaborator, and the preference store, window source and refresh timer it reads.
final class CoordinatorRig {
    /// The gap between the panel and the bar, in points.
    static let gap: CGFloat = 6

    let store: MemoryPreferenceStore
    let presenter: FakePresenter
    let timer: FakeRefreshTimer
    let session: FakeSwipeDriver
    let dot: FakeDot
    let raiser: FakeRaiser
    let windows: MiniScreenWindowList
    let source: FakeWindowSource
    let coordinator: MiniScreenCoordinator

    init(stored: MiniScreenPreferences = MiniScreenPreferences()) {
        let store = MemoryPreferenceStore(stored)
        let presenter = FakePresenter()
        let timer = FakeRefreshTimer()
        let session = FakeSwipeDriver()
        let dot = FakeDot()
        let raiser = FakeRaiser()
        let windows = MiniScreenWindowList()
        let source = FakeWindowSource()
        let router = MiniScreenGestureRouter(
            raiser: raiser, session: session, dot: dot, windows: windows, isTrusted: { source.trusted },
            dotLead: 24, report: { _ in })
        self.store = store
        self.presenter = presenter
        self.timer = timer
        self.session = session
        self.dot = dot
        self.raiser = raiser
        self.windows = windows
        self.source = source
        coordinator = MiniScreenCoordinator(
            store: store, presenter: presenter, timer: timer, router: router, windows: windows,
            environment: source.environment(ownPID: 77), gap: Self.gap)
    }
}
