import AppKit
import TouchbaraCore

/// Owns the bar's panel: where it sits, what it shows, and whether it is on screen. It also owns the ground
/// under the content: the `BarGroundView` that gives the bar the appearance it was last given, and the
/// `BarScaleView` that draws the content at the bar's scale, below full size.
final class BarPanelController {
    private let panel = BarPanel.make()
    private var row: CGRect?
    /// The scale the bar is drawn at. Below full size the content is hosted at it, and the glass corners keep their
    /// share of the bar.
    private var scale = BarScale.full
    /// The look the ground follows: the appearance the app was last given. It starts at the default, which is
    /// the look of the bar before any settings are read.
    private var appearance = Appearance.defaults
    /// What the bar shows, the layer that draws the group, and the design size it lays out at. Kept so that a new
    /// appearance can build a new ground around the same content.
    private var content: NSView?
    private var designSize = CGSize.zero

    /// Moves the panel to `newRow`, a row in top-left global coordinates on the bar's display, and sets the `newScale`
    /// the bar is drawn at. Returns true when the row or the scale changed, so that the caller builds the content
    /// again for them.
    @discardableResult
    func place(row newRow: CGRect, scale newScale: BarScale) -> Bool {
        guard newRow != row || newScale != scale else { return false }
        row = newRow
        scale = newScale
        panel.setFrame(BarGeometry.appKitFrame(for: newRow), display: true)
        return true
    }

    /// The look of the ground from now on: `setAppearance` stores it and, when the bar already has content,
    /// builds the ground for it again, so the bar takes a new look without the content being rebuilt first.
    func setAppearance(_ appearance: Appearance) {
        self.appearance = appearance
        guard content != nil else { return }
        install()
    }

    /// Whether the pointer is on the bar now, which holds the auto-return of a temporary view while it is
    /// there. Both are in screen coordinates, the pointer's position (`NSEvent.mouseLocation`) and the
    /// panel's frame, so no conversion is needed, and a hidden panel has no pointer on it.
    var containsPointer: Bool {
        panel.isVisible && panel.frame.contains(NSEvent.mouseLocation)
    }

    /// Replaces what the bar shows: `view`, which lays out at `designSize`, the bar's design width and height. The
    /// ground is built around it at the current scale, with a scale host below full size.
    func setContent(_ view: NSView, designSize: CGSize) {
        content = view
        self.designSize = designSize
        install()
    }

    /// Builds the ground for the content in the current appearance and puts it in the panel. The content is taken
    /// out of its old host first, so a rebuild moves the views instead of leaving them behind. The ground fills the
    /// panel. Below full size the content sits in a scale host, which holds it at the design size. At full size it
    /// goes straight into the ground, as it did before the scale: a host would stretch it, since AppKit rounds a 40.5
    /// point panel up to 41 points.
    private func install() {
        guard let view = content else { return }
        view.removeFromSuperview()
        // Leaving a scale host, the view keeps the host's design bounds. Reset them to its frame, so the view
        // draws unscaled in the new ground, as a view that was never hosted does.
        view.bounds = NSRect(origin: .zero, size: view.frame.size)
        let hosted: NSView = scale == .full ? view : BarScaleView(content: view, designSize: designSize)
        let ground = BarGroundView(
            appearance: appearance, mode: GlassSupport.mode(for: appearance), content: hosted, scale: scale)
        ground.frame = NSRect(origin: .zero, size: panel.frame.size)
        ground.autoresizingMask = [.width, .height]
        panel.contentView = ground
    }

    func show() {
        panel.orderFrontRegardless()
    }

    func hide() {
        // The tooltip is the bar's own: it goes with it, and a hover that has not shown yet is dropped.
        BarTooltip.shared.hide()
        panel.orderOut(nil)
    }
}
