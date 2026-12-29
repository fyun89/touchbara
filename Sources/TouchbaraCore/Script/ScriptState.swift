/// Where a script button stands when the bar draws it or a press asks to run it. The states are checked in
/// this order, and the first that applies is the answer: off, invalid path, AppleScript, missing, not
/// executable, too large, not approved, changed, runnable.
public enum ScriptState: CaseIterable, Equatable, Sendable {
    case off
    case invalidPath
    case appleScript
    case missing
    case notExecutable
    case tooLarge
    case notApproved
    case changed
    case runnable
}

extension ScriptState {
    /// The tooltip of the dimmed bar button for this state, or nil when it shows none.
    public var tooltip: String? { words.tooltip }

    /// The note line of the button sheet for this state, or nil when it shows none.
    public var note: String? { words.note }

    /// The words of every state, in one place.
    private var words: (tooltip: String?, note: String?) {
        switch self {
        case .off:
            return (
                tooltip: "Script buttons are off. Turn them on in Settings > Advanced.",
                note: "Script buttons are off."
            )
        case .invalidPath:
            return (
                tooltip: "This script's path is not valid.",
                note: "This script's path is not valid. Choose the file again."
            )
        case .appleScript:
            return (
                tooltip: "AppleScript files aren't supported.", note: "AppleScript files aren't supported."
            )
        case .missing:
            return (tooltip: "Script not found.", note: "This script is not where it was. Choose it again.")
        case .notExecutable:
            return (
                tooltip: "This script can't run.",
                note: "This file can't run. Make it executable or choose another."
            )
        case .tooLarge:
            return (tooltip: "This script is too large to check.", note: "This script is too large to check.")
        case .notApproved:
            return (tooltip: "Open this button in Settings and press OK to allow it.", note: nil)
        case .changed:
            return (
                tooltip: "This script changed. Open the button in Settings and press OK to run it.",
                note: "This script changed since you chose it. Press OK to run the new version."
            )
        case .runnable:
            return (tooltip: nil, note: nil)
        }
    }
}
