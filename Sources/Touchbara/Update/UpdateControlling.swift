import TouchbaraCore

/// What the rest of the app needs from the updater: what kind of build this is, whether a check can run now, the
/// daily-check setting, whether a found update is showing, and the check itself. A release build implements it with
/// Sparkle; a source build has no Sparkle object behind it at all.
protocol UpdateControlling: AnyObject {
    /// What this build is: a release build that updates, or a source build that does not.
    var availability: UpdateAvailability { get }
    /// True when a check can run now. Always false in a source build.
    var canCheck: Bool { get }
    /// The daily-check setting. Always false in a source build.
    var automaticChecks: Bool { get set }
    /// True from the moment a found update is shown until its session finishes.
    var updateFound: Bool { get }
    /// Runs a check, then brings the app forward so that the update window shows in front.
    func checkForUpdates()
    /// Calls the handler at once with `canCheck`, and again each time it changes.
    func observeCanCheck(_ handler: @escaping (Bool) -> Void)
}
