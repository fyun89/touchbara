import Testing

@testable import TouchbaraCore

/// The grid of the icon popover: rows of eight tiles, each row holding one category, and the arrow steps that
/// move the mark over them. A step that would leave the grid keeps the mark where it is, as the group icon
/// grid does. The rows of these tests are built by hand, so each test reads its own shape.
@Suite("Icon popover grid")
struct IconGridNavigationTests {
    /// Rows of `count` tiles in the General category, named by row and column, so a test can say which tile it means.
    private static func row(_ row: Int, count: Int) -> [PresetIcon] {
        (0..<count).map { column in
            PresetIcon(
                symbol: "s\(row)-\(column)", name: "Icon \(row) \(column)", words: [], category: .general)
        }
    }

    /// Three rows of five, eight and two tiles: the shape of a category that ends in a short row.
    private static let rows: [[PresetIcon]] = [row(0, count: 5), row(1, count: 8), row(2, count: 2)]

    /// Input: the grid of the popover for an empty search. Expected: eight columns, and every row holds at
    /// most eight tiles of one category. Why: the grid draws eight columns, and a category heading sits over
    /// its own rows only.
    @Test("the grid is eight columns wide and no row mixes two categories")
    func rowsAreEightWideAndOneCategory() {
        #expect(IconGrid.columns == 8)
        for row in IconGrid.rows(matching: "") {
            #expect(row.count <= IconGrid.columns)
            #expect(Set(row.map(\.category)).count == 1)
        }
    }

    /// Input: the grid for an empty search. Expected: its tiles, read top to bottom, are every preset icon in the
    /// list's order. Why: the popover shows the whole list, category after category, and no icon is left out.
    @Test("the rows hold every preset icon in the order of the list")
    func rowsHoldEveryPresetIconInOrder() {
        let symbols = IconGrid.rows(matching: "").flatMap { $0 }.map(\.symbol)
        #expect(symbols == PresetIcons.all.map(\.symbol))
    }

    /// Input: a search that matches no icon. Expected: no rows. Why: the popover shows "No icons match." in place of
    /// the grid, so there must be no row to draw.
    @Test("a search that matches nothing has no rows")
    func noMatchHasNoRows() {
        #expect(IconGrid.rows(matching: "zzqqxx").isEmpty)
    }

    /// Input: the rows above and the symbol of the tile in row 1, column 3. Expected: that position. A symbol the grid
    /// does not show has no position. Why: the mark is held by its symbol, and the grid finds the tile from it.
    @Test("a symbol is found at its row and column, and an absent one has no position")
    func positionOfASymbol() {
        #expect(IconGrid.position(of: "s1-3", in: Self.rows) == IconGridPosition(row: 1, column: 3))
        #expect(IconGrid.position(of: "missing", in: Self.rows) == nil)
    }

    /// Input: the mark on the last tile of the eight-tile row, then on the sixth tile, moved right. Expected: the last
    /// tile stays, and the sixth moves to the seventh. Why: a step right stops at the row's end and does not wrap down.
    @Test("right moves along a row and stops at its last tile")
    func rightStopsAtTheRowEnd() {
        let atEnd = IconGridPosition(row: 1, column: 7)
        #expect(IconGrid.moved(from: atEnd, by: .rightArrow, in: Self.rows) == atEnd)
        let sixth = IconGridPosition(row: 1, column: 5)
        #expect(
            IconGrid.moved(from: sixth, by: .rightArrow, in: Self.rows) == IconGridPosition(row: 1, column: 6)
        )
    }

    /// Input: the mark on the first tile of row 0, then on the fourth tile of row 0, moved left. Expected: the first
    /// tile stays, and the fourth moves to the third. Why: a step left stops at the row's start and does not wrap up.
    @Test("left moves along a row and stops at its first tile")
    func leftStopsAtTheRowStart() {
        let first = IconGridPosition(row: 0, column: 0)
        #expect(IconGrid.moved(from: first, by: .leftArrow, in: Self.rows) == first)
        let fourth = IconGridPosition(row: 0, column: 3)
        #expect(
            IconGrid.moved(from: fourth, by: .leftArrow, in: Self.rows) == IconGridPosition(row: 0, column: 2)
        )
    }

    /// Input: the mark on the fourth tile of row 0, moved down. Expected: the fourth tile of row 1. Why: a step down
    /// keeps the column, so the arrow keys read as a grid.
    @Test("down keeps the column in the next row")
    func downKeepsTheColumn() {
        let moved = IconGrid.moved(from: IconGridPosition(row: 0, column: 3), by: .downArrow, in: Self.rows)
        #expect(moved == IconGridPosition(row: 1, column: 3))
    }

    /// Input: the mark on the seventh tile of row 1, which is a long row, moved down into row 2, which holds two tiles.
    /// Expected: the last tile of row 2. Why: a column the short row does not reach lands on its last tile.
    @Test("down into a shorter row lands on its last tile")
    func downIntoAShorterRowClamps() {
        let moved = IconGrid.moved(from: IconGridPosition(row: 1, column: 6), by: .downArrow, in: Self.rows)
        #expect(moved == IconGridPosition(row: 2, column: 1))
    }

    /// Input: the mark on the second tile of the last row, moved down. Expected: no move. Why: a step past the last row
    /// leaves the grid, so the mark keeps its place.
    @Test("down on the last row keeps the mark")
    func downOnTheLastRowStays() {
        let last = IconGridPosition(row: 2, column: 1)
        #expect(IconGrid.moved(from: last, by: .downArrow, in: Self.rows) == last)
    }

    /// Input: the mark on the fourth tile of row 1, moved up. Expected: the fourth tile of row 0. Why: a step up
    /// keeps the column, as a step down does.
    @Test("up keeps the column in the row above")
    func upKeepsTheColumn() {
        let moved = IconGrid.moved(from: IconGridPosition(row: 1, column: 3), by: .upArrow, in: Self.rows)
        #expect(moved == IconGridPosition(row: 0, column: 3))
    }

    /// Input: the mark on the eighth tile of row 1, moved up into row 0, which holds five tiles. Expected: the last
    /// tile of row 0. Why: a column the row above does not reach lands on its last tile.
    @Test("up into a shorter row lands on its last tile")
    func upIntoAShorterRowClamps() {
        let moved = IconGrid.moved(from: IconGridPosition(row: 1, column: 7), by: .upArrow, in: Self.rows)
        #expect(moved == IconGridPosition(row: 0, column: 4))
    }

    /// Input: the mark on the third tile of the first row, moved up. Expected: no move. Why: a step above the first row
    /// leaves the grid, so the mark keeps its place.
    @Test("up on the first row keeps the mark")
    func upOnTheFirstRowStays() {
        let first = IconGridPosition(row: 0, column: 2)
        #expect(IconGrid.moved(from: first, by: .upArrow, in: Self.rows) == first)
    }

    /// Input: the grid for an empty search, which holds every category. Expected: a section for each category with
    /// icons, in category order, holding only the icons of its own category, and the rows of the sections in order are
    /// the rows of the grid. Why: the popover puts each category's heading over its own rows, so no row mixes two
    /// categories and the headings match the tiles under them.
    @Test("sections keep each category's icons under its own heading")
    func sectionsHoldOneCategoryEach() {
        let sections = IconGrid.sections(matching: "")
        #expect(sections.count > 1)
        for section in sections {
            #expect(!section.rows.isEmpty)
            for icon in section.rows.flatMap({ $0 }) {
                #expect(icon.category.title == section.title)
            }
        }
        #expect(sections.flatMap(\.rows) == IconGrid.rows(matching: ""))
    }
}
