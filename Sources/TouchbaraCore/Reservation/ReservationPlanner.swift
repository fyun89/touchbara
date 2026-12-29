import CoreGraphics

/// Decides how the Dock's rect should change. Pure: it reads nothing and writes nothing.
///
/// A visible bottom Dock is extended upward by the bar height. An auto-hidden Dock gets a full-width strip at the
/// bottom edge. A Dock on a side or the top, or on another display, gets no reservation. A rect taller than
/// `maximumExtendableHeight` gets no reservation in either state.
public enum ReservationPlanner {
    /// A rect taller than this is never extended.
    public static let maximumExtendableHeight: CGFloat = 200

    /// Lengths within this many points are the same. The Dock hands its rect back with fractional points, so an exact
    /// comparison would take a row that is still ours for a new one.
    static let tolerance: CGFloat = 0.5

    /// The step to take for `current`, given the saved `record` (nil when none is saved).
    /// With auto-hide off, a zero-height rect is never extended. A zero-height rect under a saved record, or the
    /// saved row over a zero-height original, is restored and cleared. The bar then waits for the Dock's real rect.
    public static func plan(
        current: DockRect, record: ReservationRecord?, barHeight: CGFloat, environment: DockEnvironment
    ) -> ReservationStep {
        guard let record else {
            return planWithoutRecord(current: current, barHeight: barHeight, environment: environment)
        }
        let hasOurRow = hasRow(current.rect, applied: record.applied.rect, widthMustMatch: isStripRow(record))
        let zeroHeightCase = isZeroHeight(current.rect) || (isZeroHeight(record.original.rect) && hasOurRow)
        if !environment.autohide, zeroHeightCase {
            return .restore(original: record.original)
        }
        if sameRect(current.rect, record.applied.rect) {
            return planForOwnRow(record: record, barHeight: barHeight, environment: environment)
        }
        if hasOurRow {
            return planForRewrittenRow(
                current: current, record: record, barHeight: barHeight, environment: environment)
        }
        if isRevealedOverStrip(current, environment: environment) {
            return .none
        }
        return planForReplacedRect(current: current, barHeight: barHeight, environment: environment)
    }

    /// The rect to put back when Touchbara quits. With `autohide` (see `usesAutohideStrip`) it is the zero-height
    /// shape on the bottom edge, whichever rect the Dock is showing. Otherwise it is the original while the row is
    /// still its own, the original height and top at the Dock's current width while the Dock has rewritten the row,
    /// and nil once the Dock has replaced it. With auto-hide off, a zero-height rect, or the row over a zero-height
    /// original, puts the original back.
    public static func rectOnQuit(
        current: DockRect, record: ReservationRecord, autohide: Bool = false
    ) -> DockRect? {
        if autohide {
            return hiddenShapeOnQuit(current: current, record: record)
        }
        let hasOurRow = hasRow(current.rect, applied: record.applied.rect, widthMustMatch: isStripRow(record))
        if isZeroHeight(current.rect) || (isZeroHeight(record.original.rect) && hasOurRow) {
            return record.original
        }
        if sameRect(current.rect, record.applied.rect) {
            return record.original
        }
        guard hasOurRow else { return nil }
        return rowAtCurrentWidth(current: current, record: record)
    }

    /// True when the bar's strip is the Dock's shape: auto-hide is on, the Dock is on the bottom edge, and it is on the
    /// bar's display.
    public static func usesAutohideStrip(_ environment: DockEnvironment) -> Bool {
        environment.autohide && environment.edge == .bottom && environment.isOnMainScreen
    }

    /// The band at the top of the applied rect where the bar's row is drawn.
    public static func barRow(applied: CGRect, barHeight: CGFloat) -> CGRect {
        CGRect(x: applied.minX, y: applied.minY, width: applied.width, height: barHeight)
    }

    /// The rect the Dock should have while the bar is wanted, built from `base`. Nil when no reservation is wanted,
    /// or when `base` is too tall to extend.
    static func target(for base: CGRect, barHeight: CGFloat, environment: DockEnvironment) -> CGRect? {
        guard environment.edge == .bottom, environment.isOnMainScreen, base.height <= maximumExtendableHeight
        else { return nil }
        let screen = environment.screenFrame
        if environment.autohide {
            return CGRect(x: screen.minX, y: screen.maxY - barHeight, width: screen.width, height: barHeight)
        }
        let height = base.height + barHeight
        return CGRect(x: base.minX, y: base.minY - barHeight, width: base.width, height: height)
    }

    /// No record is saved, so `current` is taken to be the Dock's own rect and becomes the original when it is extended.
    private static func planWithoutRecord(
        current: DockRect, barHeight: CGFloat, environment: DockEnvironment
    ) -> ReservationStep {
        // With auto-hide off a zero-height rect is not extended: the bar waits for the Dock's real rect.
        if !environment.autohide, isZeroHeight(current.rect) {
            return .none
        }
        guard let target = target(for: current.rect, barHeight: barHeight, environment: environment),
            target != current.rect
        else { return .none }
        return .saveAndApply(original: current, applied: DockRect(rect: target, reason: current.reason))
    }

    /// The rect is still the one Touchbara set. The target is always rebuilt from the saved original, so a changed
    /// bar height or Dock state never stacks a second row on top of the first.
    private static func planForOwnRow(
        record: ReservationRecord, barHeight: CGFloat, environment: DockEnvironment
    ) -> ReservationStep {
        guard let target = target(for: record.original.rect, barHeight: barHeight, environment: environment)
        else { return .restore(original: record.original) }
        guard target != record.applied.rect else { return .none }
        let applied = DockRect(rect: target, reason: record.original.reason)
        return .reapply(original: record.original, applied: applied)
    }

    /// The Dock kept the bar's row but changed its width or left edge. The original is the Dock's own height at its
    /// current width, never the rewritten rect. While the bar is wanted the row is left as it is, unless auto-hide is
    /// off and the bar's height differs from the saved row's: then the row is built again at the Dock's current width,
    /// at the new height. When the bar is not wanted, the row goes back to the Dock's current width with the original
    /// height and top.
    private static func planForRewrittenRow(
        current: DockRect, record: ReservationRecord, barHeight: CGFloat, environment: DockEnvironment
    ) -> ReservationStep {
        let original = rowAtCurrentWidth(current: current, record: record)
        guard let wanted = target(for: original.rect, barHeight: barHeight, environment: environment) else {
            return .restore(original: original)
        }
        guard !environment.autohide, !close(appliedBarHeight(record), barHeight) else { return .none }
        return .reapply(original: original, applied: DockRect(rect: wanted, reason: original.reason))
    }

    /// The bar height the saved row was applied with: the row's height less the height of the original it was built on.
    private static func appliedBarHeight(_ record: ReservationRecord) -> CGFloat {
        record.applied.rect.height - record.original.rect.height
    }

    /// The Dock replaced the rect. A rect without the row becomes the new original, unless it is already the target.
    private static func planForReplacedRect(
        current: DockRect, barHeight: CGFloat, environment: DockEnvironment
    ) -> ReservationStep {
        guard let target = target(for: current.rect, barHeight: barHeight, environment: environment)
        else { return .forget }
        guard target != current.rect else { return .none }
        return .saveAndApply(original: current, applied: DockRect(rect: target, reason: current.reason))
    }

    /// With auto-hide on, the zero-height shape on the bottom edge of the applied row, at the original's left edge and
    /// width. Nil when the Dock no longer ends at that edge, or is taller than a Dock can be.
    private static func hiddenShapeOnQuit(current: DockRect, record: ReservationRecord) -> DockRect? {
        guard current.rect.height <= maximumExtendableHeight,
            close(current.rect.maxY, record.applied.rect.maxY)
        else { return nil }
        let original = record.original.rect
        let rect = CGRect(x: original.minX, y: record.applied.rect.maxY, width: original.width, height: 0)
        return DockRect(rect: rect, reason: record.original.reason)
    }

    /// With auto-hide on, a Dock rect that has a height is the Dock revealed, not the strip. It is left alone and is
    /// never saved as the original.
    private static func isRevealedOverStrip(_ current: DockRect, environment: DockEnvironment) -> Bool {
        usesAutohideStrip(environment) && current.rect.height > 0
            && current.rect.height <= maximumExtendableHeight
    }

    /// The original height and top, at the Dock's current width and left edge.
    private static func rowAtCurrentWidth(current: DockRect, record: ReservationRecord) -> DockRect {
        let original = record.original.rect
        let rect = CGRect(
            x: current.rect.minX, y: original.minY, width: current.rect.width, height: original.height)
        return DockRect(rect: rect, reason: record.original.reason)
    }

    /// True when every edge of the two rects is within `tolerance`.
    private static func sameRect(_ rect: CGRect, _ other: CGRect) -> Bool {
        close(rect.minX, other.minX) && close(rect.minY, other.minY)
            && close(rect.width, other.width) && close(rect.height, other.height)
    }

    /// The row is present when the height and the bottom edge match the applied rect. The width and the left edge may
    /// differ, because the Dock rewrites a visible row to its own width. A saved strip is matched by its width too, so
    /// a visible Dock rect with the strip's height and bottom edge is not taken for the strip.
    static func hasRow(_ rect: CGRect, applied: CGRect, widthMustMatch: Bool) -> Bool {
        close(rect.height, applied.height) && close(rect.maxY, applied.maxY)
            && (!widthMustMatch || close(rect.width, applied.width))
    }

    /// True when the saved row is the auto-hide strip. A visible row is built from the Dock's own rect, so it keeps the
    /// Dock's left edge and width. The strip spans the screen, so its left edge or width differs from the original's.
    /// A Dock whose own rect spans the whole screen cannot be told apart this way, so its row is matched without the
    /// width, the same as a visible row.
    static func isStripRow(_ record: ReservationRecord) -> Bool {
        !(close(record.applied.rect.minX, record.original.rect.minX)
            && close(record.applied.rect.width, record.original.rect.width))
    }

    /// A rect with no height: the Dock's shape while it is auto-hidden, which is never a rect to build a row on.
    private static func isZeroHeight(_ rect: CGRect) -> Bool {
        close(rect.height, 0)
    }

    private static func close(_ value: CGFloat, _ other: CGFloat) -> Bool {
        abs(value - other) <= tolerance
    }
}
