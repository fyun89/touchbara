/// The answers the turn-on alert can give.
public enum ScriptSwitchAnswer: Equatable, Sendable {
    case turnOn
    case cancel
}

/// The question asked before script buttons turn on. Turning on asks first, with Cancel as the default
/// answer, and turning off acts at once.
/// Only Turn On changes the switch, so a config file can never turn it on.
public enum ScriptSwitchAlert {
    /// The question of the alert.
    public static let messageText = "Turn on script buttons?"

    /// The explanation under the question.
    public static let informativeText =
        "A script button runs a file on this Mac with your permissions. Only turn this on for scripts you "
        + "wrote or trust. Touchbara runs only files you choose in the button builder, and asks again when a "
        + "file changes."

    /// The buttons in the order they are added. The first one added is the one Return presses, so Cancel comes first.
    public static let buttons: [ScriptSwitchAnswer] = [.cancel, .turnOn]

    /// The answer Return and Esc give, which is Cancel, so a reflexive Return never turns script buttons on.
    public static let defaultAnswer: ScriptSwitchAnswer = .cancel

    /// The title of the button for `answer`.
    public static func title(for answer: ScriptSwitchAnswer) -> String {
        switch answer {
        case .cancel:
            return "Cancel"
        case .turnOn:
            return "Turn On"
        }
    }

    /// True when a change from `current` to `proposed` needs the alert first: only off to on does.
    public static func asksFirst(current: Bool, proposed: Bool) -> Bool {
        !current && proposed
    }

    /// The switch after `answer` to the alert, given the switch was `current`. Turn On makes it on, and Cancel leaves
    /// it as it was.
    public static func switchAfter(_ answer: ScriptSwitchAnswer, current: Bool) -> Bool {
        switch answer {
        case .turnOn:
            return true
        case .cancel:
            return current
        }
    }
}
