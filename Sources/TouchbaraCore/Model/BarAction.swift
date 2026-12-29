import Foundation

/// What a button does when it is pressed. The config form is in `BarAction+Coding.swift`.
public enum BarAction: Equatable, Sendable {
    /// Presses a key with optional modifiers. `keyCode` is the macOS virtual key code.
    case keystroke(keyCode: UInt16, modifiers: Set<KeyModifier>)
    case mediaKey(MediaKey)
    /// Opens a URL. A file URL to an app bundle opens that app.
    case openURL(URL)
    /// Shows the group with this id. A target that is not in the config is not an error here: `GroupTarget.resolve`
    /// says so when the bar draws the button.
    case switchGroup(GroupID)
    /// Types `text` into the app in front, as typed characters. The file form is
    /// `{"type":"typeText","text":"Approve"}`, the text is held to `typeTextProblem`, and the action needs
    /// Accessibility permission. When `pressReturn` is true, Return is pressed after the text, and the file form
    /// adds `"pressReturn":true`. A text without it types no Return.
    ///
    /// `typeText` is a config-file action only. It must never become a button type of any future API.
    case typeText(String, pressReturn: Bool = false)
    /// Runs the script file at `path`. The file form is `{"type":"runScript","path":"/abs/deploy.sh"}`.
    /// Only a bar button runs one: `SystemActionBridge` refuses this action, so no other caller can
    /// start a script.
    case runScript(path: String)
    /// Runs the built-in command of the app button `button`, such as "app.herdr.split-right". The file form is
    /// `{"type":"appCommand","button":"app.herdr.split-right"}`. The command comes from Touchbara's own table, never
    /// from the file. Only a bar button runs one: `SystemActionBridge` refuses this action, as it refuses a script.
    case appCommand(button: String)
    /// Runs `steps` in order, as a Run Steps button does. The file form is `{"type":"steps","steps":[...]}`, and the
    /// steps are held to `MacroRule.stepsProblem`. Only a bar button runs them: `SystemActionBridge` refuses this action.
    case steps([MacroStep])
}
