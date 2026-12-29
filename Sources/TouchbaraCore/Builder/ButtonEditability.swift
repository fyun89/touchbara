import Foundation

/// Which buttons the builder may change. A button qualifies when the user built it: it
/// is not a built-in, its id does not start with "app." (an app preset owns it), and its action is a
/// keystroke, a script, an app file, a web address, typed text or run steps. Media keys, group switches, app
/// commands, spacers, toggles and sliders are never editable here.
public enum ButtonEditability {
    /// True when the builder may change `item`.
    public static func isEditable(_ item: BarItem) -> Bool {
        guard case .button(let action) = item.kind, !item.id.hasPrefix("app."), !EditRules.isBuiltIn(item)
        else {
            return false
        }
        switch action {
        case .keystroke, .runScript, .typeText, .steps:
            return true
        case .openURL(let url):
            return isAppFile(url) || isWebAddress(url)
        case .mediaKey, .switchGroup, .appCommand:
            return false
        }
    }

    /// True when the URL is an app file, such as /Applications/Safari.app.
    public static func isAppFile(_ url: URL) -> Bool {
        url.isFileURL && url.pathExtension == "app"
    }

    /// True when the URL is an http or https address.
    public static func isWebAddress(_ url: URL) -> Bool {
        guard let scheme = url.scheme?.lowercased() else { return false }
        return scheme == "http" || scheme == "https"
    }
}
