import CoreGraphics

@testable import TouchbaraCore

/// The rects for a bar drawn at 34 points, and for a Dock whose row the Dock widened, on the 1736 by 1133 screen
/// of `ReservationFixtures`. The 40 point rows are `ReservationFixtures.applied` and `ReservationFixtures.hiddenStrip`.
enum ReservationScaledFixtures {
    /// The row a 34 point bar makes over `ReservationFixtures.original`: 34 points higher and 34 points taller.
    static let applied34 = DockRect(rect: CGRect(x: 192, y: 1036, width: 1352, height: 97), reason: 5)
    /// The record saved for that row, with the Dock's own rect as the original.
    static let savedRecord34 = ReservationRecord(original: ReservationFixtures.original, applied: applied34)
    /// The Dock's 40 point row after the Dock moved its left edge to 169 and widened it to 1397 points.
    static let widenedApplied40 = DockRect(rect: CGRect(x: 169, y: 1030, width: 1397, height: 103), reason: 5)
    /// The Dock's own rect at 1397 points wide: the original height and top, at the Dock's new left edge.
    static let dockOwnWidened = DockRect(rect: CGRect(x: 169, y: 1070, width: 1397, height: 63), reason: 5)
    /// The widened row rebuilt for a 34 point bar, on the Dock's own rect at its new width.
    static let widenedApplied34 = DockRect(rect: CGRect(x: 169, y: 1036, width: 1397, height: 97), reason: 5)
    /// The record after the widened row is rebuilt for a 34 point bar.
    static let widenedRecord34 = ReservationRecord(original: dockOwnWidened, applied: widenedApplied34)
    /// The auto-hide strip for a 34 point bar: flush with the bottom edge of the screen and 34 points tall.
    static let hiddenStrip34 = DockRect(rect: CGRect(x: 0, y: 1099, width: 1736, height: 34), reason: 5)
}
