/// The words a bar button gives a hover and VoiceOver, decided in one place. Pure: the app says what each source of
/// words holds, and this answers with the words that apply, so the order is tested here and never written again in
/// a view.
public enum ButtonWords {
    /// The tooltip of a button, which the bar also sets as the button's accessible help. The first of these that has
    /// words is the tooltip:
    /// 1. the missing-target message of a button whose group the config no longer has,
    /// 2. the preset help of the button,
    /// 3. the hidden title, when the labels setting hides the title,
    /// 4. the full title, when the title is cut short on the bar.
    /// Empty words count as no words. The answer is nil when none of the four has words, so the hover stays off.
    public static func tooltip(
        missingMessage: String?, help: String?, hiddenTitle: String?, fullTitle: String, isTruncated: Bool
    ) -> String? {
        nonEmpty(missingMessage) ?? nonEmpty(help) ?? nonEmpty(hiddenTitle)
            ?? (isTruncated ? nonEmpty(fullTitle) : nil)
    }

    /// The accessible name of a button whose own title does not name it. The full action is the name of a preset
    /// button, so its help comes first; a button with no help is named by its hidden title, which the labels rule
    /// keeps. The answer is nil when neither has words, and the button's own title then names it. A missing-target
    /// message is never the name: it is only the help.
    public static func accessibleName(help: String?, hiddenTitle: String?) -> String? {
        nonEmpty(help) ?? nonEmpty(hiddenTitle)
    }

    /// The text itself when it has any characters, and nil for no text or an empty one.
    private static func nonEmpty(_ text: String?) -> String? {
        guard let text, !text.isEmpty else { return nil }
        return text
    }
}
