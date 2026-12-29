import CoreGraphics
import TouchbaraCore

/// What a drop did to a draft: the draft it makes, the draft a swap made, or the reason Core refused it.
public enum EditDropResult: Equatable, Sendable {
    case placed(EditSession)
    /// The draft after a swap, and the id of the button the tile replaced. A swap is what a drop makes on a bar with
    /// no room for the tile: the tile takes the place of the drawn button it lands on, and that button goes to the
    /// tile list by the keep rule.
    case swapped(EditSession, target: String)
    case refused(EditRefusal)
}

/// Where a drag in edit mode lands on the bar. Both rules measure the drop against `start`, the draft at the start of
/// the drag, so a preview of a moved item does not shift the place that a point maps to. Core decides what is allowed.
public enum EditDropRule {
    /// Moves the item `id` to where a drop at `x` lands. The item itself is not counted in that place.
    public static func move(_ id: String, in start: EditSession, toX x: CGFloat) -> EditDropResult {
        var trial = start
        let index = start.dropIndex(atX: x, excluding: id)
        switch trial.move(id, to: index) {
        case .applied:
            return .placed(trial)
        case .refused(let reason):
            return .refused(reason)
        }
    }

    /// Inserts the inventory entry at position `entry` of `start.inventory` where a drop at `x` lands, or swaps it for
    /// the drawn button that place covers. An insert that fits is placed, wherever it lands, so a swap is only for a
    /// bar that has no room for the tile: then the tile takes the place of the drawn item of the shown group whose
    /// place covers `x`, and the insert's refusal of a full bar opens that place. Any other refusal, and every drop over
    /// a place no tile may take, keeps the refusal of the insert.
    public static func insert(inventoryEntry entry: Int, in start: EditSession, toX x: CGFloat)
        -> EditDropResult
    {
        let offers = start.inventory
        guard offers.indices.contains(entry) else { return .refused(.invalidIndex) }
        var trial = start
        switch trial.insert(offers[entry], at: start.dropIndex(atX: x)) {
        case .applied:
            return .placed(trial)
        case .refused(.barFull):
            return fullBarLanding(inventoryEntry: entry, in: start, offers: offers, toX: x)
        case .refused(let reason):
            return .refused(reason)
        }
    }

    /// What a drop on a bar with no room for the tile makes: the tile takes the place of the drawn item whose place
    /// covers `x`, and the result carries the id of the item it replaced. The swap is tried on a fresh copy of `start`,
    /// and with no such place, or when the swap itself is refused, the drop stays the refusal of the insert.
    private static func fullBarLanding(
        inventoryEntry entry: Int, in start: EditSession, offers: [BarItem], toX x: CGFloat
    ) -> EditDropResult {
        guard let target = start.swapTargetID(atX: x) else { return .refused(.barFull) }
        var trial = start
        guard trial.swap(target, with: offers[entry]) == .applied else { return .refused(.barFull) }
        return .swapped(trial, target: target)
    }
}
