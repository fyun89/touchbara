import AppKit
import TouchbaraCore
import TouchbaraSystem

/// Where the bar's row sits. Rows use top-left global coordinates, the Dock's space. AppKit windows use a bottom-left
/// origin anchored to the main display, so `appKitFrame` converts with the main display's height.
enum BarGeometry {
    /// The row for the current state. While the reservation works, the row is the top band of the applied rect, which
    /// the Dock gave up. Otherwise the row sits just above the Dock. `screen` is the bar's display frame, and `bottomInset`
    /// is the height the Dock takes at the bottom of that display: zero when the Dock is hidden, is not at the bottom, or
    /// is on another display, which puts the row at the edge.
    static func row(
        applied: ReservationRecord?, screen: CGRect, bottomInset: CGFloat, barHeight: CGFloat
    ) -> CGRect {
        if let applied {
            return ReservationPlanner.barRow(applied: applied.applied.rect, barHeight: barHeight)
        }
        return CGRect(
            x: screen.minX, y: screen.maxY - bottomInset - barHeight, width: screen.width, height: barHeight)
    }

    /// The AppKit frame for a row in top-left global coordinates. AppKit's origin is the bottom-left corner of the main
    /// display, so the height is the main display's, whichever display the row is on.
    static func appKitFrame(for row: CGRect) -> NSRect {
        flip(row)
    }

    /// The top-left global frame of an AppKit rectangle: the inverse of `appKitFrame(for:)`, which measures y from the
    /// bottom of the main display.
    static func topLeftFrame(for appKitRect: NSRect) -> CGRect {
        flip(appKitRect)
    }

    /// Converts a rectangle between the top-left global origin and AppKit's bottom-left origin. The y of its far
    /// edge is measured from the main display's height, so one formula converts in both directions.
    private static func flip(_ rect: CGRect) -> CGRect {
        let mainHeight = DockEnvironmentReader.mainScreenFrame().height
        return CGRect(x: rect.minX, y: mainHeight - rect.maxY, width: rect.width, height: rect.height)
    }
}
