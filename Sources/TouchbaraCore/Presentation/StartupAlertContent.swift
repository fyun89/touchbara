import Foundation

/// The words of one launch alert about an old config file. The app only shows them: it turns the style into
/// an alert style and maps the answer of the first button. No text here holds a path.
public struct StartupAlertContent: Equatable, Sendable {
    /// How loud the alert is.
    public enum Style: Equatable, Sendable {
        /// Nothing went wrong; the alert only says what happens next.
        case informational
        /// Something went wrong, and the user can go on.
        case warning
        /// The user is about to lose data.
        case critical
    }

    /// How loud the alert is.
    public let style: Style
    /// The headline, the first line the user reads.
    public let title: String
    /// The rest of the words.
    public let body: String
    /// First button is the default button.
    public let buttons: [String]

    /// Creates the words of one alert from its parts.
    public init(style: Style, title: String, body: String, buttons: [String]) {
        self.style = style
        self.title = title
        self.body = body
        self.buttons = buttons
    }
}

/// The four launch alerts about a config file in the old format, as words.
public enum StartupAlerts {
    /// The sentence the two "continue" alerts share: this session goes on with the new settings only.
    private static let sessionOnly = "Continue uses the new settings for this session only."
    /// The ending of the backup-failed body: the old file stays, and cannot be written to.
    private static let fileStays = """
        The old file stays as it is, and bar changes cannot be saved until it is fixed.
        """

    /// A settings file from an older version was found. Keep the backup and go on, or quit and fix the
    /// file.
    public static func oldFileFound() -> StartupAlertContent {
        StartupAlertContent(
            style: .informational, title: "Found settings from an older version.",
            body: "This version cannot read them. A backup of the old file is kept beside it.",
            buttons: ["Keep a backup and continue", "Quit and fix it myself"])
    }

    /// The old file is still at its path and could not be set aside. Continue, replace it, or quit and
    /// fix it.
    public static func backupFailed(reason: String) -> StartupAlertContent {
        StartupAlertContent(
            style: .warning, title: "Could not back up your old settings.", body: backupBody(reason),
            buttons: ["Continue with new settings", "Replace the old file", "Quit and fix it myself"])
    }

    /// The old file could not be put back, and the old settings are kept at `backupName`, a file name
    /// only.
    public static func oldSettingsKept(reason: String, backupName: String) -> StartupAlertContent {
        StartupAlertContent(
            style: .warning, title: "Could not put your old settings file back.",
            body: keptBody(reason, backupName: backupName),
            buttons: ["Continue with new settings", "Quit and fix it myself"])
    }

    /// The question before Replace writes the defaults over the old file. Cancel is the first button.
    public static func confirmReplace() -> StartupAlertContent {
        StartupAlertContent(
            style: .critical, title: "Replace the old settings file?",
            body: "Your old settings will be lost. This cannot be undone.", buttons: ["Cancel", "Replace"])
    }

    /// The body of the backup-failed alert: the reason when there is one, then the sentence about this
    /// session, then the sentence about the old file that stays as it is.
    private static func backupBody(_ reason: String) -> String {
        sentence(reason, ending: "\n") + sessionOnly + " " + fileStays
    }

    /// The body of the kept-settings alert: the reason when there is one, then the name the old settings
    /// are kept at, then the sentence about this session.
    private static func keptBody(_ reason: String, backupName: String) -> String {
        sentence(reason, ending: " ") + "Your old settings are kept as \(backupName).\n" + sessionOnly
    }

    /// `reason` as its own sentence, or nothing when it holds no word. The spaces, full stops and colons at
    /// both ends are trimmed first, so exactly one full stop and `separator` follow the reason and its
    /// punctuation is never doubled.
    private static func sentence(_ reason: String, ending separator: Character) -> String {
        let trimmed = reason.trimmingCharacters(in: CharacterSet(charactersIn: " .:"))
        return trimmed.isEmpty ? "" : "\(trimmed).\(separator)"
    }
}
