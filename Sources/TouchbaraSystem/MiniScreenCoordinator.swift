import CoreGraphics
import Foundation
import TouchbaraCore

/// Runs the mini screen's state: the preferences, the bar's place, what is shown, and the refresh while the panel is shown.
/// It answers the touch commands through the router. It saves only the field it changed, and each save reads the stored
/// values first, so a value another writer stored is kept. Main thread only.
public final class MiniScreenCoordinator {
    /// How often the window list is read and the outlines drawn while the panel is shown, in seconds.
    public static let refreshInterval: TimeInterval = 0.25

    /// What is shown now: the visibility, the frames and the projection.
    public private(set) var scene: MiniScreenScene

    private let store: any MiniScreenPreferenceStore
    private let presenter: any MiniScreenPresenting
    private let timer: any MiniScreenRefreshTiming
    private let router: MiniScreenGestureRouter
    private let windows: MiniScreenWindowList
    private let environment: MiniScreenEnvironment
    private let gap: CGFloat
    private var preferences = MiniScreenPreferences()
    private var bar: MiniScreenBar?
    private var pendingWidth: CGFloat?
    private var isStarted = false
    private var isRefreshing = false

    /// A coordinator that shows nothing until `start()`. `gap` is the space between the panel and the bar's row.
    public init(
        store: any MiniScreenPreferenceStore, presenter: any MiniScreenPresenting,
        timer: any MiniScreenRefreshTiming,
        router: MiniScreenGestureRouter, windows: MiniScreenWindowList, environment: MiniScreenEnvironment,
        gap: CGFloat
    ) {
        self.store = store
        self.presenter = presenter
        self.timer = timer
        self.router = router
        self.windows = windows
        self.environment = environment
        self.gap = gap
        scene = MiniScreenScene.make(preferences: MiniScreenPreferences(), bar: nil, gap: gap)
    }

    /// Starts the mini screen: loads the stored preferences and shows them at once.
    public func start() {
        isStarted = true
        preferences = store.load()
        applyScene(animated: false)
    }

    /// Stops the mini screen at once: the timer stops, touches are cancelled, a coast and a swipe are ended, and nothing is
    /// shown.
    public func stop() {
        isStarted = false
        timer.stop()
        isRefreshing = false
        presenter.cancelTouches()
        router.stopCoast()
        router.cancelSwipe()
        scene = MiniScreenScene.make(preferences: preferences, bar: nil, gap: gap)
        presenter.present(scene, animated: false)
    }

    /// Reports the bar's place on the display, or nil when the bar is hidden. The mini screen follows it.
    public func setBar(_ newBar: MiniScreenBar?) {
        guard newBar != bar else { return }
        bar = newBar
        guard isStarted else { return }
        applyScene(animated: false)
    }

    /// Carries out a command from the touch adapter or the panel's controls.
    public func handle(_ command: MiniScreenCommand) {
        switch command {
        case .showMiniScreen: setShown(true)
        case .hideMiniScreen: setShown(false)
        case .resize(let width): resize(to: width)
        case .raise, .beginSwipe, .scroll, .endSwipe, .cancelSwipe: router.route(command)
        }
    }

    /// A touch began on the map or the panel, so a coast still moving stops. Returns true when it stopped one, so the
    /// touch's tap is told that it only stopped the coast.
    @discardableResult
    public func touchBegan() -> Bool {
        router.stopCoast()
    }

    /// The grip drag ended. The width it settled on is saved, once, when the drag changed it.
    public func gripEnded() {
        guard let width = pendingWidth else { return }
        pendingWidth = nil
        var stored = store.load()
        stored.width = width
        store.save(stored)
        preferences = stored
    }

    /// A mini screen setting changed in Settings: the preferences are reloaded and shown.
    public func settingsChanged() {
        preferences = store.load()
        guard isStarted else { return }
        applyScene(animated: false)
    }

    /// Reads the window list and the display frames once, and shows the outlines, the touch surface and the front app
    /// built from that read. Does nothing unless the panel is shown. The router then ends a swipe whose window has left
    /// the list.
    public func refresh() {
        guard isStarted, scene.visibility == .panel, let projection = scene.projection else { return }
        let reads = environment.windowReads()
        windows.update(reads)
        let outlines = MiniScreenOutlines.build(
            windows: reads.map(\.window), regularApps: environment.regularApps(), ownPID: environment.ownPID,
            projection: projection)
        let surface = MiniScreenSurface.make(
            outlines: outlines, reads: reads, clickThroughNumbers: environment.clickThroughNumbers(),
            displayFrames: environment.displayFrames(), panelFrame: scene.panelFrame)
        presenter.showOutlines(
            outlines, surface: surface, frontAppPID: environment.frontmostPID(),
            accessibilityMissing: !environment.isTrusted())
        router.endIfTargetGone()
    }

    private func setShown(_ shown: Bool) {
        var stored = store.load()
        stored.isShown = shown
        store.save(stored)
        preferences = stored
        guard isStarted else { return }
        applyScene(animated: true)
    }

    /// Records the width a grip drag reached, and shows it when the panel can be shown. A width given with no bar, or
    /// while the mini screen is not started, is still recorded: a drag cut short by the bar hiding or by stop sends the
    /// start width back with nothing to show it on, and the save at the drag's end must keep that width, not the one
    /// the drag reached.
    private func resize(to width: CGFloat) {
        if let bar {
            preferences.width = MiniScreenSizing.clampedWidth(width, displayWidth: bar.display.width)
        } else {
            preferences.width = width
        }
        pendingWidth = preferences.width
        guard isStarted, bar != nil else { return }
        applyScene(animated: false)
    }

    /// Recomputes the scene from the preferences and the bar, and shows it. When the panel is not what is shown,
    /// touches are cancelled, the coast and the swipe are ended and the refresh stops. When it is, the refresh runs.
    private func applyScene(animated: Bool) {
        scene = MiniScreenScene.make(preferences: preferences, bar: bar, gap: gap)
        router.displayFrame = bar?.display ?? .zero
        guard scene.visibility == .panel else {
            stopRefreshing()
            presenter.cancelTouches()
            router.stopCoast()
            router.cancelSwipe()
            presenter.present(scene, animated: animated)
            return
        }
        presenter.present(scene, animated: animated)
        startRefreshing()
        refresh()
    }

    private func startRefreshing() {
        guard !isRefreshing else { return }
        isRefreshing = true
        timer.start(every: Self.refreshInterval) { [weak self] in
            self?.refresh()
        }
    }

    private func stopRefreshing() {
        isRefreshing = false
        timer.stop()
    }
}
