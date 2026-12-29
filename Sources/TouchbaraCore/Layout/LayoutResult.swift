/// The result of laying out one group.
public struct LayoutResult: Equatable, Sendable {
    /// Placements in item order, with the right-end block, the pin and the switch, after them. The switch,
    /// when the bar has one, keeps index `items.count`, and the pin takes index `items.count + 1`.
    public let placements: [Placement]
    /// How many items were dropped from the end because they did not fit. The group switch is never dropped.
    public let dropped: Int

    public init(placements: [Placement], dropped: Int) {
        self.placements = placements
        self.dropped = dropped
    }
}
