import AppKit
import TouchbaraCore

/// Implements Core's `ActionPerforming` for keystrokes, media keys, opening URLs (apps open from a file URL),
/// typing a text into the app in front and the actions the system owns. Keystrokes, media keys and typed text
/// need Accessibility permission and throw `permissionMissing` without it, and nothing is typed without it.
/// Mode switches are the app's own state, so `switchGroup` is refused here. A script runs only from a bar button,
/// so `runScript` is refused here whatever the switch or the approval says, and no script is started from this bridge.
/// An app command runs only from a bar button as well, so `appCommand` is refused here and no key is posted for it.
/// Macros (`steps`) are refused here too, because they run only from a bar button.
public final class SystemActionBridge: ActionPerforming {
    private let isTrusted: () -> Bool
    private let typeText: (String) throws -> Void

    /// The bridge the app builds with `SystemActionBridge()`: the Accessibility permission is asked of the
    /// system, and the text is typed as the keyboard does.
    public convenience init() {
        self.init(isTrusted: { AccessibilityPermission.isTrusted }, typeText: TextPoster.type)
    }

    /// Both steps of the bridge. This is for tests only and is not public, so that no importing module can
    /// build a bridge that skips the Accessibility permission check.
    init(
        isTrusted: @escaping () -> Bool,
        typeText: @escaping (String) throws -> Void
    ) {
        self.isTrusted = isTrusted
        self.typeText = typeText
    }

    public func perform(_ action: BarAction) throws {
        switch action {
        case .keystroke(let keyCode, let modifiers):
            try requireAccessibility()
            try KeystrokePoster.press(keyCode: keyCode, modifiers: modifiers)
        case .mediaKey(let key):
            try requireAccessibility()
            try MediaKeyPoster.press(key)
        case .openURL(let url):
            try open(url)
        case .typeText(let text, _):
            try requireAccessibility()
            try typeText(text)
        case .switchGroup:
            throw SystemError.unsupported("Mode switches are handled by the app")
        case .runScript:
            throw SystemError.refused("Script buttons run only from the bar")
        case .appCommand:
            throw SystemError.refused("App commands run only from the bar")
        case .steps:
            throw SystemError.refused(MacroWords.runsOnlyFromBar)
        }
    }

    private func requireAccessibility() throws {
        guard isTrusted() else {
            throw SystemError.permissionMissing("Accessibility")
        }
    }

    private func open(_ url: URL) throws {
        guard NSWorkspace.shared.open(url) else {
            throw SystemError.failed("Opening \(url.absoluteString)")
        }
    }
}
