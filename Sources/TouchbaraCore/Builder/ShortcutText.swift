/// The text a keyboard shortcut is known by: the modifier symbols in menu order, control,
/// option, shift and command, then the name of the key. A key the table does not name reads as "Key" and its
/// code, so no shortcut is blank. The recorder, the title of a Send Shortcut button and the Functions row all
/// read the text from here.
public enum ShortcutText {
    /// The symbol of each modifier, in the order the menus show them.
    private static let modifierSymbols: [(modifier: KeyModifier, symbol: String)] = [
        (.control, "\u{2303}"), (.option, "\u{2325}"), (.shift, "\u{21E7}"), (.command, "\u{2318}")
    ]

    /// The name of each key that has one, by key code on the ANSI layout.
    private static let keyNames: [UInt16: String] = Dictionary(
        uniqueKeysWithValues: ShortcutText.letterKeys + ShortcutText.digitKeys + ShortcutText.punctuationKeys
            + ShortcutText.namedKeys + ShortcutText.functionKeys + ShortcutText.arrowKeys)

    /// The text of a shortcut: its modifier symbols, then the key's name.
    public static func text(keyCode: UInt16, modifiers: Set<KeyModifier>) -> String {
        let symbols = modifierSymbols.filter { modifiers.contains($0.modifier) }.map(\.symbol).joined()
        return symbols + (keyNames[keyCode] ?? "Key \(keyCode)")
    }

    private static let letterKeys: [(UInt16, String)] = [
        (0, "A"), (11, "B"), (8, "C"), (2, "D"), (14, "E"), (3, "F"), (5, "G"), (4, "H"), (34, "I"),
        (38, "J"),
        (40, "K"), (37, "L"), (46, "M"), (45, "N"), (31, "O"), (35, "P"), (12, "Q"), (15, "R"), (1, "S"),
        (17, "T"),
        (32, "U"), (9, "V"), (13, "W"), (7, "X"), (16, "Y"), (6, "Z")
    ]

    private static let digitKeys: [(UInt16, String)] = [
        (29, "0"), (18, "1"), (19, "2"), (20, "3"), (21, "4"), (23, "5"), (22, "6"), (26, "7"), (28, "8"),
        (25, "9")
    ]

    private static let punctuationKeys: [(UInt16, String)] = [
        (24, "="), (27, "-"), (33, "["), (30, "]"), (39, "'"), (41, ";"), (42, "\\"), (43, ","), (44, "/"),
        (47, "."),
        (50, "`")
    ]

    private static let namedKeys: [(UInt16, String)] = [
        (36, "Return"), (48, "Tab"), (49, "Space"), (51, "Delete"), (53, "Esc"), (114, "Help"), (115, "Home"),
        (116, "Page Up"), (117, "Forward Delete"), (119, "End"), (121, "Page Down")
    ]

    private static let functionKeys: [(UInt16, String)] = [
        (122, "F1"), (120, "F2"), (99, "F3"), (118, "F4"), (96, "F5"), (97, "F6"), (98, "F7"), (100, "F8"),
        (101, "F9"), (109, "F10"), (103, "F11"), (111, "F12"), (105, "F13"), (107, "F14"), (113, "F15"),
        (106, "F16"), (64, "F17"), (79, "F18"), (80, "F19"), (90, "F20")
    ]

    private static let arrowKeys: [(UInt16, String)] = [
        (123, "\u{2190}"), (124, "\u{2192}"), (125, "\u{2193}"), (126, "\u{2191}")
    ]
}
