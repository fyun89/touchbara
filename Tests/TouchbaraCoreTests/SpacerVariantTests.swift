import CoreGraphics
import Testing

@testable import TouchbaraCore

@Suite("Fixed spacer variants")
struct SpacerVariantTests {
    @Test("the inventory offers Spacer, then Wide Spacer, then Extra Wide Spacer")
    func offeredInOrder() {
        // Input: all cases. Expected: the ids "spacer", "spacer-wide" and "spacer-extra-wide", in that
        // order. Why: the inventory and the edit popup list the three first, Spacer first (wider spacers).
        #expect(SpacerVariant.allCases.map(\.id) == ["spacer", "spacer-wide", "spacer-extra-wide"])
    }

    @Test("each variant has its inventory label")
    func labels() {
        // Input: all cases. Expected: "Spacer", "Wide Spacer" and "Extra Wide Spacer". Why: these names show in the
        // inventory, in tooltips and as accessibility labels.
        #expect(SpacerVariant.allCases.map(\.label) == ["Spacer", "Wide Spacer", "Extra Wide Spacer"])
    }

    @Test("each variant spans 1, 3 and 6 grid units")
    func unitCounts() {
        // Input: all cases. Expected: 1, 3 and 6 units. Why: the unit counts define the widths, so each spacer lands on
        // the edit grid (wider spacers, the 22 point unit).
        #expect(SpacerVariant.allCases.map(\.units) == [1, 3, 6])
    }

    @Test("each variant is 16, 60 and 126 points wide")
    func widths() {
        // Input: all cases. Expected: 16, 60 and 126 points. Why: these are the widths the popup tiles
        // are drawn at and the widths the inventory saves.
        #expect(SpacerVariant.allCases.map(\.width) == [16, 60, 126])
    }

    @Test("each variant's width is the grid width of its unit count")
    func widthsMatchTheirUnits() {
        // Input: all cases. Expected: each width equals WidthUnits.width(units:) for that variant's units. Why: a
        // variant's width and its units must never disagree, or the grid would not match what is drawn.
        for variant in SpacerVariant.allCases {
            #expect(variant.width == WidthUnits.width(units: variant.units))
        }
    }

    @Test("a spacer whose width is one of the three is named after that variant")
    func labelsForVariantWidths() {
        // Inputs: 16, 60 and 126 points. Expected: "Spacer", "Wide Spacer" and "Extra Wide Spacer". Why: a stored
        // spacer shows the name of the variant with the same width.
        #expect(SpacerVariant.label(forSpacerWidth: 16) == "Spacer")
        #expect(SpacerVariant.label(forSpacerWidth: 60) == "Wide Spacer")
        #expect(SpacerVariant.label(forSpacerWidth: 126) == "Extra Wide Spacer")
    }

    @Test("any other spacer width is named by its width in points")
    func labelsOtherWidthsByPoints() {
        // Inputs: 40 points (off the grid), 38 points (on the grid but no variant) and 40.5 points (hand-edited).
        // Expected: "Spacer, 40 pt", "Spacer, 38 pt" and "Spacer, 40.5 pt". Why: a width that matches no variant must
        // still show what it is, not borrow a variant's name.
        #expect(SpacerVariant.label(forSpacerWidth: 40) == "Spacer, 40 pt")
        #expect(SpacerVariant.label(forSpacerWidth: 38) == "Spacer, 38 pt")
        #expect(SpacerVariant.label(forSpacerWidth: 40.5) == "Spacer, 40.5 pt")
    }

    @Test("a width too large for Int is still named, without a crash")
    func hugeWidthsAreNamedWithoutCrashing() {
        // Inputs: 1e19 and 1e30 points, whole numbers beyond the range of Int. Expected: a non-empty
        // label for each and no crash. Why: the config decoder accepts any finite width of 0 or more, so
        // a hand-edited width this large must not trap when the edit popup draws its tile.
        let widths: [CGFloat] = [1e19, 1e30]
        for width in widths {
            #expect(!SpacerVariant.label(forSpacerWidth: width).isEmpty)
        }
    }

    @Test("a width that is exactly a wide variant's width returns that variant")
    func wideVariantForWideWidths() {
        // Inputs: 60 and 126 points. Expected: .wide and .extraWide. Why: only a wide tile draws its name on the
        // tile, and the popup takes the variant from here, not from its own width match.
        #expect(SpacerVariant.wideVariant(forSpacerWidth: 60) == .wide)
        #expect(SpacerVariant.wideVariant(forSpacerWidth: 126) == .extraWide)
    }

    @Test("the plain spacer width and any other width have no wide variant")
    func noWideVariantForOtherWidths() {
        // Inputs: 16, 38 and 40 points. Expected: nil for each. Why: the 16 point spacer tile has no name on the
        // tile, and an off-variant width must not borrow a wide variant's name.
        #expect(SpacerVariant.wideVariant(forSpacerWidth: 16) == nil)
        #expect(SpacerVariant.wideVariant(forSpacerWidth: 38) == nil)
        #expect(SpacerVariant.wideVariant(forSpacerWidth: 40) == nil)
    }
}
