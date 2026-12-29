/// The rule one `typeText` text has to pass. The decoder and the poster both ask this rule, so a text
/// the app reads and a text a press types are judged the same way.
extension BarAction {
    /// The most characters one typeText action may type.
    public static let typeTextLimit = 200

    /// The block macOS keeps for its own function keys, U+F700 to U+F8FF. Such a scalar presses a key of
    /// its own instead of arriving as typed text: U+F728 is the forward delete key, so 200 of them would
    /// delete characters in the app in front.
    private static let functionKeyBlock: ClosedRange<UInt32> = 0xF700...0xF8FF

    /// Why `text` cannot be typed, in one short plain sentence, or nil when it can be typed. The text
    /// itself is never shown, because a refused text may be long.
    public static func typeTextProblem(_ text: String) -> String? {
        if text.isEmpty {
            return "the text to type is empty"
        }
        if text.count > typeTextLimit {
            return "the text to type is too long, it holds at most \(typeTextLimit) characters"
        }
        if hasUntypableCharacter(in: text) {
            return "the text to type holds a control character, a function-key code or a line break, "
                + "which cannot be typed"
        }
        return nil
    }

    /// True when `text` holds a character that presses a key of its own or ends a line, instead of arriving
    /// as typed text: a control character, a code of the function-key block or a line break.
    private static func hasUntypableCharacter(in text: String) -> Bool {
        text.unicodeScalars.contains { scalar in
            if functionKeyBlock.contains(scalar.value) {
                return true
            }
            let category = scalar.properties.generalCategory
            return category == .control || category == .lineSeparator || category == .paragraphSeparator
        }
    }
}
