import CoreGraphics
import Testing

@testable import TouchbaraCore

/// The room the app badge takes from a drawn title on an app button. The badge and the gap beside it are one
/// `badgeRoom` in `BarButtonUnit.Spacing`, and it comes off the room a whole title and a cut title are drawn in.
/// The numbers are the bar's: a 10 point badge and a 4 point gap make a room of 14, and the side margin is 6.
@Suite("App button badge room in BarButtonUnit")
struct BarButtonUnitBadgeRoomTests {
    /// An ordinary button's spacing with the app badge's room of 14 points.
    private static let badged = BarButtonUnit.Spacing(gap: 4, margin: 6, keepsMargins: false, badgeRoom: 14)
    /// An ordinary button's spacing with no badge.
    private static let plain = BarButtonUnit.Spacing(gap: 4, margin: 6, keepsMargins: false)

    /// Input: a spacing made without a badge room, and a whole title of 86 points beside a 16 point icon in a
    /// 120 point button. Expected: the room is 0 and the title fits, as it always did. Why: every button without a
    /// badge keeps its layout, since the room defaults to nothing.
    @Test("without a badge room the spacing takes none")
    func defaultRoomIsNothing() {
        #expect(Self.plain.badgeRoom == 0)
        #expect(
            BarButtonUnit.titleFits(
                naturalTitleWidth: 86, iconWidth: 16, buttonWidth: 120, spacing: Self.plain))
    }

    /// Input: a 38 point button with no title drawn (a title of 0 points), a 16 point icon, and the badge room of 14
    /// points. Expected: the layout is the same as with no badge room, so the icon sits centred at 11 points and no
    /// title is drawn; an empty title fits. Why: a hidden title is not drawn, so the badge has no title to keep clear
    /// of and takes no room from anything.
    @Test("with the title hidden, the badge takes no room")
    func hiddenTitleIgnoresTheBadge() {
        let withBadge = BarButtonUnit.layout(
            naturalTitleWidth: 0, iconWidth: 16, buttonWidth: 38, spacing: Self.badged, cutWidth: { $0 })
        let withoutBadge = BarButtonUnit.layout(
            naturalTitleWidth: 0, iconWidth: 16, buttonWidth: 38, spacing: Self.plain, cutWidth: { $0 })
        #expect(withBadge == withoutBadge)
        #expect(withBadge.start == 11)
        #expect(withBadge.titleWidth == 0)
        #expect(
            BarButtonUnit.titleFits(
                naturalTitleWidth: 0, iconWidth: 16, buttonWidth: 38, spacing: Self.badged))
    }

    /// Input: an 80 point button with no icon, a title 40 points wide, and the badge room of 14 points. Expected: the
    /// title is drawn in a room of 66 points (80 less the 14 of badge room), a title of 66 points still fits, and one
    /// of 67 points does not. Why: a drawn title keeps clear of the badge, so the badge's width and the gap beside it
    /// come off the room a whole title is drawn in. The title never runs under the badge.
    @Test("a drawn title gives up the badge room")
    func drawnTitleGivesUpTheBadgeRoom() {
        let unit = BarButtonUnit.layout(
            naturalTitleWidth: 40, iconWidth: 0, buttonWidth: 80, spacing: Self.badged, cutWidth: { $0 })
        #expect(unit.titleWidth == 40)
        #expect(unit.titleRoom == 66)
        #expect(
            BarButtonUnit.titleFits(
                naturalTitleWidth: 66, iconWidth: 0, buttonWidth: 80, spacing: Self.badged))
        #expect(
            !BarButtonUnit.titleFits(
                naturalTitleWidth: 67, iconWidth: 0, buttonWidth: 80, spacing: Self.badged))
    }

    /// Input: an 80 point button with no icon and a title of 200 points, which must be cut, with the badge room of 14
    /// points. Expected: the cut title is drawn in a room of 54 points, which is 80 less both side margins (12) and the
    /// badge room (14), and it is drawn 54 points wide. Why: a cut title ends before the badge, so the cut is held to
    /// the room the badge leaves.
    @Test("a cut title is drawn in the room the badge leaves")
    func cutTitleStopsBeforeTheBadge() {
        let unit = BarButtonUnit.layout(
            naturalTitleWidth: 200, iconWidth: 0, buttonWidth: 80, spacing: Self.badged, cutWidth: { $0 })
        #expect(unit.titleRoom == 54)
        #expect(unit.titleWidth == 54)
    }

    /// Input: a 12 point button and a 14 point button, each with a title of 1 point and the badge room of 14 points.
    /// Expected: no title is drawn in either, the title room is 0 and never negative, and a 1 point title does not fit.
    /// Why: the badge room is wider than either button, and a negative room would break the drawing, so a narrow button
    /// keeps no room for its title.
    @Test("the room is never negative")
    func roomIsNeverNegative() {
        for width in [CGFloat(12), 14] {
            let unit = BarButtonUnit.layout(
                naturalTitleWidth: 1, iconWidth: 0, buttonWidth: width, spacing: Self.badged, cutWidth: { $0 }
            )
            #expect(unit.titleRoom == 0)
            #expect(unit.titleWidth == 0)
            #expect(
                !BarButtonUnit.titleFits(
                    naturalTitleWidth: 1, iconWidth: 0, buttonWidth: width, spacing: Self.badged))
        }
    }

    /// Input: a 120 point button with a 16 point icon, a whole title tested at 86 and at 87 points, and a cut title of
    /// 200 points, with the badge room of 14 points. Expected: a whole title fits in 86 points and not in 87, and a
    /// cut title is drawn in 74 points. Why: beside an icon the room a title has is less the icon and the gap, so the
    /// badge room comes off that room and not off the full button.
    @Test("beside an icon, the whole title room is the button less icon, gap and badge")
    func wholeTitleRoomBesideAnIcon() {
        #expect(
            BarButtonUnit.titleFits(
                naturalTitleWidth: 86, iconWidth: 16, buttonWidth: 120, spacing: Self.badged))
        #expect(
            !BarButtonUnit.titleFits(
                naturalTitleWidth: 87, iconWidth: 16, buttonWidth: 120, spacing: Self.badged))
        let cut = BarButtonUnit.layout(
            naturalTitleWidth: 200, iconWidth: 16, buttonWidth: 120, spacing: Self.badged, cutWidth: { $0 })
        #expect(cut.titleRoom == 74)
    }

    /// Input: the same 120 point button and 16 point icon, with a spacing that keeps both margins for a whole title
    /// (the group switch's look) and the badge room of 14 points. Expected: a whole title fits in 74 points and not
    /// in 75, which is 120 less the icon, the gap, both margins (12) and the badge room. Why: the badge room is taken
    /// from the whole-title room of every spacing, not only the ordinary one.
    @Test("a spacing that keeps its margins also gives up the badge room")
    func keptMarginsAlsoGiveUpTheBadgeRoom() {
        let kept = BarButtonUnit.Spacing(gap: 4, margin: 6, keepsMargins: true, badgeRoom: 14)
        #expect(
            BarButtonUnit.titleFits(naturalTitleWidth: 74, iconWidth: 16, buttonWidth: 120, spacing: kept))
        #expect(
            !BarButtonUnit.titleFits(naturalTitleWidth: 75, iconWidth: 16, buttonWidth: 120, spacing: kept))
    }

    /// Input: an 80 point button with no icon, a whole title 66 points wide (the room the badge leaves), and the badge
    /// room of 14 points. Expected: the title starts at 0 and ends at 66, the edge of that room, so it is centred in
    /// the room left of the badge. Why: a drawn title is centred there and not in the whole button, which would start
    /// it at 7 and run its last 6 points under the badge.
    @Test("a whole title is centred in the room the badge leaves")
    func wholeTitleIsCentredLeftOfTheBadge() {
        let unit = BarButtonUnit.layout(
            naturalTitleWidth: 66, iconWidth: 0, buttonWidth: 80, spacing: Self.badged, cutWidth: { $0 })
        #expect(unit.titleWidth == 66)
        #expect(unit.start == 0)
        #expect(unit.start + unit.titleWidth <= 80 - 14)
    }

    /// Input: a 100 point button with a 16 point icon and a whole title 66 points wide, with the badge room of 14
    /// points. Expected: the icon, the gap and the title make an 86 point unit that starts at 0 and ends at 86, the
    /// edge of the room left of the badge. Why: beside an icon the unit is centred in that room, so the title ends
    /// before the badge and not under it.
    @Test("a whole title beside an icon ends before the badge")
    func wholeTitleBesideAnIconEndsBeforeTheBadge() {
        let unit = BarButtonUnit.layout(
            naturalTitleWidth: 66, iconWidth: 16, buttonWidth: 100, spacing: Self.badged, cutWidth: { $0 })
        #expect(unit.titleWidth == 66)
        #expect(unit.start == 0)
        #expect(unit.start + unit.iconWidth + unit.gap + unit.titleWidth <= 100 - 14)
    }

    /// Input: an 80 point button with no icon and a title of 200 points, which is cut to the 54 points the badge
    /// leaves inside its 6 point margins, with the badge room of 14 points. Expected: the cut title starts at 6, its
    /// margin, and ends at 60, inside the 66 points left of the badge. Why: a cut keeps its margins in the room the
    /// badge leaves, so the cut is centred there as a whole title is.
    @Test("a cut title is centred in the room the badge leaves, keeping its margin")
    func cutTitleKeepsItsMarginLeftOfTheBadge() {
        let unit = BarButtonUnit.layout(
            naturalTitleWidth: 200, iconWidth: 0, buttonWidth: 80, spacing: Self.badged, cutWidth: { $0 })
        #expect(unit.titleWidth == 54)
        #expect(unit.start == 6)
        #expect(unit.start + unit.titleWidth <= 80 - 14)
    }
}
