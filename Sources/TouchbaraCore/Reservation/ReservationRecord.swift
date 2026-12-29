/// What Touchbara saved about the Dock's rect. It is written before the rect is set, so a crash cannot leave an
/// extended rect without a record of its original.
public struct ReservationRecord: Equatable, Codable, Sendable {
    /// The Dock's rect before Touchbara extended it. Never a rect that already has the bar's row.
    public var original: DockRect
    /// The rect Touchbara last set.
    public var applied: DockRect

    public init(original: DockRect, applied: DockRect) {
        self.original = original
        self.applied = applied
    }
}
