import AppKit

/// The faint vertical slats of the edit grid: one at the start of every grid unit of the bar, over the whole height
/// of the bar and faded at both ends. The bar's layer puts this view under the items while a group is edited, so the
/// lines sit above the layer's own background and below the items, their X marks and the insertion marker. The slats
/// are decoration: they carry no meaning, take no mouse event, and are not exposed to VoiceOver. Main thread only.
final class GridSlatsView: NSView {
    /// The x of each slat in this view's own coordinates, from `GridSlats.positions`.
    private let slats: [CGFloat]
    /// The fade every slat is filled with: clear at the bottom, the peak colour through the middle, and clear again
    /// at the top. Built once, since each slat takes the same fade.
    private let fade: NSGradient

    /// A transparent view of `frame` that draws one slat at each x of `slats`, filled with `peak`.
    init(frame: NSRect, slats: [CGFloat], peak: NSColor) {
        self.slats = slats
        self.fade = GridSlatsView.makeFade(peak: peak)
        super.init(frame: frame)
        setAccessibilityElement(false)
    }

    required init?(coder: NSCoder) {
        fatalError("GridSlatsView is created in code only")
    }

    /// The slat layer draws lines and nothing else, so it is not opaque and the bar's own background shows through
    /// between the slats. AppKit only reads this, so it is overridden here rather than set.
    override var isOpaque: Bool { false }

    /// Draws one slat at each x: a `BarTheme.editGridLineWidth` point wide line over the whole height of this view,
    /// filled with the fade. Nothing else is drawn, since the view has no background of its own, so the bar shows
    /// between the slats.
    override func draw(_ dirtyRect: NSRect) {
        for x in slats {
            let stripe = NSRect(x: x, y: 0, width: BarTheme.editGridLineWidth, height: bounds.height)
            fade.draw(in: stripe, angle: 90)
        }
    }

    /// Fades the slats in over `BarTheme.moveDuration`, the length of an item slide, so that the grid arrives with
    /// the edit layer. With Reduce Motion the view is simply shown, at its full opacity.
    func fadeIn() {
        guard !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion else { return }
        alphaValue = 0
        NSAnimationContext.runAnimationGroup { group in
            group.duration = BarTheme.moveDuration
            self.animator().alphaValue = 1
        }
    }

    /// A slat layer sits under the items as decoration, so it never takes a mouse event.
    override func hitTest(_ point: NSPoint) -> NSView? {
        nil
    }

    /// The fade of one slat: `peak` at its full strength through the middle of the bar and clear at both ends, over
    /// `BarTheme.editGridFadeStop` of the height at each end. A gradient of four colours with the stops in order
    /// cannot fail, so a nil result is a programmer error: it stops the run loudly instead of showing a bar with no
    /// lines.
    private static func makeFade(peak: NSColor) -> NSGradient {
        let stop = BarTheme.editGridFadeStop
        let fade = NSGradient(
            colorsAndLocations: (peak.withAlphaComponent(0), 0), (peak, stop), (peak, 1 - stop),
            (peak.withAlphaComponent(0), 1))
        guard let fade else {
            preconditionFailure("the slat fade cannot be built from the peak colour \(peak)")
        }
        return fade
    }
}
