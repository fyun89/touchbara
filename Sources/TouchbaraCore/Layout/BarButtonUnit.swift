import CoreGraphics

/// Where a bar button's icon and its title sit: as one unit, centred in the button, with a gap between the two. It also
/// says how much of the title is drawn, since a title that does not fit is cut at its end.
///
/// Pure: the app measures the icon and the title and passes their widths in, and nothing here draws. A title that
/// fits is drawn whole. Beside an icon it fits when the title, the gap and the icon fit the button, and the side
/// margins shrink to what is left, so a pair that fits is never cut. A title that does not fit is cut to the room
/// the button leaves beside the icon, less both margins, so a cut keeps its margins and nothing is drawn outside the
/// button.
public struct BarButtonUnit: Equatable, Sendable {
    /// How the unit is spaced: the gap between the icon and the title, the margin kept on each side of a cut title,
    /// whether a whole title beside the icon keeps both margins too, and the room an app badge takes beside a title.
    public struct Spacing: Equatable, Sendable {
        /// The space between the icon and the title, `BarTheme.symbolGap`.
        public let gap: CGFloat
        /// The space kept on each side of a cut title, `BarTheme.buttonContentMargin`.
        public let margin: CGFloat
        /// Whether a whole title beside the icon also keeps both margins. The group switch does, as its look has always
        /// been. An ordinary button lets its margins shrink, so that a title which fits beside its icon is never cut.
        public let keepsMargins: Bool
        /// The room an app badge takes at the end of a drawn title: the badge's width and the gap beside it. A title
        /// that is drawn keeps clear of it, and an empty title does not. 0 for a button with no badge.
        public let badgeRoom: CGFloat

        public init(gap: CGFloat, margin: CGFloat, keepsMargins: Bool, badgeRoom: CGFloat = 0) {
            self.gap = gap
            self.margin = margin
            self.keepsMargins = keepsMargins
            self.badgeRoom = badgeRoom
        }
    }

    /// The width of the icon drawn, 0 when none is drawn.
    public let iconWidth: CGFloat
    /// The width of the title drawn: its own width when it is whole, the width of the cut title when it is cut, and 0
    /// when no title is drawn.
    public let titleWidth: CGFloat
    /// The width the title is drawn in: the room it has, which for a cut title is the room it is cut to, so that the
    /// cut ends with its ellipsis at the end of that room. 0 when no title is drawn.
    public let titleRoom: CGFloat
    /// The space between the icon and the title: the gap when both are drawn, and 0 otherwise.
    public let gap: CGFloat
    /// Where the unit starts, from the button's left edge, so that the room left of the unit and the room right of it
    /// are equal. The room is the whole button, except that a drawn title on an app button is centred in the room
    /// the app badge leaves. Never negative.
    public let start: CGFloat

    /// Whether a title is drawn whole in a button `buttonWidth` wide beside an icon `iconWidth` wide (0 for none). An
    /// empty title always fits.
    public static func titleFits(
        naturalTitleWidth: CGFloat, iconWidth: CGFloat, buttonWidth: CGFloat, spacing: Spacing
    ) -> Bool {
        let title = max(0, naturalTitleWidth)
        guard title > 0 else { return true }
        let icon = max(0, iconWidth)
        let beside = icon > 0 ? spacing.gap : 0
        return title <= Rooms(buttonWidth: buttonWidth, icon: icon, beside: beside, spacing: spacing).whole
    }

    /// The unit of a button `buttonWidth` wide, with a title `naturalTitleWidth` wide and an icon `iconWidth` wide
    /// (0 for none), spaced as `spacing` says. `cutWidth` measures the title cut to a room as it is drawn; its answer
    /// is held to that room, so a measure can never push the unit past it.
    public static func layout(
        naturalTitleWidth: CGFloat, iconWidth: CGFloat, buttonWidth: CGFloat, spacing: Spacing,
        cutWidth: (CGFloat) -> CGFloat
    ) -> BarButtonUnit {
        let icon = max(0, iconWidth)
        let title = max(0, naturalTitleWidth)
        let beside = icon > 0 && title > 0 ? spacing.gap : 0
        let rooms = Rooms(buttonWidth: buttonWidth, icon: icon, beside: beside, spacing: spacing)
        let (drawnTitle, titleRoom) = titleAsDrawn(title, rooms: rooms, cutWidth: cutWidth)
        let drawnGap = icon > 0 && drawnTitle > 0 ? spacing.gap : 0
        let drawn = icon + drawnGap + drawnTitle
        // A drawn title keeps clear of the app badge, so the unit is centred in the room the badge leaves.
        let centredWidth = drawnTitle > 0 ? buttonWidth - spacing.badgeRoom : buttonWidth
        return BarButtonUnit(
            iconWidth: icon, titleWidth: drawnTitle, titleRoom: titleRoom, gap: drawnGap,
            start: max(0, (centredWidth - drawn) / 2))
    }

    /// The room a title may take in a button: `whole` is the room a title drawn whole needs, and `cut` the room a cut
    /// title is drawn in. Both leave the icon and the gap beside it and the app badge's room, and the cut always keeps
    /// both margins.
    private struct Rooms {
        let whole: CGFloat
        let cut: CGFloat

        init(buttonWidth: CGFloat, icon: CGFloat, beside: CGFloat, spacing: Spacing) {
            let free = buttonWidth - icon - beside
            whole = free - (spacing.keepsMargins ? 2 * spacing.margin : 0) - spacing.badgeRoom
            cut = max(0, free - 2 * spacing.margin - spacing.badgeRoom)
        }
    }

    /// The title as drawn, and the room it is drawn in. A title that fits is whole, in the room it fits. Otherwise
    /// the title is cut: it is as wide as `cutWidth` measures it, held to the cut room, and drawn in that room.
    /// Nothing, and no room, for an empty title or a cut to nothing.
    private static func titleAsDrawn(
        _ title: CGFloat, rooms: Rooms, cutWidth: (CGFloat) -> CGFloat
    ) -> (width: CGFloat, room: CGFloat) {
        guard title > 0 else { return (0, 0) }
        if title <= rooms.whole {
            return (title, rooms.whole)
        }
        let width = min(max(0, cutWidth(rooms.cut)), rooms.cut)
        return (width, width > 0 ? rooms.cut : 0)
    }
}
