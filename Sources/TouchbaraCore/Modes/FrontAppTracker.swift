import Foundation

/// One app as the workspace reports it: what the app is called, which process it runs in, and whether it is an
/// app of its own. These three facts are all the bar's rules need, so a report from the workspace and a report
/// from a test are the same thing.
public struct FrontApp: Equatable, Sendable {
    /// The bundle id the app carries, or nil when it has none. Touchbara is told apart by `processID` alone, so
    /// a bundle id never decides whether an app is ours.
    public let bundleID: String?
    /// The process the app runs in. This is the only thing that tells Touchbara from another app.
    public let processID: Int32
    /// Whether the app is an app of its own: the activation policy `.regular`. False for Spotlight, Raycast and
    /// the other accessory apps, which put no app of their own in front.
    public let isRegular: Bool

    /// Builds one reported app. Most apps are regular, so regular is the default and only an accessory app says
    /// otherwise.
    public init(bundleID: String?, processID: Int32, isRegular: Bool = true) {
        self.bundleID = bundleID
        self.processID = processID
        self.isRegular = isRegular
    }
}

/// The app whose buttons the bar shows: the last regular app in front that is not Touchbara. A value type with no
/// system read, no clock and no notification of its own, so the caller feeds it the apps the workspace reports
/// and reads back the bundle id it tracks. The rules then answer the same in a test and on screen.
public struct FrontAppTracker: Equatable, Sendable {
    /// The bundle id of the app whose buttons show, or nil while no app is tracked. Nil at the start, after a
    /// regular app with no bundle id comes to the front, and after the tracked app quits.
    public private(set) var bundleID: String?
    /// The process the tracker was built for, Touchbara's own. It is kept and not only used, so that two
    /// trackers are equal only when the app they track and the process they run for are both the same.
    private let ownProcessID: Int32

    /// Builds a tracker that tracks no app and ignores whatever the process `ownProcessID` reports.
    public init(ownProcessID: Int32) {
        self.ownProcessID = ownProcessID
    }

    /// Feeds the app that came to the front and answers whether the tracked app changed, which is the one thing
    /// worth telling the bar. Touchbara's own process is ignored, so the bar taking and giving back the focus
    /// moves nothing, and so is an accessory app, which puts no app of its own in front and leaves the app
    /// behind it tracked. Any other app becomes the tracked one, and a regular app with no bundle id clears the
    /// tracking, since the app in front cannot be named. The answer is true only when the tracked bundle id
    /// differs from the one before, so the same app coming to the front twice reports one change.
    @discardableResult
    public mutating func activated(_ app: FrontApp) -> Bool {
        guard !isIgnored(app) else { return false }
        let wasTracked = bundleID
        bundleID = app.bundleID
        return wasTracked != bundleID
    }

    /// Feeds the app that quit and answers whether the tracked app changed. Only the app whose buttons show is
    /// worth a change: its tracking is cleared, so the bar knows there is no app to show until another one comes
    /// to the front. Any other app quitting changes nothing, since clearing the tracking for it would empty the
    /// bar while the app in front is still there. The two activations that are ignored are ignored here too, so
    /// neither Touchbara nor an accessory app can clear the bar, whichever bundle id they carry.
    @discardableResult
    public mutating func terminated(_ app: FrontApp) -> Bool {
        guard !isIgnored(app), app.bundleID != nil, app.bundleID == bundleID else { return false }
        bundleID = nil
        return true
    }

    /// Whether `app` is nothing the bar can show buttons for: Touchbara's own process, which is the bar itself
    /// taking and giving back the focus, and an accessory app, which puts no app of its own in front. The rule
    /// is written once here, so an activation and a termination filter the apps the same way.
    private func isIgnored(_ app: FrontApp) -> Bool {
        app.processID == ownProcessID || !app.isRegular
    }
}
