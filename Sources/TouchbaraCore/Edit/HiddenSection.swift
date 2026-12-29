import Foundation

/// The heading a Hidden row is listed under. The heading follows what an entry does, never
/// where it came from, so a built-in button and a user button that do the same thing share one heading.
public enum HiddenSection: Int, CaseIterable, Comparable, Sendable {
    /// The three spacer entries.
    case spacers
    /// Keys and top-row controls: keystroke buttons, media keys, sliders and toggles.
    case keyboard
    /// Every other offered item: website buttons, group switches, typed text, scripts and other actions.
    case custom
    /// Open App buttons, both the offered ones and the installed apps.
    case apps

    /// The order the headings are drawn in, which is the order of the cases.
    public static func < (lhs: HiddenSection, rhs: HiddenSection) -> Bool {
        lhs.rawValue < rhs.rawValue
    }

    /// The words the heading is drawn with.
    public var heading: String {
        switch self {
        case .spacers:
            return "Spacers"
        case .keyboard:
            return "Keyboard"
        case .custom:
            return "Custom"
        case .apps:
            return "Apps"
        }
    }

    /// The heading `item` is listed under.
    public static func of(_ item: BarItem) -> HiddenSection {
        switch item.kind {
        case .spacer:
            return .spacers
        case .toggle, .slider:
            return .keyboard
        case .button(let action):
            return section(for: action)
        }
    }

    /// The file URL of the app `item` opens, when the item is an Open App button, or nil for any other item.
    public static func appURL(of item: BarItem) -> URL? {
        guard case .button(.openURL(let url)) = item.kind, isAppFile(url) else { return nil }
        return url
    }

    /// The heading a button's action is listed under: keystrokes and media keys under Keyboard, an app file under Apps,
    /// and every other action under Custom.
    private static func section(for action: BarAction) -> HiddenSection {
        switch action {
        case .keystroke, .mediaKey:
            return .keyboard
        case .openURL(let url):
            return isAppFile(url) ? .apps : .custom
        case .switchGroup, .typeText, .runScript, .appCommand, .steps:
            return .custom
        }
    }

    /// True when `url` is a file whose name ends in ".app", in any case.
    private static func isAppFile(_ url: URL) -> Bool {
        url.isFileURL && AppBundleName.isBundleName(url.lastPathComponent)
    }
}
