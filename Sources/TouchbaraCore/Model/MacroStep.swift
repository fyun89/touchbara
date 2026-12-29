import Foundation

/// One step of a Run Steps button, which runs its steps in order. The file form is in `MacroStep+Coding.swift`.
/// A step is judged when it is read: a text by `BarAction.typeTextProblem`, an address by `MacroRule.stepURLProblem`
/// and a wait by `MacroRule.waitProblem`.
public enum MacroStep: Equatable, Sendable {
    /// Presses a key with optional modifiers, as a keystroke button does. The Return key is key code 36.
    case keystroke(keyCode: UInt16, modifiers: Set<KeyModifier>)
    /// Types `text` as typed characters, without pressing Return.
    case typeText(String)
    /// Opens an app bundle or a web address. A step opens nothing else.
    case openURL(URL)
    /// Waits for this many milliseconds before the next step.
    case wait(milliseconds: Int)
}
