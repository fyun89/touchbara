import Testing

@testable import TouchbaraCore

/// The start rule of the shortcut recorder for a focused, idle field: Space with no modifier starts a
/// recording. Return and the keypad Enter do not, so Return stays with the default button (Add or OK) while
/// the field has focus. Key codes are the ANSI layout's: Return is 36, Space is 49, the keypad Enter is 76
/// and P is 35.
@Suite("Shortcut recorder start key")
struct ShortcutRecorderStartTests {
    private static let keyReturn: UInt16 = 36
    private static let keySpace: UInt16 = 49
    private static let keyKeypadEnter: UInt16 = 76
    private static let keyP: UInt16 = 35

    /// Input: Space with no modifier held. Expected: the press starts a recording. Why: a focused field
    /// starts recording on Space.
    @Test("Space with no modifier starts a recording")
    func plainSpaceStartsRecording() {
        #expect(ShortcutRecorderRule.startsRecording(keyCode: Self.keySpace, modifiers: []))
    }

    /// Input: Return with no modifier held. Expected: no recording starts. Why: Add or OK is the default
    /// button on Return, so while the field has focus Return must reach that button and not start a
    /// recording.
    @Test("Return does not start a recording, so Add or OK keeps it")
    func plainReturnDoesNotStartRecording() {
        #expect(!ShortcutRecorderRule.startsRecording(keyCode: Self.keyReturn, modifiers: []))
    }

    /// Input: the keypad Enter with no modifier held. Expected: no recording starts. Why: the keypad Enter is the same
    /// default action as Return, so it does not start a recording either.
    @Test("the keypad Enter does not start a recording")
    func plainKeypadEnterDoesNotStartRecording() {
        #expect(!ShortcutRecorderRule.startsRecording(keyCode: Self.keyKeypadEnter, modifiers: []))
    }

    /// Input: Space, Return and the keypad Enter, each held with Command, with Shift, and with Command and
    /// Shift. Expected: none starts a recording. Why: Space alone is the start key, so a press with a
    /// modifier is not a start.
    @Test("a modified Space, Return or keypad Enter does not start a recording")
    func modifiedKeysDoNotStartRecording() {
        let keyCodes: [UInt16] = [Self.keySpace, Self.keyReturn, Self.keyKeypadEnter]
        let modifierSets: [Set<KeyModifier>] = [[.command], [.shift], [.command, .shift]]
        for keyCode in keyCodes {
            for modifiers in modifierSets {
                #expect(!ShortcutRecorderRule.startsRecording(keyCode: keyCode, modifiers: modifiers))
            }
        }
    }

    /// Input: P with no modifier held. Expected: no recording starts, so the press is left to the window as
    /// before. Why: Space is the one key that starts a recording from the focused field.
    @Test("an ordinary key does not start a recording")
    func ordinaryKeyDoesNotStartRecording() {
        #expect(!ShortcutRecorderRule.startsRecording(keyCode: Self.keyP, modifiers: []))
    }
}
