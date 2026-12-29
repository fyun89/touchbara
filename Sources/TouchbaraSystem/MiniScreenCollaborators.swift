import CoreGraphics
import Foundation
import TouchbaraCore

/// Raises the window of a mini screen target. `MiniScreenWindowRaiser` is the real one.
public protocol MiniScreenRaising {
    func raise(windowNumber: CGWindowID, bounds: CGRect, ownerPID: pid_t) -> MiniScreenRaiseOutcome
}

/// The swipe session as the router drives it. `MiniScreenSwipeSession` is the real one.
public protocol MiniScreenSwipeDriving {
    /// Begins a swipe at `spot` on `target`. Returns false when the session turns the swipe down.
    func begin(target: MiniScreenTarget, spot: CGPoint) throws -> Bool
    func scroll(by delta: CGVector) throws
    func end() throws
    /// Cuts the swipe short, as a cancelled touch does: its end goes out, but no coast follows.
    func cancel() throws
    /// Stops the coast under way, if there is one, and reports whether one was stopped.
    func stopCoast() throws -> Bool
    func endIfTargetGone() throws
}

/// The on-screen dot that follows a swipe. Points are top-left global, as the session and the router work in them.
public protocol MiniScreenDotDisplaying {
    /// Shows the dot over `displayFrame`, the display the swipe is on.
    func begin(displayFrame: CGRect)
    func follow(at centre: CGPoint)
    /// Hides the dot after its fade.
    func finish()
    /// Hides the dot at once.
    func cancel()
}

/// The panel, the notch and the touch surface, as the coordinator shows them.
public protocol MiniScreenPresenting {
    /// Shows `scene`. `animated` slides the panel in or out; a change of size or place is never animated.
    func present(_ scene: MiniScreenScene, animated: Bool)
    /// Gives the map its outlines and the touch adapter its surface, both from one window-list read.
    func showOutlines(
        _ outlines: [MiniScreenOutline], surface: MiniScreenSurface, frontAppPID: pid_t?,
        accessibilityMissing: Bool
    )
    /// Ends every touch under way, so no callback of a touch that has ended is answered.
    func cancelTouches()
}

/// The timer that runs the coordinator's refresh while the panel is shown.
public protocol MiniScreenRefreshTiming {
    /// Runs `action` every `interval` seconds until `stop()`, replacing any timer already running.
    func start(every interval: TimeInterval, _ action: @escaping () -> Void)
    func stop()
}

/// The system reads the coordinator needs at each refresh, as closures so a test can give any answer. The app gives
/// the real reads.
public struct MiniScreenEnvironment {
    /// The windows on screen now, front to back, with their opacity and sharing state.
    public let windowReads: () -> [MiniScreenWindowRead]
    /// The processes of the apps that have a Dock icon, by process id, with their names.
    public let regularApps: () -> [pid_t: String]
    /// The process id of the front-most app, if there is one.
    public let frontmostPID: () -> pid_t?
    /// Touchbara's own process id. Its windows are never outlined.
    public let ownPID: pid_t
    /// Whether this process is trusted for Accessibility now.
    public let isTrusted: () -> Bool
    /// The window numbers of the windows that let touches through: the on-screen dot only.
    public let clickThroughNumbers: () -> Set<CGWindowID>
    /// The frames of the displays that are active now, in top-left-origin global points, read at each refresh. An
    /// environment given none marks no window as a full-display overlay.
    public let displayFrames: () -> [CGRect]

    public init(
        windowReads: @escaping () -> [MiniScreenWindowRead], regularApps: @escaping () -> [pid_t: String],
        frontmostPID: @escaping () -> pid_t?, ownPID: pid_t, isTrusted: @escaping () -> Bool,
        clickThroughNumbers: @escaping () -> Set<CGWindowID>,
        displayFrames: @escaping () -> [CGRect] = { [] }
    ) {
        self.windowReads = windowReads
        self.regularApps = regularApps
        self.frontmostPID = frontmostPID
        self.ownPID = ownPID
        self.isTrusted = isTrusted
        self.clickThroughNumbers = clickThroughNumbers
        self.displayFrames = displayFrames
    }
}

extension MiniScreenSwipeSession: MiniScreenSwipeDriving {}

extension MiniScreenWindowRaiser: MiniScreenRaising {}
