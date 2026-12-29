/// What an app's state reads as for an app command button: how much of the app is on this Mac, and whether it runs. The
/// bar reads it at each build and at each launch and quit, and a press reads it again. Pure.
public struct AppCommandReading: Equatable, Sendable {
    /// How much of the app is on this Mac.
    public let installation: AppInstallation
    /// True when the app runs.
    public let running: Bool

    public init(installation: AppInstallation, running: Bool) {
        self.installation = installation
        self.running = running
    }

    /// The reading of a button that has no row in the command table, or that is read before any read. Its app is taken
    /// as not on this Mac and not running, so nothing runs.
    public static let missing = AppCommandReading(installation: .notInstalled, running: false)

    /// The reading of an app from what the Mac reports: whether the app is on this Mac, whether it runs, and whether
    /// its command tool is at its path. An app that is not on this Mac reads as not installed whatever a file at its
    /// tool's path says, so a stray file cannot make a missing app look installed. Its running state is kept as the Mac
    /// gives it.
    public static func reading(appInstalled: Bool, running: Bool, toolFound: Bool) -> AppCommandReading {
        guard appInstalled else {
            return AppCommandReading(installation: .notInstalled, running: running)
        }
        return AppCommandReading(installation: toolFound ? .installed : .toolMissing, running: running)
    }
}
