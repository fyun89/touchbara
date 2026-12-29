/// Whether a key press is the Command-W the Settings window closes on. Pure: the caller reads the modifier flags and
/// the characters of a real key event and passes them here, so the rule is tested without an event and a window.
public enum CloseWindowKeyRule {
    /// True when the press is Command-W and nothing else: Command is down and Shift, Option and Control are not, and
    /// the character is "w" in either case, since Caps Lock shows a capital W. Caps Lock, the numeric pad, the
    /// function and the help flags are not inputs here, so they cannot block the key.
    public static func isClose(
        command: Bool, shift: Bool, option: Bool, control: Bool, character: String?
    ) -> Bool {
        guard command, !shift, !option, !control, let character else { return false }
        return character.lowercased() == "w"
    }
}
