import CoreGraphics

/// What a bar button shows in the width it has: the symbol and the title, the symbol alone, the title alone,
/// or the title cut at its end. Pure, since it reads measured widths only and holds no state of its own.
///
/// The rule keeps the symbol until it must not and cuts a title only when the title alone is too wide, the
/// order the bar has always drawn.
public enum LabelFit: Equatable, Sendable {
    /// The symbol and the whole title side by side, which is what a button wide enough for both shows.
    case symbolAndTitle
    /// The symbol alone and nothing beside it, which is what an item with a symbol and no title is.
    case symbolOnly
    /// The whole title and no symbol, which is what a button too narrow for the two shows: the symbol goes
    /// before any title is cut.
    case titleOnly
    /// The title alone, cut at its end with an ellipsis, the last resort when the title alone is too wide.
    case truncatedTitle

    /// The case one label takes in the width it has, and the order in which the four cases are asked for.
    ///
    /// `titleWidth` is the title as measured, in points, 0 when the title is empty, and `hasSymbol` says
    /// whether the item draws a symbol beside it. `width` is the button width the label must fit into,
    /// `symbolWidth` the width the symbol takes, `gap` the space between symbol and title, and `margin` the
    /// space kept on each side, so a title drawn with a symbol has `width - 2 * margin` of room of its own,
    /// while a title with no symbol has the whole `width`.
    ///
    /// A title of no width leaves the symbol, or nothing; the symbol stays while title, symbol and gap fit
    /// the whole width; it goes while the title alone fits the room, the room the margins leave when a
    /// symbol is drawn and the whole width when there is none; and only then is the title cut. A width of
    /// 0 or less leaves a room of 0 or less, and never traps on it.
    /// For example, a 20 pt title, a 14 pt symbol and a 4 pt gap show both in 38 pt, and a 21 pt title in
    /// 38 pt drops the symbol, since 21 pt is within the 26 pt room, rather than cutting a title that fits.
    /// With no symbol at all, a 30 pt title shows whole in that same 38 pt, and only past the width is cut.
    public static func choose(
        titleWidth: CGFloat,
        hasSymbol: Bool,
        width: CGFloat,
        symbolWidth: CGFloat,
        gap: CGFloat,
        margin: CGFloat
    ) -> LabelFit {
        guard titleWidth > 0 else {
            return hasSymbol ? .symbolOnly : .titleOnly
        }
        // The symbol is kept by the formula the bar draws today: title, symbol and gap within the width.
        if hasSymbol, titleWidth + symbolWidth + gap <= width {
            return .symbolAndTitle
        }
        // The symbol goes before the title is cut, so a title in the room is never cut at its end. The room
        // is what the two margins leave when a symbol is drawn, and the whole width when there is no symbol.
        let room = hasSymbol ? width - 2 * margin : width
        if titleWidth <= room {
            return .titleOnly
        }
        return .truncatedTitle
    }
}
