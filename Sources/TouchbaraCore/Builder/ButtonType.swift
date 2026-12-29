/// The kinds of button the builder makes, in the order the Type pop-up lists them. A new kind is one more
/// case here, with its title and default icon, and its target in `ButtonDraft`.
public enum ButtonType: CaseIterable, Equatable, Sendable {
    /// Opens an app, chosen as an app file.
    case openApp
    /// Opens a web address, http or https.
    case openWebsite
    /// Sends a keyboard shortcut.
    case sendShortcut
    /// Types text into the front app, with an optional Return at the end.
    case typeText
    /// Runs a list of steps in order.
    case runSteps
    /// Runs a script file.
    case runScript

    /// The name the Type pop-up shows.
    public var title: String {
        switch self {
        case .openApp: "Open App"
        case .openWebsite: "Open Website"
        case .sendShortcut: "Send Shortcut"
        case .typeText: "Type Text"
        case .runSteps: "Run Steps"
        case .runScript: "Run Script"
        }
    }

    /// The icon a new button of this kind starts with, until the user picks one.
    public var defaultIcon: ButtonIcon {
        switch self {
        case .openApp: .appIcon
        case .openWebsite: .symbol("globe")
        case .sendShortcut: .symbol("command")
        case .typeText: .symbol("text.cursor")
        case .runSteps: .symbol("play.rectangle")
        case .runScript: .symbol("terminal")
        }
    }
}
