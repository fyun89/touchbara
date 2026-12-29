import CoreGraphics
import Foundation
import Testing

@testable import TouchbaraCore

/// The width a builder button is given: the smallest of 3 to 6 grid units (60 to 126 points) whose
/// width holds the icon and the title side by side, or 6 units when even that is too narrow, where the bar
/// cuts the title. The measure is a fake here: 7 points a character, an icon of 18 points and a gap of
/// 4 points.
@Suite("Button width from its icon and title")
struct ButtonWidthTests {
    private static let measure = ButtonWidth(
        titleWidth: { CGFloat($0.count) * 7 }, iconWidth: 18, gap: 4)

    /// Input: a title "Go" with no icon, which measures 14 points. Expected: 3 units, which is 60 points.
    /// Why: the smallest width the rule gives is 3 units, the default button width.
    @Test("a short title with no icon takes the smallest width")
    func shortTitleWithNoIconTakesTheSmallestWidth() {
        let item = BarItem(id: "button-go", kind: .button(.keystroke(keyCode: 5, modifiers: [])), title: "Go")
        #expect(Self.measure.units(for: item) == 3)
        #expect(Self.measure.width(for: item) == .fixed(60))
    }

    /// Input: a title "Safari" with an icon, which is 18 + 4 + 42 = 64 points. Expected: 4 units, which is 82
    /// points. Why: 3 units hold 60 points, not 64, so the next grid width holds the icon and the title.
    @Test("a title with an icon takes the next width that holds both")
    func titleWithIconTakesTheNextWidth() {
        let item = BarItem(
            id: "button-safari", kind: .button(.openURL(URL(fileURLWithPath: "/Applications/Safari.app"))),
            title: "Safari", image: .appIcon)
        #expect(Self.measure.units(for: item) == 4)
        #expect(Self.measure.width(for: item) == .fixed(82))
    }

    /// Input: the same icon and gap with a title that measures exactly 38 points, so icon, gap and title come
    /// to 60, and then one point more. Expected: 3 units for the exact fit and 4 units one point over. Why: a
    /// width that holds the content exactly is enough, and one point more is not.
    @Test("a content exactly as wide as a grid width fits it")
    func exactFitFitsAndOnePointOverDoesNot() {
        let exact = ButtonWidth(titleWidth: { _ in 38 }, iconWidth: 18, gap: 4)
        let over = ButtonWidth(titleWidth: { _ in 39 }, iconWidth: 18, gap: 4)
        let item = BarItem(
            id: "button-x", kind: .button(.keystroke(keyCode: 5, modifiers: [])), title: "X", symbol: "star")
        #expect(exact.units(for: item) == 3)
        #expect(over.units(for: item) == 4)
    }

    /// Input: a 24 character title with an icon, which is 190 points, and the same title with no icon, 168
    /// points. Expected: 6 units, which is 126 points, for both. Why: past 6 units the bar cuts the title,
    /// so the builder never asks for more than 6 units.
    @Test("a title too wide for six units takes six units and is cut by the bar")
    func titleTooWideTakesSixUnits() {
        let longTitle = String(repeating: "W", count: 24)
        let withIcon = BarItem(
            id: "button-long", kind: .button(.keystroke(keyCode: 5, modifiers: [])), title: longTitle,
            symbol: "star")
        let withoutIcon = BarItem(
            id: "button-long", kind: .button(.keystroke(keyCode: 5, modifiers: [])), title: longTitle)
        #expect(Self.measure.units(for: withIcon) == 6)
        #expect(Self.measure.units(for: withoutIcon) == 6)
    }

    /// Input: a button with an icon and an empty title, and a button with neither icon nor title. Expected: 3
    /// units for both, since an icon alone is 18 points and nothing at all is nothing. Why: an empty title
    /// takes no gap and no measure, so the icon alone or nothing sets the width, which is the smallest grid
    /// width.
    @Test("an icon alone or nothing at all takes the smallest width")
    func iconAloneOrNothingTakesTheSmallestWidth() {
        let iconOnly = BarItem(
            id: "button-icon", kind: .button(.keystroke(keyCode: 5, modifiers: [])), symbol: "star")
        let empty = BarItem(id: "button-empty", kind: .button(.keystroke(keyCode: 5, modifiers: [])))
        #expect(Self.measure.units(for: iconOnly) == 3)
        #expect(Self.measure.units(for: empty) == 3)
    }

    /// Input: a button with the width the builder gives it, one with a width the user set by hand, and one
    /// with Auto. Expected: true, false and false. Why: only a width the builder would have set may be
    /// refitted when the title changes, so a width set by hand is kept.
    @Test("only the width the builder would give is recognised as the builder's")
    func onlyTheBuilderWidthIsRecognised() {
        let title = "Safari"
        let builder = BarItem(
            id: "button-safari", kind: .button(.keystroke(keyCode: 5, modifiers: [])), title: title,
            symbol: "star",
            width: .fixed(82))
        let handSet = BarItem(
            id: "button-safari", kind: .button(.keystroke(keyCode: 5, modifiers: [])), title: title,
            symbol: "star",
            width: .fixed(100))
        let auto = BarItem(
            id: "button-safari", kind: .button(.keystroke(keyCode: 5, modifiers: [])), title: title,
            symbol: "star")
        #expect(Self.measure.isBuilderWidth(builder))
        #expect(!Self.measure.isBuilderWidth(handSet))
        #expect(!Self.measure.isBuilderWidth(auto))
    }
}
