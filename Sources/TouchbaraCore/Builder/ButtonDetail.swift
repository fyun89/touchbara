import Foundation

/// The detail a Functions row shows for a button: what a button the user built does,
/// such as "Opens Google Chrome", "Opens github.com", "Sends ⌥⌘K" or "Runs deploy.sh", and the app a built-in
/// app button opens. Nil for every other item, which keeps the kind word, such as "Button" or "Slider".
public enum ButtonDetail {
    /// The detail of `item`, or nil when its kind word should stand.
    public static func text(for item: BarItem) -> String? {
        guard case .button(let action) = item.kind else { return nil }
        if case .appCommand(let button) = action {
            return appCommandText(button)
        }
        if EditRules.isBuiltIn(item), case .openURL(let url) = action, ButtonEditability.isAppFile(url) {
            return "Opens \(ButtonNames.app(url))"
        }
        guard ButtonEditability.isEditable(item) else { return nil }
        return editedText(for: action)
    }

    /// The detail of a button that runs an app's command: its help in its app, such as "Split side by side in Herdr".
    /// Nil when no preset holds a button of that id, so the kind word stands.
    private static func appCommandText(_ button: String) -> String? {
        guard let entry = AppPresets.button(id: button),
            let preset = AppPresets.preset(holdingButton: button)
        else {
            return nil
        }
        return AppCommandWords.detail(help: entry.help, app: preset.name)
    }

    /// The detail of an action the builder may change.
    private static func editedText(for action: BarAction) -> String? {
        switch action {
        case .openURL(let url):
            return opensText(url)
        case .keystroke(let keyCode, let modifiers):
            return "Sends \(ShortcutText.text(keyCode: keyCode, modifiers: modifiers))"
        case .runScript(let path):
            let name = ButtonNames.scriptFileName(path)
            return name.isEmpty ? "Runs" : "Runs \(name)"
        case .typeText(let text, _):
            return MacroWords.typedDetail(text)
        case .steps(let steps):
            return MacroWords.stepsDetail(count: steps.count)
        case .mediaKey, .switchGroup, .appCommand:
            return nil
        }
    }

    /// "Opens" and the app's name for an app file, or "Opens" and the host for a web address.
    private static func opensText(_ url: URL) -> String {
        ButtonEditability.isAppFile(url)
            ? "Opens \(ButtonNames.app(url))" : "Opens \(ButtonNames.website(url))"
    }
}
