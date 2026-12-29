import Testing

@testable import TouchbaraCore

/// Which key the Icon row answers with while it has focus. Space and the Up and Down arrows open the icon
/// popover, as they open a pop-up. Return and the keypad Enter press Add or OK while it is enabled, and do
/// nothing while it is disabled. Every other key keeps its usual meaning. Key codes are the ANSI layout's.
@Suite("Icon row keys")
struct IconRowKeyActionTests {
    private static let keyLeftArrow: UInt16 = 123
    private static let keyRightArrow: UInt16 = 124
    private static let keyDownArrow: UInt16 = 125
    private static let keyUpArrow: UInt16 = 126
    private static let keyReturn: UInt16 = 36
    private static let keyKeypadEnter: UInt16 = 76
    private static let keySpace: UInt16 = 49
    private static let keyEscape: UInt16 = 53
    private static let keyP: UInt16 = 35

    /// The action of the Icon row for `keyCode`, while Add or OK is enabled when `enabled` is true.
    private static func action(for keyCode: UInt16, enabled: Bool) -> IconRowKeyAction {
        IconPopoverKeyRule.iconRowAction(forKeyCode: keyCode, confirmIsEnabled: enabled)
    }

    /// Input: Space and the Up and Down arrows on the Icon row, with Add or OK enabled and disabled.
    /// Expected: each opens the icon popover in both states. Why: the row opens the popover as a pop-up opens
    /// its menu, and whether Add or OK is enabled does not change that.
    @Test("Space and the Up and Down arrows open the icon popover, enabled or not")
    func openingKeys() {
        for enabled in [true, false] {
            #expect(Self.action(for: Self.keySpace, enabled: enabled) == .openPopover)
            #expect(Self.action(for: Self.keyUpArrow, enabled: enabled) == .openPopover)
            #expect(Self.action(for: Self.keyDownArrow, enabled: enabled) == .openPopover)
        }
    }

    /// Input: Return and the keypad Enter on the Icon row while Add or OK is enabled. Expected: the row
    /// presses Add or OK and does not open the popover. Why: Return on the row goes to Add or OK while it is
    /// enabled. The row answers the key itself, because the window's default button key equivalent may not
    /// take Return while the row has focus.
    @Test("Return and the keypad Enter press Add or OK on the Icon row while it is enabled")
    func returnPressesEnabledConfirm() {
        #expect(Self.action(for: Self.keyReturn, enabled: true) == .confirm)
        #expect(Self.action(for: Self.keyKeypadEnter, enabled: true) == .confirm)
    }

    /// Input: Return and the keypad Enter on the Icon row while Add or OK is disabled. Expected: the row does
    /// nothing with them, so it neither presses Add or OK nor opens the popover. Why: a disabled Add or OK
    /// must not run, and a Return that opened the popover would take a key given to Add or OK.
    @Test("Return and the keypad Enter do nothing on the Icon row while Add or OK is disabled")
    func returnDoesNothingWhileDisabled() {
        #expect(Self.action(for: Self.keyReturn, enabled: false) == .nothing)
        #expect(Self.action(for: Self.keyKeypadEnter, enabled: false) == .nothing)
    }

    /// Input: the Left and Right arrows, Escape and an ordinary letter on the Icon row, with Add or OK enabled and
    /// disabled. Expected: each keeps its usual meaning in both states, so the row does not take it. Why: the row
    /// answers only the keys that open a pop-up and the keys of Add or OK, and every other key goes on as it does on
    /// any control.
    @Test("the other keys keep their usual meaning on the Icon row")
    func otherKeysKeepTheirMeaning() {
        for enabled in [true, false] {
            #expect(Self.action(for: Self.keyLeftArrow, enabled: enabled) == .usualMeaning)
            #expect(Self.action(for: Self.keyRightArrow, enabled: enabled) == .usualMeaning)
            #expect(Self.action(for: Self.keyEscape, enabled: enabled) == .usualMeaning)
            #expect(Self.action(for: Self.keyP, enabled: enabled) == .usualMeaning)
        }
    }
}
