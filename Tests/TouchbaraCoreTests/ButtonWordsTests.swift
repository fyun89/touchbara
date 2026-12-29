import Testing

@testable import TouchbaraCore

/// The words a bar button gives a hover and VoiceOver: the tooltip, which the bar also sets as the accessible help,
/// and the accessible name of a button whose own title does not name it.
@Suite("The words of a bar button")
struct ButtonWordsTests {
    /// Input: a missing-target message, the preset help "Previous tab", a hidden title "Prev Tab" and a truncated
    /// full title, all four present. Expected: the message. Why: a button whose group is gone must say why it does
    /// nothing before any other words, so the message is the first source of the tooltip.
    @Test("the missing-target message is the tooltip before every other source")
    func missingMessageWinsTheTooltip() {
        let words = ButtonWords.tooltip(
            missingMessage: "That group is gone.", help: "Previous tab", hiddenTitle: "Prev Tab",
            fullTitle: "Previous tab with a long title", isTruncated: true)
        #expect(words == "That group is gone.")
    }

    /// Input: no message, the preset help "Previous tab", a hidden title "Prev Tab" and a truncated full title.
    /// Expected: "Previous tab". Why: with the labels off the hidden title names the icon, but the hover of a preset
    /// button says the full action, so the help comes before the hidden title.
    @Test("the preset help is the tooltip before the hidden title")
    func presetHelpWinsOverTheHiddenTitle() {
        let words = ButtonWords.tooltip(
            missingMessage: nil, help: "Previous tab", hiddenTitle: "Prev Tab", fullTitle: "Prev Tab",
            isTruncated: true)
        #expect(words == "Previous tab")
    }

    /// Input: no message, no help, a hidden title "Reset" and a title that is not truncated. Expected: "Reset".
    /// Why: a button with a symbol and labels off has no other words, so its hidden title is its tooltip.
    @Test("the hidden title is the tooltip when there is no message and no help")
    func hiddenTitleIsTheTooltipWithoutHelp() {
        let words = ButtonWords.tooltip(
            missingMessage: nil, help: nil, hiddenTitle: "Reset", fullTitle: "Reset", isTruncated: false)
        #expect(words == "Reset")
    }

    /// Input: no message, no help, no hidden title, and a title cut short on the bar, "Visual Studio Code Tools".
    /// Expected: the full title. Why: a cut title must still read in full somewhere, and the hover is where it reads.
    @Test("a truncated title is the tooltip when no other words are set")
    func truncatedTitleIsTheTooltipWhenNothingElseIsSet() {
        let words = ButtonWords.tooltip(
            missingMessage: nil, help: nil, hiddenTitle: nil, fullTitle: "Visual Studio Code Tools",
            isTruncated: true)
        #expect(words == "Visual Studio Code Tools")
    }

    /// Input: no message, no help, a hidden title "Reset", and a truncated full title "Reset Everything". Expected:
    /// "Reset". Why: the hidden title comes before the full title, so a button whose labels are off names itself by
    /// the words the labels hide and not by the title the bar would have cut.
    @Test("the hidden title is the tooltip before a truncated title")
    func hiddenTitleIsTheTooltipBeforeATruncatedTitle() {
        let words = ButtonWords.tooltip(
            missingMessage: nil, help: nil, hiddenTitle: "Reset", fullTitle: "Reset Everything",
            isTruncated: true)
        #expect(words == "Reset")
    }

    /// Input: no message, no help, no hidden title, and a title "Reload" that fits on the bar. Expected: nil.
    /// Why: a title that is shown whole needs no tooltip of its own, so the hover stays off.
    @Test("a title that fits gives no tooltip")
    func fittingTitleGivesNoTooltip() {
        let words = ButtonWords.tooltip(
            missingMessage: nil, help: nil, hiddenTitle: nil, fullTitle: "Reload", isTruncated: false)
        #expect(words == nil)
    }

    /// Input: an empty message, an empty help and an empty hidden title, with a truncated title "Reload". Expected:
    /// "Reload", and nil when the title is not truncated. Why: empty words are no words, so an empty source never
    /// hides a later one and never shows an empty hover.
    @Test("empty words count as no words")
    func emptyWordsCountAsNoWords() {
        let truncated = ButtonWords.tooltip(
            missingMessage: "", help: "", hiddenTitle: "", fullTitle: "Reload", isTruncated: true)
        let fitting = ButtonWords.tooltip(
            missingMessage: "", help: "", hiddenTitle: "", fullTitle: "Reload", isTruncated: false)
        #expect(truncated == "Reload")
        #expect(fitting == nil)
    }

    /// Input: no message, no help, no hidden title, and an empty full title that is truncated. Expected: nil.
    /// Why: a button with no title, such as one shown as a symbol alone with no help, has no words to show.
    @Test("an empty title gives no tooltip even when it is truncated")
    func emptyTitleGivesNoTooltip() {
        let words = ButtonWords.tooltip(
            missingMessage: nil, help: nil, hiddenTitle: nil, fullTitle: "", isTruncated: true)
        #expect(words == nil)
    }

    /// Input: the preset help "Previous tab" and a hidden title "Prev Tab". Expected: "Previous tab". Why: the full
    /// action is the name of a preset button, so VoiceOver hears the help, not the short title the icon hides.
    @Test("the preset help is the accessible name, also when a hidden title is there")
    func presetHelpIsTheAccessibleName() {
        let name = ButtonWords.accessibleName(help: "Previous tab", hiddenTitle: "Prev Tab")
        #expect(name == "Previous tab")
    }

    /// Input: no preset help and a hidden title "Reset". Expected: "Reset". Why: a button that has no preset help
    /// keeps its hidden title as its name, which is the labels rule for a button with a symbol.
    @Test("the hidden title is the accessible name of a button with no preset help")
    func hiddenTitleIsTheAccessibleNameWithoutHelp() {
        let name = ButtonWords.accessibleName(help: nil, hiddenTitle: "Reset")
        #expect(name == "Reset")
    }

    /// Input: no preset help and no hidden title, or both empty. Expected: nil. Why: with no words of its own the
    /// button keeps its own title as its name, so the bar sets no accessible name at all.
    @Test("no accessible name when neither source has words")
    func noAccessibleNameWithoutWords() {
        #expect(ButtonWords.accessibleName(help: nil, hiddenTitle: nil) == nil)
        #expect(ButtonWords.accessibleName(help: "", hiddenTitle: "") == nil)
    }
}
