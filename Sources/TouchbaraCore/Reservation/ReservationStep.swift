/// One decision of the reservation planner. The controller carries it out in a fixed order: save the record,
/// then set the rect; for a restore, set the rect, then clear the record.
public enum ReservationStep: Equatable, Sendable {
    /// Nothing to do.
    case none
    /// Save `original` and `applied` as the record, then set `applied`.
    case saveAndApply(original: DockRect, applied: DockRect)
    /// Keep `original`, save `applied` as the record, then set `applied` (the bar height or the Dock changed).
    case reapply(original: DockRect, applied: DockRect)
    /// Set `original` back, then clear the record. Used when the bar is no longer wanted, and with auto-hide off when
    /// the Dock shows a zero-height rect or the bar's row over a zero-height original, so that the Dock's real rect is
    /// reserved on a later tick. `original` is the saved original while the row is still the one Touchbara set, or the
    /// original height and top at the Dock's current width after the Dock rewrote the row.
    case restore(original: DockRect)
    /// The Dock already replaced Touchbara's rect and no reservation is wanted: clear the record, write nothing.
    case forget
}
