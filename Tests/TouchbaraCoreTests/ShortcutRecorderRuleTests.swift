import Testing

@testable import TouchbaraCore

/// The shortcut recorder's rule for one key press: which key and modifiers are recorded, when Esc cancels,
/// and that a modifier key alone records nothing. Key codes are the ANSI layout's, the ones `ShortcutText`
/// names: P is 35, Q is 12, W is 13, comma is 43, Esc is 53 and F5 is 96.
@Suite("Shortcut recorder rule")
struct ShortcutRecorderRuleTests {
    private static let keyP: UInt16 = 35
    private static let keyQ: UInt16 = 12
    private static let keyW: UInt16 = 13
    private static let keyComma: UInt16 = 43
    private static let keyEscape: UInt16 = 53
    private static let keyF5: UInt16 = 96

    /// Input: Shift and Command held with P. Expected: the shortcut P with both modifiers is recorded.
    /// Why: the field shows "⇧⌘P" and recording ends.
    @Test("Shift-Command-P is recorded as the shortcut")
    func shiftCommandPIsRecorded() {
        let answer = ShortcutRecorderRule.answer(keyCode: Self.keyP, modifiers: [.shift, .command])
        #expect(answer == .record(ButtonShortcut(keyCode: Self.keyP, modifiers: [.shift, .command])))
    }

    /// Input: Command-Q, Command-W and Command-comma. Expected: each is recorded with Command, and none is cancelled
    /// or ignored. Why: the keys the menus would perform are captured as the shortcut and nothing else.
    @Test("Command-Q, Command-W and Command-comma are recorded, not performed")
    func commandMenuKeysAreRecorded() {
        for keyCode in [Self.keyQ, Self.keyW, Self.keyComma] {
            let answer = ShortcutRecorderRule.answer(keyCode: keyCode, modifiers: [.command])
            #expect(answer == .record(ButtonShortcut(keyCode: keyCode, modifiers: [.command])))
        }
    }

    /// Input: Esc with no modifier held. Expected: cancel, so recording ends and the old value stays.
    /// Why: Esc while recording puts the old value back.
    @Test("Esc with no modifier cancels the recording")
    func plainEscapeCancels() {
        #expect(ShortcutRecorderRule.answer(keyCode: Self.keyEscape, modifiers: []) == .cancel)
    }

    /// Input: Option-Esc. Expected: recorded as a shortcut, not cancelled. Why: only Esc with no modifier cancels, so a
    /// shortcut that uses Esc with a modifier can still be recorded.
    @Test("Esc with a modifier is recorded rather than cancelling")
    func escapeWithModifierIsRecorded() {
        let answer = ShortcutRecorderRule.answer(keyCode: Self.keyEscape, modifiers: [.option])
        #expect(answer == .record(ButtonShortcut(keyCode: Self.keyEscape, modifiers: [.option])))
    }

    /// Input: each modifier key pressed by itself: Command, Shift, Caps Lock, Option, Control, Fn and the right-hand
    /// ones. Expected: ignored, so nothing is recorded and recording goes on. Why: a modifier alone is not a
    /// shortcut.
    @Test("a modifier key pressed alone is ignored and recording goes on")
    func modifierKeyAloneIsIgnored() {
        let modifierKeyCodes: [UInt16] = [54, 55, 56, 57, 58, 59, 60, 61, 62, 63]
        for keyCode in modifierKeyCodes {
            let answer = ShortcutRecorderRule.answer(keyCode: keyCode, modifiers: [.shift])
            #expect(answer == .ignore)
        }
    }

    /// Input: F5 with no modifier held. Expected: F5 is recorded with no modifiers. Why: a key
    /// with no modifier is a valid shortcut.
    @Test("a function key with no modifier is recorded")
    func plainFunctionKeyIsRecorded() {
        let answer = ShortcutRecorderRule.answer(keyCode: Self.keyF5, modifiers: [])
        #expect(answer == .record(ButtonShortcut(keyCode: Self.keyF5, modifiers: [])))
    }
}
