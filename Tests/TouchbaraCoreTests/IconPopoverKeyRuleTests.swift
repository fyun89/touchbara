import Testing

@testable import TouchbaraCore

/// Which key does what in the icon popover's grid: the four arrows move the mark, and Return, the keypad
/// Enter or Space chooses the marked icon. Escape closes the popover in the view, so the rule leaves it out,
/// as it leaves every other key. Key codes are the ANSI layout's.
@Suite("Icon popover keys")
struct IconPopoverKeyRuleTests {
    private static let keyLeftArrow: UInt16 = 123
    private static let keyRightArrow: UInt16 = 124
    private static let keyDownArrow: UInt16 = 125
    private static let keyUpArrow: UInt16 = 126
    private static let keyReturn: UInt16 = 36
    private static let keyKeypadEnter: UInt16 = 76
    private static let keySpace: UInt16 = 49
    private static let keyEscape: UInt16 = 53
    private static let keyP: UInt16 = 35

    /// Input: each of the four arrow keys. Expected: each moves the mark one step its own way. Why: the
    /// arrows move the mark over the grid.
    @Test("each arrow key moves the mark one step its own way")
    func arrowsMoveTheMark() {
        #expect(IconPopoverKeyRule.key(forKeyCode: Self.keyLeftArrow) == .move(.leftArrow))
        #expect(IconPopoverKeyRule.key(forKeyCode: Self.keyRightArrow) == .move(.rightArrow))
        #expect(IconPopoverKeyRule.key(forKeyCode: Self.keyDownArrow) == .move(.downArrow))
        #expect(IconPopoverKeyRule.key(forKeyCode: Self.keyUpArrow) == .move(.upArrow))
    }

    /// Input: Return, the keypad Enter and Space. Expected: each chooses the marked icon. Why: Return or
    /// Space chooses an icon and closes the popover.
    @Test("Return, the keypad Enter and Space choose the marked icon")
    func chooseKeys() {
        #expect(IconPopoverKeyRule.key(forKeyCode: Self.keyReturn) == .choose)
        #expect(IconPopoverKeyRule.key(forKeyCode: Self.keyKeypadEnter) == .choose)
        #expect(IconPopoverKeyRule.key(forKeyCode: Self.keySpace) == .choose)
    }

    /// Input: Escape and an ordinary letter. Expected: no grid command, so the key goes on. Why: Escape
    /// closes the popover unchanged in the view, and a letter types into the search field.
    @Test("Escape and an ordinary key are no grid command")
    func otherKeysMakeNoCommand() {
        #expect(IconPopoverKeyRule.key(forKeyCode: Self.keyEscape) == nil)
        #expect(IconPopoverKeyRule.key(forKeyCode: Self.keyP) == nil)
    }
}
