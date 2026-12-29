/// The condition that stops an app command press from running. The cases are in the order the rule checks them, and
/// the first one that holds is the reason the button shows.
public enum AppCommandRefusal: Equatable, Sendable {
    /// The button has no route: its reference names no row of the table, or a row the table does not offer.
    case noRoute
    /// The key that Herdr's keys file gives the command is not a command of the table, or is not a command at all.
    /// The button is not offered and does not run.
    case keyNotACommand
    /// The app is not on this Mac.
    case notInstalled
    /// The app is installed, but its command tool is not at its path.
    case toolMissing
    /// The app is installed, but it is not running.
    case notRunning
    /// A run of this button is already going, so this press is ignored.
    case busy
}

/// What a press of an app command button does: run its route, or refuse for the reason given.
public enum AppCommandPressDecision: Equatable, Sendable {
    /// The press runs the route.
    case run(AppCommandRoute)
    /// The press does not run, and the button shows the reason.
    case refused(AppCommandRefusal)
}

/// How much of the app is on this Mac: not installed, installed with its command tool missing, or installed with the
/// tool at its path.
public enum AppInstallation: Equatable, Sendable {
    /// The app is not on this Mac.
    case notInstalled
    /// The app is on this Mac, but its command tool is not at its path.
    case toolMissing
    /// The app is on this Mac and its command tool is at its path.
    case installed
}

/// The press decision of an app command button. It is the one home of the rule that a press runs only when every
/// check passes. Pure: the app reads the installation, whether the app runs, whether the button is busy and what the
/// key says, and passes each in.
public enum AppCommandPressRule {
    /// Decides a press.
    ///
    /// - Parameters:
    ///   - route: the route of the button, or nil when the button has none.
    ///   - key: what Herdr's keys file says the button's key does.
    ///   - installation: whether the app is on this Mac and its command tool is at its path.
    ///   - running: true when the app is running.
    ///   - busy: true when a run of this button is already going.
    /// - Returns: `.run` with the route when every check passes, otherwise the first refusal in the order of
    ///   `AppCommandRefusal`.
    public static func decide(
        route: AppCommandRoute?, key: HerdrKeyAnswer, installation: AppInstallation, running: Bool, busy: Bool
    ) -> AppCommandPressDecision {
        guard let route else { return .refused(.noRoute) }
        guard key.offersButton else { return .refused(.keyNotACommand) }
        guard installation != .notInstalled else { return .refused(.notInstalled) }
        guard installation == .installed else { return .refused(.toolMissing) }
        guard running else { return .refused(.notRunning) }
        guard !busy else { return .refused(.busy) }
        return .run(route)
    }
}

extension HerdrKeyAnswer {
    /// True when a button whose key holds this answer is offered: the key runs a command of the table, or Herdr's
    /// shipped default for the key does. An answer that runs a command outside the table, or that is not a command,
    /// leaves the button out.
    public var offersButton: Bool {
        switch self {
        case .command, .shippedDefault:
            return true
        case .outsideSet, .notACommand:
            return false
        }
    }
}
