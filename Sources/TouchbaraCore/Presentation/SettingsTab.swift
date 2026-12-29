/// The tabs of the Settings window: the order they come in, the word and the SF Symbol of each tab's toolbar
/// button, and how the text stored in user defaults becomes the tab the window opens on. The app builds its
/// tabs from these cases, so the case order is the order the user sees the tabs in.
public enum SettingsTab: String, CaseIterable, Sendable {
    case general
    case appearance
    case functions
    case integrations
    case advanced

    /// The word the user reads: the label under the tab's symbol and the title of the window while it shows.
    public var title: String {
        switch self {
        case .general:
            return "General"
        case .appearance:
            return "Appearance"
        case .functions:
            return "Functions"
        case .integrations:
            return "Integrations"
        case .advanced:
            return "Advanced"
        }
    }

    /// The SF Symbol of the tab's toolbar button. A name the system does not know shows the button with its
    /// label alone.
    public var symbolName: String {
        switch self {
        case .general:
            return "gearshape"
        case .appearance:
            return "paintbrush"
        case .functions:
            return "rectangle.3.group"
        case .integrations:
            return "puzzlepiece.extension"
        case .advanced:
            return "gearshape.2"
        }
    }

    /// The tab a first open shows: the user has not chosen a tab before that, so there is nothing stored.
    public static let defaultTab: SettingsTab = .general
    /// The user defaults key the last chosen tab is stored under.
    public static let lastTabKey = "settingsLastTab"

    /// The tab to open for `stored`, the text in user defaults: nil, empty or unknown gives `defaultTab`. The
    /// text is matched exactly, so a value this app never wrote is unknown and lands on the first tab rather
    /// than being repaired.
    public static func resolve(stored: String?) -> SettingsTab {
        guard let stored, !stored.isEmpty else { return defaultTab }
        return SettingsTab(rawValue: stored) ?? defaultTab
    }
}

/// The status menu item that opens the Settings window: the words on it and the key shown beside them.
public enum SettingsMenuEntry {
    /// "Settings" and one ellipsis character, the mark macOS puts on an item that opens a window. Three dots
    /// would show a longer mark than the system's own.
    public static let title = "Settings\u{2026}"
    /// The key beside the title: Command-comma, the standard key that opens a Mac app's Settings window.
    public static let keyEquivalent = ","
}
