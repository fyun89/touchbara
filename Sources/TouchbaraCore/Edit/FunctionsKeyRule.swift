/// The Mac virtual key codes the Functions key rule reads, the codes of HIToolbox Events.h. They live in one
/// place so that every key the rule acts on is named once, and so the view that reads a real key event needs
/// no number of its own.
private enum FunctionsKeyCode {
    /// Backspace, the key the Delete command uses on a keyboard with no forward Delete key.
    static let delete: UInt16 = 51
    /// Forward Delete, the Delete key of a full keyboard.
    static let forwardDelete: UInt16 = 117
    /// Return, which places the entry a Hidden row holds selected on the shown group.
    static let returnKey: UInt16 = 36
    /// The Enter key of the keypad, which places a Hidden entry as Return does.
    static let keypadEnter: UInt16 = 76
    /// The right arrow, which Command turns into a hide of the item a Displayed row stands for.
    static let rightArrow: UInt16 = 124
    /// The down arrow, which Command and Option turn into a move of a Displayed row down.
    static let downArrow: UInt16 = 125
    /// The up arrow, which Command and Option turn into a move of a Displayed row up.
    static let upArrow: UInt16 = 126
}

/// What a key press asks the Functions tab to do: take the item a Displayed row stands for out of the bar,
/// move a Displayed row, or place the entry a Hidden row holds on the shown group. The view reads the key
/// event and applies the command it is given, so the rule of a key lives here and the view holds none of it.
public enum FunctionsKeyCommand: Equatable, Sendable {
    /// Take the item the selected Displayed row stands for out of the bar.
    case hide
    /// Move the selected Displayed row one place up.
    case moveUp
    /// Move the selected Displayed row one place down.
    case moveDown
    /// Take the entry the selected Hidden row holds out of Hidden and place it on the shown group.
    case show
}

/// Which command a key press asks for in one of the two lists of the Functions tab. The view hands over the
/// Mac virtual key code and the two modifiers the rule reads, so the rule is tested without a key event and a
/// window, and a press the rule does not name asks for nothing, which leaves the plain arrows to the table,
/// which reads them itself to select a row.
public enum FunctionsKeyRule {
    /// The command `keyCode` asks for in `list`, or nil. `keyCode` is the Mac virtual key code of the pressed
    /// key and `command` and `option` say whether those two modifiers are down. In Displayed, Command with
    /// Delete, with Forward Delete or with the right arrow and no Option hides the item of the selected row,
    /// and Command and Option with an arrow moves that row; in Hidden, a bare Return or a bare keypad Enter
    /// places the entry the selected row holds. Anything else is nil.
    public static func command(
        keyCode: UInt16, command: Bool, option: Bool, in list: FunctionsDropList
    ) -> FunctionsKeyCommand? {
        switch list {
        case .displayed:
            return displayedCommand(keyCode: keyCode, command: command, option: option)
        case .hidden:
            return hiddenCommand(keyCode: keyCode, command: command, option: option)
        }
    }

    /// The command of a press in Displayed: nothing at all without Command, a hide on the three hide keys
    /// with Option up, and a row move on the two arrows with Option down. Any other press is left to the
    /// table.
    private static func displayedCommand(
        keyCode: UInt16, command: Bool, option: Bool
    ) -> FunctionsKeyCommand? {
        guard command else { return nil }
        return option ? arrowMove(keyCode) : hideKey(keyCode)
    }

    /// The command of a press in Hidden: a bare Return or a bare keypad Enter and nothing else, so a press
    /// that carries either modifier, and any other key with them or not, asks for nothing.
    private static func hiddenCommand(
        keyCode: UInt16, command: Bool, option: Bool
    ) -> FunctionsKeyCommand? {
        guard !command, !option else { return nil }
        switch keyCode {
        case FunctionsKeyCode.returnKey, FunctionsKeyCode.keypadEnter:
            return .show
        default:
            return nil
        }
    }

    /// The hide of the three keys Command acts on: Delete, Forward Delete and the right arrow. Every other
    /// key is nil, so Command with the left arrow or with Return asks for nothing.
    private static func hideKey(_ keyCode: UInt16) -> FunctionsKeyCommand? {
        switch keyCode {
        case FunctionsKeyCode.delete, FunctionsKeyCode.forwardDelete, FunctionsKeyCode.rightArrow:
            return .hide
        default:
            return nil
        }
    }

    /// The move an arrow asks for when Command and Option are both down: the up arrow moves the row up and
    /// the down arrow moves it down. Every other key is nil, so the plain arrows are left to the table.
    private static func arrowMove(_ keyCode: UInt16) -> FunctionsKeyCommand? {
        switch keyCode {
        case FunctionsKeyCode.upArrow:
            return .moveUp
        case FunctionsKeyCode.downArrow:
            return .moveDown
        default:
            return nil
        }
    }
}
