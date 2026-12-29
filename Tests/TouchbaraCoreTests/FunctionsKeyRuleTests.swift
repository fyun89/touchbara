import Testing

@testable import TouchbaraCore

/// Which command a key press asks for in one of the two lists of the Functions tab. The tab draws the two
/// lists and the view hands over the key code and the two modifiers the rule looks at, so the rule lives here
/// and the view holds none of it. The key codes are the Mac virtual key codes of HIToolbox Events.h.
@Suite("Functions key rule")
struct FunctionsKeyRuleTests {
    /// The Mac virtual key codes the rule looks at: Delete and Forward Delete take a Displayed item out of the
    /// bar, the arrows move a Displayed row, and Return and the keypad Enter place a Hidden entry.
    enum Key {
        /// Backspace, the key the Delete command uses on a keyboard with no forward Delete.
        static let delete: UInt16 = 51
        /// Forward Delete, the Delete key of a full keyboard.
        static let forwardDelete: UInt16 = 117
        /// The right arrow, which hides a Displayed item with Command.
        static let rightArrow: UInt16 = 124
        /// The left arrow, which the rule never acts on.
        static let leftArrow: UInt16 = 123
        /// The down arrow, which moves a Displayed row down with Command and Option.
        static let downArrow: UInt16 = 125
        /// The up arrow, which moves a Displayed row up with Command and Option.
        static let upArrow: UInt16 = 126
        /// Return, which places a Hidden entry on the shown group.
        static let returnKey: UInt16 = 36
        /// The Enter key of the keypad, which places a Hidden entry as Return does.
        static let enterKey: UInt16 = 76
    }

    /// One key press as the rule reads it: the key code, the two modifiers the rule looks at and the list the
    /// press lands in. The name says the press in the words of the tab, so a failing expectation names the
    /// press it failed on. Command and Option default to false, so a plain press needs no argument.
    struct Press: CustomStringConvertible {
        /// The words of the press, as the tab says them, such as "Command-Option-Up".
        let name: String
        /// The Mac virtual key code of the pressed key.
        let keyCode: UInt16
        /// The list the press lands in.
        let list: FunctionsDropList
        /// Whether Command is down.
        var command: Bool = false
        /// Whether Option is down.
        var option: Bool = false

        /// The press as text, so that a failing expectation names the press it failed on.
        var description: String {
            let modifiers = "command \(command), option \(option)"
            return "\(name), \(modifiers), key code \(keyCode), list \(list)"
        }
    }

    /// The presses that take a Displayed item out of the bar: Command with Delete, with Forward Delete or with
    /// the right arrow, and no Option.
    static let hidePresses: [Press] = [
        Press(name: "Command-Delete", keyCode: Key.delete, list: .displayed, command: true),
        Press(name: "Command-Forward Delete", keyCode: Key.forwardDelete, list: .displayed, command: true),
        Press(name: "Command-Right arrow", keyCode: Key.rightArrow, list: .displayed, command: true)
    ]

    /// The presses in Displayed that ask for nothing because no modifier is down: a plain Delete, the plain
    /// arrows, which the table reads itself to select a row, and Return, which the tab does not use there.
    static let plainDisplayedPresses: [Press] = [
        Press(name: "Delete", keyCode: Key.delete, list: .displayed),
        Press(name: "Forward Delete", keyCode: Key.forwardDelete, list: .displayed),
        Press(name: "Right arrow", keyCode: Key.rightArrow, list: .displayed),
        Press(name: "Up", keyCode: Key.upArrow, list: .displayed),
        Press(name: "Down", keyCode: Key.downArrow, list: .displayed),
        Press(name: "Return", keyCode: Key.returnKey, list: .displayed),
        Press(name: "keypad Enter", keyCode: Key.enterKey, list: .displayed)
    ]

    /// The presses in Displayed that ask for nothing because the modifier they carry is not one the rule acts
    /// on: Command with the left arrow or with Return, and Option with a hide key, which blocks the hide.
    static let otherDisplayedPresses: [Press] = [
        Press(name: "Command-Left arrow", keyCode: Key.leftArrow, list: .displayed, command: true),
        Press(name: "Command-Return", keyCode: Key.returnKey, list: .displayed, command: true),
        Press(
            name: "Command-Option-Delete", keyCode: Key.delete,
            list: .displayed, command: true, option: true),
        Press(
            name: "Command-Option-Forward Delete", keyCode: Key.forwardDelete,
            list: .displayed, command: true, option: true),
        Press(
            name: "Command-Option-Right arrow", keyCode: Key.rightArrow,
            list: .displayed, command: true, option: true)
    ]

    /// The presses that place a Hidden entry on the shown group: Return and the keypad Enter, with no
    /// modifier down.
    static let showPresses: [Press] = [
        Press(name: "Return", keyCode: Key.returnKey, list: .hidden),
        Press(name: "keypad Enter", keyCode: Key.enterKey, list: .hidden)
    ]

    /// The presses in Hidden that ask for nothing: Return or the keypad Enter with Command or Option down, and
    /// every other key the rule knows, Delete and the arrows included, since only a bare Return places an entry.
    static let otherHiddenPresses: [Press] = [
        Press(name: "Command-Return", keyCode: Key.returnKey, list: .hidden, command: true),
        Press(name: "Option-Return", keyCode: Key.returnKey, list: .hidden, option: true),
        Press(
            name: "Command-Option-Return", keyCode: Key.returnKey,
            list: .hidden, command: true, option: true),
        Press(name: "Delete", keyCode: Key.delete, list: .hidden),
        Press(name: "Up", keyCode: Key.upArrow, list: .hidden),
        Press(name: "Command-Up", keyCode: Key.upArrow, list: .hidden, command: true),
        Press(name: "Command-Delete", keyCode: Key.delete, list: .hidden, command: true)
    ]

    /// Input: each press in `hidePresses`, Command with Delete, with Forward Delete or with the right arrow in
    /// Displayed. Expected: `.hide`. Why: all three keys are the hide keys of the Displayed list, and Command
    /// with no Option is what turns one of them into a hide of the item the row stands for.
    @Test(
        "Command with Delete, Forward Delete or the right arrow hides a Displayed item",
        arguments: FunctionsKeyRuleTests.hidePresses)
    func hideKeysHide(_ press: FunctionsKeyRuleTests.Press) {
        let command = FunctionsKeyRule.command(
            keyCode: press.keyCode, command: press.command, option: press.option, in: press.list)
        #expect(command == FunctionsKeyCommand.hide, "\(press)")
    }

    /// Input: Command-Option-Up in Displayed. Expected: `.moveUp`. Why: the tab moves the selected row up with
    /// Command and Option together, and no other combination of the two modifiers moves a row.
    @Test("Command-Option-Up moves a Displayed row up")
    func commandOptionUpMovesUp() {
        let command = FunctionsKeyRule.command(
            keyCode: Key.upArrow, command: true, option: true, in: .displayed)
        #expect(command == FunctionsKeyCommand.moveUp)
    }

    /// Input: Command-Option-Down in Displayed. Expected: `.moveDown`. Why: the tab moves the selected row down
    /// with Command and Option together, and the same two keys with the other arrow move the row the other way.
    @Test("Command-Option-Down moves a Displayed row down")
    func commandOptionDownMovesDown() {
        let command = FunctionsKeyRule.command(
            keyCode: Key.downArrow, command: true, option: true, in: .displayed)
        #expect(command == FunctionsKeyCommand.moveDown)
    }

    /// Input: each press in `plainDisplayedPresses`. Expected: no command. Why: the Displayed list acts on a key
    /// only with a modifier, so a plain Delete hides nothing and the plain arrows and Return are left to the table
    /// and to whatever the tab does with them, which is to select a row.
    @Test(
        "a plain Delete, the plain arrows and Return ask for nothing in Displayed",
        arguments: FunctionsKeyRuleTests.plainDisplayedPresses)
    func plainDisplayedPressesAskForNothing(_ press: FunctionsKeyRuleTests.Press) {
        let command = FunctionsKeyRule.command(
            keyCode: press.keyCode, command: press.command, option: press.option, in: press.list)
        #expect(command == nil, "\(press)")
    }

    /// Input: each press in `otherDisplayedPresses`. Expected: no command. Why: Command with the left arrow is
    /// no command of the tab, and Option with a hide key blocks the hide, so a press the rule does not name asks
    /// the tab for nothing whatever it carries.
    @Test(
        "Command with the left arrow or with Return, and Option with a hide key, ask for nothing",
        arguments: FunctionsKeyRuleTests.otherDisplayedPresses)
    func otherDisplayedPressesAskForNothing(_ press: FunctionsKeyRuleTests.Press) {
        let command = FunctionsKeyRule.command(
            keyCode: press.keyCode, command: press.command, option: press.option, in: press.list)
        #expect(command == nil, "\(press)")
    }

    /// Input: each press in `showPresses`, a bare Return and a bare keypad Enter in Hidden. Expected: `.show`.
    /// Why: both keys are the way the Hidden list places the entry it holds selected on the shown group, and
    /// neither takes a modifier.
    @Test(
        "Return and the keypad Enter place a Hidden entry on the shown group",
        arguments: FunctionsKeyRuleTests.showPresses)
    func showKeysShow(_ press: FunctionsKeyRuleTests.Press) {
        let command = FunctionsKeyRule.command(
            keyCode: press.keyCode, command: press.command, option: press.option, in: press.list)
        #expect(command == FunctionsKeyCommand.show, "\(press)")
    }

    /// Input: each press in `otherHiddenPresses`. Expected: no command. Why: the Hidden list reads one key only,
    /// a bare Return or keypad Enter, so a press that carries a modifier or another key asks for nothing, a
    /// Delete and the arrows included.
    @Test(
        "a modifier with Return, and any other key in Hidden, ask for nothing",
        arguments: FunctionsKeyRuleTests.otherHiddenPresses)
    func otherHiddenPressesAskForNothing(_ press: FunctionsKeyRuleTests.Press) {
        let command = FunctionsKeyRule.command(
            keyCode: press.keyCode, command: press.command, option: press.option, in: press.list)
        #expect(command == nil, "\(press)")
    }
}
