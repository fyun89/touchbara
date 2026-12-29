/// The words of app buttons: the tooltip and the Settings detail, the accessible name, the tooltips of a dimmed button
/// and the command name of the failure line. Each sentence has one home here, so the bar, the status menu and the
/// Settings rows say the same thing.
public enum AppCommandWords {
    /// The tooltip and the Settings detail of a button: its help in its app, such as "Split side by side in Herdr".
    public static func detail(help: String, app: String) -> String {
        "\(help) in \(app)"
    }

    /// The accessible name of a button, which VoiceOver reads: its help, a comma and its app, such as
    /// "Split side by side, Herdr".
    public static func accessibleName(help: String, app: String) -> String {
        "\(help), \(app)"
    }

    /// The tooltip of a dimmed button whose app is not running, such as "Herdr is not running.".
    public static func notRunning(app: String) -> String {
        "\(app) is not running."
    }

    /// The tooltip of a dimmed button whose app is not installed, such as "Herdr is not on this Mac.".
    public static func notInstalled(app: String) -> String {
        "\(app) is not on this Mac."
    }

    /// The tooltip of a placed button that has no background route, so the app must be brought to the front.
    public static func noRoute(app: String) -> String {
        "This button needs \(app) in front, so it can't work in a group."
    }

    /// The tooltip of a dimmed button whose app is installed but whose command tool is not there, such as
    /// "Herdr's command tool is not on this Mac.".
    public static func toolMissing(app: String) -> String {
        "\(app)'s command tool is not on this Mac."
    }

    /// The tooltip of a dimmed button for the refusal that stops its press, or nil when the press is only ignored. A
    /// busy button has no words, since its press is ignored and the button still works. A key that is not a command
    /// shows the same words as a button with no route, since neither leaves a command to run.
    public static func sentence(for refusal: AppCommandRefusal, app: String) -> String? {
        switch refusal {
        case .noRoute, .keyNotACommand:
            return noRoute(app: app)
        case .notInstalled:
            return notInstalled(app: app)
        case .toolMissing:
            return toolMissing(app: app)
        case .notRunning:
            return notRunning(app: app)
        case .busy:
            return nil
        }
    }

    /// The name of the command in the failure line. `SystemError.failed` adds " failed" to it, so the line reads
    /// "Herdr command failed".
    public static func commandName(app: String) -> String {
        "\(app) command"
    }

    /// The heading of an app's buttons in the Hidden list, such as "Herdr Buttons".
    public static func heading(app: String) -> String {
        "\(app) Buttons"
    }
}
