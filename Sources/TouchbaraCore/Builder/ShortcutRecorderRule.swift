/// What the shortcut recorder does with one key press. Pure: the app reads the key code and
/// the modifiers of the event and asks here. Command-Q, Command-W and Command-comma are recorded, never performed, so
/// the recorder answers before any menu does.
public enum ShortcutRecorderRule {
    /// The answer to one key press while the recorder records.
    public enum Answer: Equatable, Sendable {
        /// The key with its modifiers is the shortcut, and recording ends with it.
        case record(ButtonShortcut)
        /// Esc with no modifier: recording ends and the old value stays.
        case cancel
        /// A modifier key alone: nothing is recorded and recording goes on.
        case ignore
    }

    /// The key codes of the modifier keys: Command, Shift, Caps Lock, Option, Control and Fn, on both sides where the
    /// keyboard has two. A press of one of them alone is not a shortcut.
    private static let modifierKeyCodes: Set<UInt16> = [54, 55, 56, 57, 58, 59, 60, 61, 62, 63]
    /// The key code of Esc on the ANSI layout.
    private static let escapeKeyCode: UInt16 = 53
    /// The key code of Space on the ANSI layout, the one key that starts a recording from the focused field.
    private static let spaceKeyCode: UInt16 = 49

    /// The answer to a press of the key `keyCode` with `modifiers` held. A modifier key alone is ignored, Esc with no
    /// modifier cancels, and every other key is recorded with the modifiers it came with.
    public static func answer(keyCode: UInt16, modifiers: Set<KeyModifier>) -> Answer {
        if modifierKeyCodes.contains(keyCode) {
            return .ignore
        }
        if keyCode == escapeKeyCode, modifiers.isEmpty {
            return .cancel
        }
        return .record(ButtonShortcut(keyCode: keyCode, modifiers: modifiers))
    }

    /// True when a press of the key `keyCode` with `modifiers` held starts a recording from the focused, idle field:
    /// Space with no modifier. Return and the keypad Enter do not, so Return reaches the default button
    /// (Add or OK) while the field has focus.
    public static func startsRecording(keyCode: UInt16, modifiers: Set<KeyModifier>) -> Bool {
        keyCode == spaceKeyCode && modifiers.isEmpty
    }
}
