/// What the icon popover holds for one open: the search text and the tile its mark is on. The popover
/// draws the grid from `rows` and works nothing out itself. The mark is held by its symbol, so it stays
/// on its icon while the search still shows that icon, and goes when the search hides it.
public struct IconPopoverState: Equatable, Sendable {
    /// The search text as the user typed it.
    public private(set) var query: String
    /// The symbol of the tile the mark is on, or nil when the mark is on no tile.
    public private(set) var markedSymbol: String?

    /// The popover opened for `current`, with an empty search. The mark starts on the current icon when it is a
    /// preset icon, so the arrow keys start from the icon the button has. An app icon, a picture, no icon and a
    /// symbol that no preset holds start with no mark.
    public init(current: ButtonIcon) {
        query = ""
        if case .symbol(let symbol) = current, PresetIcons.all.contains(where: { $0.symbol == symbol }) {
            markedSymbol = symbol
        } else {
            markedSymbol = nil
        }
    }

    /// The rows of the grid for the search.
    public var rows: [[PresetIcon]] {
        IconGrid.rows(matching: query)
    }

    /// True when the search matches no icon, so the popover shows "No icons match." in place of the grid.
    public var showsNoMatch: Bool {
        rows.isEmpty
    }

    /// The icon the mark's tile chooses, or nil when the mark is on no tile.
    public var markedIcon: ButtonIcon? {
        markedSymbol.map { .symbol($0) }
    }

    /// Sets the search text. The mark stays when its icon still matches, and goes otherwise.
    public mutating func setQuery(_ text: String) {
        query = text
        guard let symbol = markedSymbol, IconGrid.position(of: symbol, in: rows) == nil else { return }
        markedSymbol = nil
    }

    /// Moves the mark one step over the grid. With no mark yet, any step marks the first tile, so Down from
    /// the search field enters the grid. A grid with no tile holds no mark.
    public mutating func move(_ step: IconGridStep) {
        let grid = rows
        guard let symbol = markedSymbol, let position = IconGrid.position(of: symbol, in: grid) else {
            markedSymbol = grid.first?.first?.symbol
            return
        }
        let moved = IconGrid.moved(from: position, by: step, in: grid)
        markedSymbol = grid[moved.row][moved.column].symbol
    }
}
