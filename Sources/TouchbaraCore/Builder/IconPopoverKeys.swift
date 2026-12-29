/// What a key does in the icon popover's grid: move the mark one step, or choose the marked icon.
public enum IconPopoverKey: Equatable, Sendable {
    case move(IconGridStep)
    case choose
}

/// Which key does what in the icon popover's grid: the four arrows move the mark, and Return, the keypad
/// Enter or Space chooses the marked icon. Every other key is no grid command, and Escape closes the
/// popover in the view. Key codes are the ANSI layout's, from HIToolbox.
public enum IconPopoverKeyRule {
    private static let returnKey: UInt16 = 36
    private static let keypadEnterKey: UInt16 = 76
    private static let spaceKey: UInt16 = 49
    private static let leftArrowKey: UInt16 = 123
    private static let rightArrowKey: UInt16 = 124
    private static let downArrowKey: UInt16 = 125
    private static let upArrowKey: UInt16 = 126

    /// The key the key code `keyCode` makes in the grid, or nil when the grid does not use that key.
    public static func key(forKeyCode keyCode: UInt16) -> IconPopoverKey? {
        switch keyCode {
        case leftArrowKey:
            return .move(.leftArrow)
        case rightArrowKey:
            return .move(.rightArrow)
        case downArrowKey:
            return .move(.downArrow)
        case upArrowKey:
            return .move(.upArrow)
        case returnKey, keypadEnterKey, spaceKey:
            return .choose
        default:
            return nil
        }
    }

    /// What the Icon row does with the key code `keyCode`, given whether Add or OK is enabled
    /// (`confirmIsEnabled`). Space and the Up and Down arrows open the icon popover. Return and the keypad
    /// Enter press Add or OK while it is enabled, and do nothing while it is not, so the row never opens on
    /// them. The row answers them itself and does not rely on the window's default button key equivalent.
    public static func iconRowAction(forKeyCode keyCode: UInt16, confirmIsEnabled: Bool) -> IconRowKeyAction {
        switch keyCode {
        case spaceKey, upArrowKey, downArrowKey:
            return .openPopover
        case returnKey, keypadEnterKey:
            return confirmIsEnabled ? .confirm : .nothing
        default:
            return .usualMeaning
        }
    }
}

/// What the Icon row does with a key while it has focus. The keys that open a pop-up open the icon popover,
/// Return and the keypad Enter press Add or OK while it is enabled, and every other key keeps its usual
/// meaning.
public enum IconRowKeyAction: Equatable, Sendable {
    /// The key opens the icon popover.
    case openPopover
    /// The key presses the sheet's Add or OK, which is enabled.
    case confirm
    /// The key is taken and does nothing: Return or the keypad Enter while Add or OK is disabled.
    case nothing
    /// The key keeps its usual meaning on a control.
    case usualMeaning
}
