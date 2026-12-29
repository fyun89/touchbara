import CoreGraphics

/// What the bar draws of one group at a width, and the words and kept titles its buttons read there.
/// A group that is no copy draws its items as they are. A copy draws the row
/// `AppCopy.drawn(of:width:)` gives, so the bar and the Edit Bar's fit checks read one row. Every preset button, in any
/// group, reads its preset help and keeps its title when its preset says so. A compact button with no preset help reads
/// its full title from the stored group, since a compact row blanks that title. Pure, like `AppCopy`.
public struct GroupDrawing: Equatable, Sendable {
    /// The items the bar draws, in bar order: the stored items of a group that is no copy, or the row of a copy at the
    /// width. The row keeps the count, the order and the ids of the stored items.
    public let items: [BarItem]
    /// The tooltip and the accessible name of each button, by item id. A button with no word has no entry.
    public let help: [String: String]
    /// The ids of the buttons that keep their title when the labels are off or the row is compact: the preset buttons
    /// that type a word.
    public let keptTitles: Set<String>

    /// The drawing of `group` at `width`.
    ///
    /// - Parameters:
    ///   - group: the group the bar draws, with the items it stores and the app it is a copy of, if any. An open
    ///     Edit Bar passes the group as its session holds it, so the draft is drawn as the bar draws it.
    ///   - width: the width of the bar.
    public init(group: BarGroup, width: CGFloat) {
        let row = AppCopy.drawn(of: group, width: width).items
        items = row
        help = Self.words(drawn: row, stored: group.items)
        keptTitles = AppCopy.keptTitles(for: row)
    }

    /// The words of the drawn `items`: the preset help of each preset button, and, for a button that has no preset help
    /// and whose title the compact row blanked, its title in `stored`. A button with no word at all has no entry.
    ///
    /// - Parameters:
    ///   - items: the drawn items, in bar order.
    ///   - stored: the items the group stores, whose titles the compact row may have blanked.
    /// - Returns: the word of each button that has one, by item id.
    private static func words(drawn items: [BarItem], stored: [BarItem]) -> [String: String] {
        var words = AppCopy.help(for: items)
        let storedTitles = Dictionary(
            stored.map { ($0.id, $0.title) }, uniquingKeysWith: { first, _ in first })
        for item in items where words[item.id] == nil && item.title.isEmpty {
            if let title = storedTitles[item.id], !title.isEmpty {
                words[item.id] = title
            }
        }
        return words
    }
}
