/// Which icon a button draws: the picture or app icon when the bar can draw it, else the symbol when
/// the system knows its name, else no icon. This is the one home of that rule. `BarItem` and `FunctionsRow`
/// ask it, so a missing picture falls back the same way on the bar and in the Settings lists.
public enum IconChoice: Equatable, Sendable {
    /// The picture or the app icon of the item.
    case image
    /// The SF Symbol of the item.
    case symbol
    /// No icon: the button shows its title alone, or nothing when the title is empty too.
    case noIcon

    /// The choice for four facts about an item. An image counts only when the bar can draw it, so a picture that is
    /// missing falls back to the symbol. A symbol counts only when the system knows its name.
    public static func choose(
        hasImage: Bool, imageDrawable: Bool, hasSymbol: Bool, symbolKnown: Bool
    ) -> IconChoice {
        if hasImage && imageDrawable {
            return .image
        }
        if hasSymbol && symbolKnown {
            return .symbol
        }
        return .noIcon
    }
}
