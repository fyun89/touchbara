import CoreGraphics
import TouchbaraCore

/// What a drop of a popup tile did: the insert rule's result, or the front-only refusal of a button that works
/// only with its app in front, dropped on a group the bar shows with no app in front. The
/// refusal is a case of its own, so `EditDropResult` keeps its three cases for every drop that moves, inserts or swaps.
public enum EditTileDrop: Equatable, Sendable {
    /// The insert rule's result: a placed or swapped draft, or its refusal.
    case result(EditDropResult)
    /// The refusal, which names the use of the group and the app the button works with.
    case frontOnly(FrontOnlyDrop)
}

extension EditDropRule {
    /// Inserts the popup tile at position `entry` of `start.inventory` where a drop at `position` lands, unless the
    /// tile works only with its app in front and the group it lands on is one the bar shows with no app in front.
    /// That drop is refused as front-only before the insert rule runs, so a swap never takes a place for a tile that
    /// would not work there. Every other drop is the insert rule's result.
    ///
    /// - Parameters:
    ///   - entry: the position of the tile in `start.inventory`.
    ///   - start: the draft at the start of the drag.
    ///   - position: the x of the drop on the bar.
    /// - Returns: the front-only refusal, or the insert rule's result.
    public static func tile(
        inventoryEntry entry: Int, in start: EditSession, toX position: CGFloat
    ) -> EditTileDrop {
        let offers = start.inventory
        guard offers.indices.contains(entry) else { return .result(.refused(.invalidIndex)) }
        if let drop = start.frontOnlyDrop(of: offers[entry], onto: start.layer) {
            return .frontOnly(drop)
        }
        return .result(insert(inventoryEntry: entry, in: start, toX: position))
    }
}
