import Testing

@testable import TouchbaraCore

/// Whether a key press is Command-W, the key the Settings window closes on beside the red button and Esc (Settings
/// window, "Close with the red button, Command-W or Esc").
@Suite("Close window key")
struct CloseWindowKeyRuleTests {
    /// One press of a key as the window reads it: the four modifiers the rule looks at, the character the event
    /// carries, and whether that press must close the window.
    struct Press: CustomStringConvertible {
        let command: Bool
        let shift: Bool
        let option: Bool
        let control: Bool
        let character: String?
        let closes: Bool

        /// The press as text, so that a failing expectation names the press it failed on.
        var description: String {
            let modifiers = "command \(command), shift \(shift), option \(option), control \(control)"
            return modifiers + ", character \(character ?? "nil")"
        }
    }

    /// The presses that do not close: Command with another key, "w" with no Command at all, Command with a second
    /// modifier, and a press that carries no character or an empty one.
    static let otherPresses: [Press] = [
        Press(command: true, shift: false, option: false, control: false, character: "q", closes: false),
        Press(command: false, shift: false, option: false, control: false, character: "w", closes: false),
        Press(command: true, shift: true, option: false, control: false, character: "w", closes: false),
        Press(command: true, shift: true, option: false, control: false, character: "W", closes: false),
        Press(command: true, shift: false, option: true, control: false, character: "w", closes: false),
        Press(command: true, shift: false, option: false, control: true, character: "w", closes: false),
        Press(command: true, shift: false, option: false, control: false, character: nil, closes: false),
        Press(command: true, shift: false, option: false, control: false, character: "", closes: false)
    ]

    /// Input: Command-W, and Command-W as Caps Lock shows it, a capital "W". Expected: both close. Why: Command-W is
    /// the key the window closes on, and Caps Lock shows the capital of the same letter without making it another key.
    @Test("Command-W closes the window, with or without Caps Lock", arguments: ["w", "W"])
    func commandWCloses(_ character: String) {
        let closed = CloseWindowKeyRule.isClose(
            command: true, shift: false, option: false, control: false, character: character)
        #expect(closed)
    }

    /// Input: every press in `otherPresses`. Expected: none of them closes. Why: the key is Command-W alone, so
    /// another key, no Command, a second modifier and a press with no character are all left to the window's other
    /// handlers rather than closing it.
    @Test(
        "another key, no Command, another modifier or no character does not close",
        arguments: CloseWindowKeyRuleTests.otherPresses)
    func otherPressesDoNotClose(_ press: Press) {
        let closed = CloseWindowKeyRule.isClose(
            command: press.command, shift: press.shift, option: press.option, control: press.control,
            character: press.character)
        #expect(!closed, "\(press)")
    }
}
