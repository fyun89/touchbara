import AppKit
import TouchbaraCore

/// The title and icon a button shows, the title the labels setting hides, and the words a button gives a hover and
/// VoiceOver. An item with neither an icon the bar can draw nor a title shows its id instead, so that it is never a
/// blank control.
///
/// With the labels off, a button that draws an icon shows the icon alone and its title comes back empty, which draws
/// the button as an icon only. A picture that cannot be drawn is no icon, so its title stays.
/// `hiddenTitle` gives the words such a title would have shown, so that the button still names itself for VoiceOver
/// and on a hover. No width follows this: an item keeps the width it has, whatever the labels say.
///
/// The tooltip and the accessible name are decided by `ButtonWords` and asked here, so no view writes the order of
/// the sources itself.
enum BarItemLabel {
    /// The title and icon image a button shows for `item`, with the labels on or off as `labelsOn` says. A title the
    /// labels setting hides comes back as the empty string, so the button shows its icon alone. A title that
    /// `keepsTitle` shows whatever the labels say.
    static func make(
        for item: BarItem, icon: ButtonIcon, labelsOn: Bool = true, keepsTitle: Bool = false
    ) -> (title: String, image: NSImage?) {
        let shown = BarItemText.shownTitle(for: item, hasSymbol: icon.hasIcon)
        let title = hidesTitle(icon: icon, labelsOn: labelsOn, keepsTitle: keepsTitle) ? "" : shown
        return (title, icon.image)
    }

    /// The words of a button's hidden title: the item's own title, or its id when the title is empty, the text `make`
    /// shows for it. Nil when nothing is hidden, so a caller sets no accessibility label and no tooltip of its own.
    static func hiddenTitle(
        for item: BarItem, icon: ButtonIcon, labelsOn: Bool, keepsTitle: Bool = false
    ) -> String? {
        guard hidesTitle(icon: icon, labelsOn: labelsOn, keepsTitle: keepsTitle) else { return nil }
        return BarItemText.words(for: item)
    }

    /// The tooltip of a button, which the bar also sets as its accessible help: `ButtonWords.tooltip`, asked with the
    /// words of `item`. `missingMessage` is the message of a button whose target group is gone, and `help` the words of
    /// the item. `isTruncated` says whether the bar cuts the title short, and a caller that does not measure it passes
    /// false. The full text of a cut title is the item's words, so an item with no title offers its id in full.
    static func tooltip(
        for item: BarItem, icon: ButtonIcon, labelsOn: Bool, keepsTitle: Bool = false,
        missingMessage: String?,
        help: String?, isTruncated: Bool = false
    ) -> String? {
        ButtonWords.tooltip(
            missingMessage: missingMessage, help: help,
            hiddenTitle: hiddenTitle(for: item, icon: icon, labelsOn: labelsOn, keepsTitle: keepsTitle),
            fullTitle: BarItemText.words(for: item), isTruncated: isTruncated)
    }

    /// The accessible name of a button, when the button's own title does not name it: `ButtonWords.accessibleName`,
    /// asked with the words of `item`. Nil when the button's own title is its name.
    static func accessibleName(
        for item: BarItem, icon: ButtonIcon, labelsOn: Bool, keepsTitle: Bool = false, help: String?
    ) -> String? {
        ButtonWords.accessibleName(
            help: help,
            hiddenTitle: hiddenTitle(for: item, icon: icon, labelsOn: labelsOn, keepsTitle: keepsTitle))
    }

    /// Whether the labels rule hides the title of a button that draws `icon`: the labels off and an icon
    /// drawn, and never a title that `keepsTitle`. The rule is `AppearanceRules.showsTitle`, asked with the
    /// has-icon fact.
    private static func hidesTitle(icon: ButtonIcon, labelsOn: Bool, keepsTitle: Bool) -> Bool {
        guard !keepsTitle else { return false }
        return !AppearanceRules.showsTitle(symbolKnown: icon.hasIcon, labelsOn: labelsOn)
    }
}
