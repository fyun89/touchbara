/// One group of items: a name, an icon and its items in order. The bar shows one group at a time.
public struct BarGroup: Equatable, Sendable {
    /// The icon a group gets when the file gives none.
    public static let defaultSymbol = "square.grid.2x2"

    public let id: GroupID
    /// The name as the file keeps it: trimmed, 1 to 24 characters (`GroupLimits`, checked when the file is read).
    public let name: String
    /// The SF Symbol name of the group's icon.
    public let symbol: String
    /// The items in bar order. Ids are unique within a group. A `switchGroup` button is an ordinary item.
    public let items: [BarItem]
    /// The bundle id of the app whose copy this group is, or nil for an ordinary group. The file key is `app`, and a
    /// group with no app writes no key.
    public let app: String?

    public init(
        id: GroupID, name: String, symbol: String = BarGroup.defaultSymbol, items: [BarItem],
        app: String? = nil
    ) {
        self.id = id
        self.name = name
        self.symbol = symbol
        self.items = items
        self.app = app
    }
}
