/// The four arrow keys that move the mark in the group icon grid.
public enum GroupSymbolStep: Equatable, Sendable {
    case leftArrow
    case rightArrow
    case upArrow
    case downArrow
}

/// What a key does in the group icon grid: move the mark one step, choose the marked symbol, or nothing.
public enum GroupSymbolKey: Equatable, Sendable {
    case move(GroupSymbolStep)
    case choose
}

/// The group icon grid: the tile of each symbol in `GroupSymbols.all`, where a step moves the mark, and
/// the words each tile speaks. Pure, so the popover answers from one rule.
public enum GroupSymbolGrid {
    /// The tiles in each row. Six columns hold the thirty symbols in five full rows.
    public static let columns = 6

    /// The tile of `symbol`, or nil when the grid does not offer that symbol. An unknown icon has no tile,
    /// so it marks nothing.
    public static func index(of symbol: String) -> Int? {
        GroupSymbols.all.firstIndex(of: symbol)
    }

    /// The tile the mark is on after `step` from `index`. With no mark, any step marks the first tile. A
    /// step that would leave the grid, or wrap to another row, keeps the mark where it is.
    public static func moved(from index: Int?, by step: GroupSymbolStep) -> Int? {
        guard let index else { return GroupSymbols.all.isEmpty ? nil : 0 }
        let count = GroupSymbols.all.count
        switch step {
        case .leftArrow:
            return index % columns == 0 ? index : index - 1
        case .rightArrow:
            let atRowEnd = index % columns == columns - 1
            return atRowEnd || index + 1 >= count ? index : index + 1
        case .upArrow:
            return index < columns ? index : index - columns
        case .downArrow:
            return index + columns >= count ? index : index + columns
        }
    }

    /// The words a tile speaks as its name and shows as its tooltip: the symbol's name with a space for
    /// each dot and a capital first letter, so "music.note" reads "Music note".
    public static func label(for symbol: String) -> String {
        let words = symbol.split(separator: ".").joined(separator: " ")
        guard let first = words.first else { return words }
        return String(first).uppercased() + String(words.dropFirst())
    }
}

/// Which key does what in the group icon grid: the four arrows move the mark, and Return or the keypad
/// Enter chooses the marked symbol. Every other key makes no grid command.
public enum GroupSymbolKeyRule {
    /// Mac virtual key codes (HIToolbox Events.h).
    private static let returnKey: UInt16 = 36
    private static let keypadEnterKey: UInt16 = 76
    private static let leftArrowKey: UInt16 = 123
    private static let rightArrowKey: UInt16 = 124
    private static let downArrowKey: UInt16 = 125
    private static let upArrowKey: UInt16 = 126

    /// The key the key code `keyCode` makes in the grid, or nil when the grid does not use that key.
    public static func key(forKeyCode keyCode: UInt16) -> GroupSymbolKey? {
        switch keyCode {
        case leftArrowKey:
            return .move(.leftArrow)
        case rightArrowKey:
            return .move(.rightArrow)
        case upArrowKey:
            return .move(.upArrow)
        case downArrowKey:
            return .move(.downArrow)
        case returnKey, keypadEnterKey:
            return .choose
        default:
            return nil
        }
    }
}
