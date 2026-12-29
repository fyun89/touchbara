import CoreGraphics
import Testing

@testable import TouchbaraCore

/// Where a bar button's icon and its title sit, and how much of the title is drawn. The rule is pure: the app
/// measures the icon and the title and passes their widths in. These tests use the numbers the bar draws with, a
/// 4 pt gap between the icon and the title and a 6 pt margin on each side (`BarTheme.symbolGap` and
/// `buttonContentMargin`), so every case names only what varies. The rule: a title that fits is drawn whole, a
/// title that does not fit is cut with an ellipsis at its end, and nothing is drawn outside the button.
@Suite("Where a bar button's icon and title sit, and how much of the title is drawn")
struct BarButtonUnitTests {
    /// The spacing of an ordinary button: a 4 pt gap, a 6 pt margin, and margins that shrink for a whole title.
    private static let ordinary = BarButtonUnit.Spacing(gap: 4, margin: 6, keepsMargins: false)
    /// The spacing of the group switch: the same numbers, with the margins kept beside the icon.
    private static let switchButton = BarButtonUnit.Spacing(gap: 4, margin: 6, keepsMargins: true)

    /// The unit of a button `width` wide, with a title `title` wide and an icon `icon` wide, laid out with `spacing`.
    /// A cut title is as wide as the room it is cut to, so the answer shows the room the title takes.
    private func unit(
        title: CGFloat, icon: CGFloat, width: CGFloat, spacing: BarButtonUnit.Spacing = Self.ordinary
    ) -> BarButtonUnit {
        BarButtonUnit.layout(
            naturalTitleWidth: title, iconWidth: icon, buttonWidth: width, spacing: spacing, cutWidth: { $0 })
    }

    @Test("an icon and a title that fit the button together are drawn whole, margins shrinking")
    func iconAndTitleThatFitTogetherAreWhole() {
        // Input: a 20 pt title beside a 14 pt icon in a 38 pt button, the narrowest button (20 + 4 + 14),
        // and a 30 pt title beside the same icon in a 52 pt button, where 6 pt margins would not fit the pair.
        // Expected: the title whole in both, the gap 4 pt, and the unit centred: it starts at 0 in the first
        // button and at 2 in the second. Why: LabelFit keeps the icon when both fit, so the title must show
        // whole even when the margins cannot be kept.
        let narrow = unit(title: 20, icon: 14, width: 38)
        #expect(narrow.titleWidth == 20)
        #expect(narrow.gap == 4)
        #expect(narrow.start == 0)
        #expect(narrow.titleRoom == 20)
        let wide = unit(title: 30, icon: 14, width: 52)
        #expect(wide.titleWidth == 30)
        #expect(wide.start == 2)
        #expect(wide.titleRoom == 34)
    }

    @Test("a title one point too wide for the room beside the icon is cut, keeping both margins")
    func aTitleOneRoomPointTooWideIsCutWithTheMarginsKept() {
        // Input: a 35 pt title beside a 14 pt icon in a 52 pt button. The room beside the icon is 34 pt
        // (52 - 14 - 4), so the title is 1 pt too wide. The room a cut title keeps is 22 pt (34 - 12), and the
        // cut is as wide as that room. Expected: the title drawn 22 pt wide, the unit 40 pt wide and starting at
        // 6, so the margins hold on both sides. Why: a title that does not fit is cut, and a cut keeps the
        // margins the button has always had.
        let cut = unit(title: 35, icon: 14, width: 52)
        #expect(cut.titleWidth == 22)
        #expect(cut.start == 6)
        #expect(cut.titleRoom == 22)
    }

    @Test("a title with no icon is whole up to the full width, and cut past it with margins kept")
    func aTitleWithNoIconIsWholeUpToTheFullWidth() {
        // Input: a 38 pt title in a 38 pt button, then a 39 pt title in the same button, with no icon.
        // Expected: the 38 pt title whole, with no gap, starting at 0; the 39 pt title cut to 26 pt (38 - 12)
        // and starting at 6. Why: with no icon the title may use the whole width (LabelFit's room when there is
        // no symbol), and only a title past the whole width is cut, with the margins kept.
        let whole = unit(title: 38, icon: 0, width: 38)
        #expect(whole.titleWidth == 38)
        #expect(whole.gap == 0)
        #expect(whole.start == 0)
        #expect(whole.titleRoom == 38)
        let cut = unit(title: 39, icon: 0, width: 38)
        #expect(cut.titleWidth == 26)
        #expect(cut.start == 6)
        #expect(cut.titleRoom == 26)
    }

    @Test("an icon with no title is centred on its own, with no gap")
    func anIconWithNoTitleIsCentred() {
        // Input: an empty title with a 14 pt icon in a 38 pt button (the pin), and no title and no icon in a
        // 60 pt button. Expected: the icon starts at 12, the middle of the 38 pt button less the icon's 14 pt,
        // with no gap; the empty button has nothing to draw, so its unit is 0 wide and starts at 30. Why: the
        // pin and the icon-only buttons sit where the stock cell put them, in the middle.
        let pin = unit(title: 0, icon: 14, width: 38)
        #expect(pin.iconWidth == 14)
        #expect(pin.titleWidth == 0)
        #expect(pin.gap == 0)
        #expect(pin.start == 12)
        #expect(pin.titleRoom == 0)
        let empty = unit(title: 0, icon: 0, width: 60)
        #expect(empty.start == 30)
    }

    @Test("a missing or negative width draws nothing past the button and never traps")
    func aMissingOrNegativeWidthDrawsNothingAndNeverTraps() {
        // Input: a 20 pt title with no icon in buttons 0, 12 and -20 pt wide; the same title beside a 14 pt
        // icon in a 12 pt button; a negative title (-5 pt) beside a 14 pt icon; and a negative icon (-3 pt)
        // beside a 20 pt title. Expected: the title is 0 pt wide in each of the first three cases, and with nothing
        // drawn the unit starts in the middle of the button: at 6 in the 12 pt one, and at 0 where there is no width
        // to centre in; beside the icon in the 12 pt button the title is 0 pt, with no gap, and the icon starts at 0;
        // a negative title counts as no title, and a negative icon as no icon. Why: a hand-edited or shrinking width
        // can leave no room at all, and the rule must give a unit the bar can draw, never a negative room.
        let widths: [CGFloat] = [0, 12, -20]
        for width in widths {
            let plain = unit(title: 20, icon: 0, width: width)
            #expect(plain.titleWidth == 0)
            #expect(plain.start == max(0, width / 2))
        }
        let beside = unit(title: 20, icon: 14, width: 12)
        #expect(beside.titleWidth == 0)
        #expect(beside.gap == 0)
        #expect(beside.start == 0)
        #expect(beside.titleRoom == 0)
        #expect(unit(title: -5, icon: 14, width: 38) == unit(title: 0, icon: 14, width: 38))
        #expect(unit(title: 20, icon: -3, width: 38) == unit(title: 20, icon: 0, width: 38))
    }

    @Test("the group switch keeps its margins beside its icon, so a name in that band is still cut")
    func theGroupSwitchKeepsItsMarginsBesideItsIcon() {
        // Input: a 125 pt name beside a 14 pt icon in the 148 pt group switch with the margins kept, a 118 pt
        // name in the same switch, and the 125 pt name in an ordinary button of the same width.
        // Expected: with the margins kept the room beside the icon is 118 pt (148 - 14 - 4 - 12), so the 125 pt
        // name is cut to 118 pt and the 118 pt name is whole; for the ordinary button the 125 pt name is whole,
        // since it fits the 130 pt room beside the icon. Why: the switch's look is fixed, and its name is cut at
        // the margins as it always has been; only the ordinary buttons let a name use the margins when it fits.
        let kept = unit(title: 125, icon: 14, width: 148, spacing: Self.switchButton)
        #expect(kept.titleWidth == 118)
        #expect(kept.start == 6)
        #expect(kept.titleRoom == 118)
        let exact = unit(title: 118, icon: 14, width: 148, spacing: Self.switchButton)
        #expect(exact.titleWidth == 118)
        let ordinary = unit(title: 125, icon: 14, width: 148)
        #expect(ordinary.titleWidth == 125)
    }

    @Test("the cut width is asked for the room the title is cut to, and a wider answer is held to it")
    func theCutWidthIsAskedForTheRoomAndHeldToIt() {
        // Input: a 200 pt title beside a 14 pt icon in the 148 pt group switch with the margins kept, so the
        // room is 118 pt. The measuring closure is asked once: it answers 500 pt in the first layout and -4 pt
        // in the second. Expected: the closure is asked for 118 pt; a 500 pt answer draws the title 118 pt wide;
        // a negative answer draws it 0 pt wide, with no room and no gap beside the icon. Why: the measured width of
        // a cut title must never push the unit past its room, and a negative measure must not trap.
        var asked: [CGFloat] = []
        let wide = BarButtonUnit.layout(
            naturalTitleWidth: 200, iconWidth: 14, buttonWidth: 148, spacing: Self.switchButton,
            cutWidth: { room in
                asked.append(room)
                return 500
            })
        #expect(asked == [118])
        #expect(wide.titleWidth == 118)
        let negative = BarButtonUnit.layout(
            naturalTitleWidth: 200, iconWidth: 14, buttonWidth: 148, spacing: Self.switchButton,
            cutWidth: { _ in -4 })
        #expect(negative.titleWidth == 0)
        #expect(negative.titleRoom == 0)
        #expect(negative.gap == 0)
    }

    @Test("titleFits holds the margin rule: an ordinary name needs no margins, the group switch's does")
    func titleFitsHoldsTheMarginRule() {
        // Input: a 30 pt name beside a 14 pt icon in a 52 pt button (30 + 4 + 14 = 48 fits, and 48 + 12 does
        // not), with and without the margins kept; and an empty name in a 0 pt button, which always fits.
        // Expected: the name fits without the margins and does not fit with them; the empty name fits. Why: the
        // app asks this to decide whether a title is cut, so a name that fits its button must not be called cut.
        let plain = BarButtonUnit.titleFits(
            naturalTitleWidth: 30, iconWidth: 14, buttonWidth: 52, spacing: Self.ordinary)
        #expect(plain)
        let kept = BarButtonUnit.titleFits(
            naturalTitleWidth: 30, iconWidth: 14, buttonWidth: 52, spacing: Self.switchButton)
        #expect(!kept)
        let empty = BarButtonUnit.titleFits(
            naturalTitleWidth: 0, iconWidth: 14, buttonWidth: 0, spacing: Self.switchButton)
        #expect(empty)
    }

    @Test("every unit sits inside its button and is centred, for every title, icon, width and margin rule")
    func everyUnitSitsInsideItsButtonAndIsCentred() {
        // Input: titles from 0 to 260 pt in steps of 3 pt, icons of 0, 14, 16 and 20 pt, buttons 38, 60, 104,
        // 126, 148 and 214 pt wide, ordinary and group switch spacing. A cut title measures 90% of the room it is
        // asked for. Expected: every unit starts at or after 0 and ends at or before the button's width; a unit
        // no wider than the button is centred in it, so the room left and right of it is equal. Why: this is
        // the acceptance rule in one place: nothing is drawn outside the button, and the icon and the title sit
        // in its middle.
        let widths: [CGFloat] = [38, 60, 104, 126, 148, 214]
        let icons: [CGFloat] = [0, 14, 16, 20]
        let spacings = [Self.ordinary, Self.switchButton]
        for width in widths {
            for icon in icons {
                for spacing in spacings {
                    for title in stride(from: CGFloat(0), through: 260, by: 3) {
                        let result = BarButtonUnit.layout(
                            naturalTitleWidth: title, iconWidth: icon, buttonWidth: width, spacing: spacing,
                            cutWidth: { $0 * 0.9 })
                        let drawn = result.iconWidth + result.gap + result.titleWidth
                        #expect(result.start >= 0)
                        #expect(result.titleWidth <= result.titleRoom + 1e-9)
                        #expect(result.start + drawn <= width + 1e-9)
                        if drawn <= width {
                            #expect(abs(2 * result.start + drawn - width) < 1e-9)
                        }
                    }
                }
            }
        }
    }

    @Test("titleFits says a title is whole exactly when the layout draws it whole")
    func titleFitsAgreesWithTheLayout() {
        // Input: the same kind of grid as the test above, with titles from 1 to 200 pt in steps of 5 pt, in
        // buttons 38, 60 and 148 pt wide, with an icon of 0 or 14 pt, ordinary and group switch spacing.
        // Expected: for every title, titleFits is true exactly when the layout draws the whole title. The app
        // asks titleFits to decide the tooltip (a cut title shows its full name there), so the two must agree.
        let widths: [CGFloat] = [38, 60, 148]
        let icons: [CGFloat] = [0, 14]
        let spacings = [Self.ordinary, Self.switchButton]
        for width in widths {
            for icon in icons {
                for spacing in spacings {
                    for title in stride(from: CGFloat(1), through: 200, by: 5) {
                        let laid = BarButtonUnit.layout(
                            naturalTitleWidth: title, iconWidth: icon, buttonWidth: width, spacing: spacing,
                            cutWidth: { $0 * 0.9 })
                        let fits = BarButtonUnit.titleFits(
                            naturalTitleWidth: title, iconWidth: icon, buttonWidth: width, spacing: spacing)
                        #expect(fits == (laid.titleWidth == title))
                    }
                }
            }
        }
    }
}
