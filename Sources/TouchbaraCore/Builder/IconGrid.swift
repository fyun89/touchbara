/// A place in the icon popover's grid: the row and the column of a tile, counted from the top left.
public struct IconGridPosition: Equatable, Sendable {
    /// The row, counted from the top, from zero.
    public let row: Int
    /// The column, counted from the left, from zero.
    public let column: Int

    public init(row: Int, column: Int) {
        self.row = row
        self.column = column
    }
}

/// The steps the arrow keys take over the icon popover's grid.
public enum IconGridStep: Equatable, Sendable {
    case leftArrow
    case rightArrow
    case upArrow
    case downArrow
}

/// One category's block of the icon popover's grid: its heading and its rows of tiles.
public struct IconGridSection: Equatable, Sendable {
    /// The category's title, which the popover shows as the heading over the rows.
    public let title: String
    /// The rows of the category, top to bottom, eight tiles to a row.
    public let rows: [[PresetIcon]]
}

/// The grid of the icon popover for a search: each category's matching icons in rows of eight tiles, so
/// a category heading sits over its own rows and no row mixes two categories. A step that would leave the
/// grid keeps the place, as the group icon grid does (`GroupSymbolGrid`). Up and down keep the column, or
/// land on the last tile of a shorter row.
public enum IconGrid {
    /// The tiles in each row.
    public static let columns = 8

    /// The rows of the grid for `query`, top to bottom, in the order `PresetIcons.sections(matching:)` gives. A
    /// category with no match has no row.
    public static func rows(matching query: String) -> [[PresetIcon]] {
        sections(matching: query).flatMap(\.rows)
    }

    /// The sections of the grid for `query`, in the order `PresetIcons.sections(matching:)` gives. A category with no
    /// match has no section, so every heading the popover shows has tiles under it.
    public static func sections(matching query: String) -> [IconGridSection] {
        PresetIcons.sections(matching: query)
            .map { IconGridSection(title: $0.category.title, rows: chunked($0.icons)) }
            .filter { !$0.rows.isEmpty }
    }

    /// The icons of one category cut into rows of `columns` tiles, the last row holding the rest.
    private static func chunked(_ icons: [PresetIcon]) -> [[PresetIcon]] {
        stride(from: 0, to: icons.count, by: columns).map { start in
            Array(icons[start..<min(start + columns, icons.count)])
        }
    }

    /// The place of the tile that shows `symbol` in `rows`, or nil when no tile shows it.
    public static func position(of symbol: String, in rows: [[PresetIcon]]) -> IconGridPosition? {
        for (row, icons) in rows.enumerated() {
            if let column = icons.firstIndex(where: { $0.symbol == symbol }) {
                return IconGridPosition(row: row, column: column)
            }
        }
        return nil
    }

    /// The place after `step` from `position` in `rows`. A step left or right stops at the ends of its row, and a
    /// step up or down stops at the first and last rows. A place outside `rows` stays where it is.
    public static func moved(
        from position: IconGridPosition, by step: IconGridStep, in rows: [[PresetIcon]]
    ) -> IconGridPosition {
        guard rows.indices.contains(position.row), rows[position.row].indices.contains(position.column) else {
            return position
        }
        let count = rows[position.row].count
        switch step {
        case .leftArrow:
            return IconGridPosition(row: position.row, column: max(position.column - 1, 0))
        case .rightArrow:
            return IconGridPosition(row: position.row, column: min(position.column + 1, count - 1))
        case .upArrow:
            return verticalMove(from: position, to: position.row - 1, in: rows)
        case .downArrow:
            return verticalMove(from: position, to: position.row + 1, in: rows)
        }
    }

    /// The place in row `target` at the column of `position`, or the last tile of that row when it is shorter. A
    /// target row outside the grid keeps the place.
    private static func verticalMove(
        from position: IconGridPosition, to target: Int, in rows: [[PresetIcon]]
    ) -> IconGridPosition {
        guard rows.indices.contains(target) else { return position }
        return IconGridPosition(row: target, column: min(position.column, rows[target].count - 1))
    }
}
