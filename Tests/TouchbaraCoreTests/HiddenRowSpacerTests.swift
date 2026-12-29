import CoreGraphics
import Testing

@testable import TouchbaraCore

/// The width of a spacer row of the Hidden list (a spacer is drawn as a dashed box of its width, as in the
/// Displayed list). The Hidden row takes the width from the same entry, so the box is the same in both lists.
@Suite("Hidden row spacer widths")
struct HiddenRowSpacerTests {
    /// Input: the default config at 1200 points, where the three spacers are in Hidden. Expected: each spacer row
    /// carries the width the Hidden function row gives the same entry, and no row that is not a spacer carries a
    /// width. Why: the list draws a spacer as a box of its width, so the Hidden row must keep the width the model
    /// gives the entry.
    @Test("a spacer row keeps the width its entry has, and a row that is no spacer has none")
    func spacerRowsKeepTheirWidth() throws {
        let session = try EditFixtures.session(ConfigDocument.defaults, width: 1200)
        let functionRows = FunctionsListModel(session: session).hidden
        let rows = HiddenList(
            session: session, installed: [], ownBundleID: nil, missingPaths: [],
            bundleIDOfApp: { _ in nil }, appCommandKeyAnswer: { _ in .shippedDefault }, query: ""
        ).rows
        let spacers = rows.filter { $0.section == .spacers }
        #expect(spacers.count == 3)
        for row in spacers {
            let function = try #require(functionRows.first { $0.id == row.id })
            #expect(row.spacerWidth != nil)
            #expect(row.spacerWidth == function.spacerWidth)
        }
        #expect(rows.filter { $0.section != .spacers }.allSatisfy { $0.spacerWidth == nil })
    }
}
