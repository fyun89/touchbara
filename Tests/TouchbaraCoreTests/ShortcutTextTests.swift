import Testing

@testable import TouchbaraCore

/// The text a keyboard shortcut is known by: the modifier symbols in menu order, then the key. The sheet's
/// recorder, the title a shortcut button gets and the Functions row all read it from `ShortcutText`.
@Suite("Shortcut text")
struct ShortcutTextTests {
    /// Input: Shift and Command with P, given in the other order. Expected: "⇧⌘P". Why: the symbols come in
    /// menu order (⌃⌥⇧⌘) whatever order they were recorded in, and before the key.
    @Test("modifier symbols come in menu order before the key")
    func modifiersComeInMenuOrder() {
        #expect(ShortcutText.text(keyCode: 35, modifiers: [.command, .shift]) == "⇧⌘P")
        #expect(ShortcutText.text(keyCode: 40, modifiers: [.command, .option]) == "⌥⌘K")
        #expect(ShortcutText.text(keyCode: 0, modifiers: [.command, .shift, .option, .control]) == "⌃⌥⇧⌘A")
    }

    /// Input: F5 with no modifiers, Space with none, and Return with Command. Expected: "F5", "Space" and
    /// "⌘Return". Why: function keys and named keys read as words, and a modifier stands before a named key
    /// too.
    @Test("function keys and named keys read as words")
    func functionAndNamedKeysReadAsWords() {
        #expect(ShortcutText.text(keyCode: 96, modifiers: []) == "F5")
        #expect(ShortcutText.text(keyCode: 49, modifiers: []) == "Space")
        #expect(ShortcutText.text(keyCode: 36, modifiers: [.command]) == "⌘Return")
    }

    /// Input: each of the twelve function keys of the function-key group, with no modifiers. Expected: "F1"
    /// to "F12" in order. Why: the names come from the same key codes the built-in function keys press, so a
    /// key the bar shows and a key a builder button sends are named alike.
    @Test("every function key of the bar is named by its number")
    func builtInFunctionKeysAreNamed() {
        for (index, code) in PrebuiltGroups.functionKeyCodes.enumerated() {
            #expect(ShortcutText.text(keyCode: code, modifiers: []) == "F\(index + 1)")
        }
    }

    /// Input: Escape, Tab, Delete, Home, End, Page Up, Page Down and Forward Delete, with no modifiers.
    /// Expected: the words "Esc", "Tab", "Delete", "Home", "End", "Page Up", "Page Down" and "Forward
    /// Delete". Why: each named key reads as its name, so a shortcut is never a blank or a number for a key
    /// the keyboard has a name for.
    @Test("the navigation and editing keys read as their names")
    func navigationAndEditingKeysReadAsNames() {
        let expected: [(UInt16, String)] = [
            (53, "Esc"), (48, "Tab"), (51, "Delete"), (115, "Home"), (119, "End"), (116, "Page Up"),
            (121, "Page Down"), (117, "Forward Delete")
        ]
        for (code, name) in expected {
            #expect(ShortcutText.text(keyCode: code, modifiers: []) == name)
        }
    }

    /// Input: the four arrow keys, with Command and Option held on Left. Expected: "←", "→", "↓", "↑" for the
    /// bare arrows and "⌥⌘←" with the modifiers. Why: arrows read as the glyphs a macOS menu shows them with.
    @Test("arrow keys read as arrows")
    func arrowKeysReadAsArrows() {
        #expect(ShortcutText.text(keyCode: 123, modifiers: []) == "←")
        #expect(ShortcutText.text(keyCode: 124, modifiers: []) == "→")
        #expect(ShortcutText.text(keyCode: 125, modifiers: []) == "↓")
        #expect(ShortcutText.text(keyCode: 126, modifiers: []) == "↑")
        #expect(ShortcutText.text(keyCode: 123, modifiers: [.command, .option]) == "⌥⌘←")
    }

    /// Input: the comma, the minus sign and the slash, each with Command. Expected: "⌘,", "⌘-" and "⌘/". Why:
    /// the punctuation keys read as their own character, so Command-comma, which the recorder captures, is
    /// shown as it is typed on the keyboard.
    @Test("punctuation keys read as their character")
    func punctuationKeysReadAsTheirCharacter() {
        #expect(ShortcutText.text(keyCode: 43, modifiers: [.command]) == "⌘,")
        #expect(ShortcutText.text(keyCode: 27, modifiers: [.command]) == "⌘-")
        #expect(ShortcutText.text(keyCode: 44, modifiers: [.command]) == "⌘/")
    }

    /// Input: key code 200, which no name is known for, with Command. Expected: "⌘Key 200". Why: a key code
    /// the table does not name never breaks the text, and the number tells the user which key the file holds.
    @Test("a key code with no name reads as its number")
    func unknownKeyReadsAsItsNumber() {
        #expect(ShortcutText.text(keyCode: 200, modifiers: [.command]) == "⌘Key 200")
    }
}
