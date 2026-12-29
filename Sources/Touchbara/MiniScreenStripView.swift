import AppKit
import TouchbaraCore

/// The strip beside the mini screen: `MiniScreenLayout.stripWidth` points wide and as tall as the panel, with the resize
/// grip at its top and the hide button filling the rest of it, the chevron of that button centred in it. The strip is
/// the outer part of the panel, so on side `.right` it stands left of the map and rounds the corners at its left, and
/// on side `.left` it stands right of the map and rounds the corners at its right. The corners it shares with the map
/// stay square, so the strip and the map join. The view only draws and answers VoiceOver: it holds one accessibility
/// element, the hide button, and nothing for the grip, and a touch means nothing here, since the touch adapter decides
/// what a tap or a swipe is. The panel is never key and no window's title is read. Main thread only.
final class MiniScreenStripView: NSView {
    /// The edge of the screen the panel sits on. Setting it mirrors the strip: the chevron, the grip's lines and the
    /// rounded corners move to the other side.
    var side: MiniScreenSide {
        didSet {
            guard side != oldValue else { return }
            applySide()
        }
    }

    /// Called when VoiceOver presses the hide button. Nil until a caller sets it, and then the press is taken and
    /// does nothing.
    var onHide: (() -> Void)?

    /// The hide button's accessibility element, made once with the strip so the tree always holds the same one.
    private let hideElement: HideElement
    /// The hide button's chevron, built for `side` and already in its own colour, or nil when the system knows no
    /// symbol for it.
    private var chevron: NSImage?

    /// The corners at the left of the strip.
    private static let leftCorners: CACornerMask = [.layerMinXMinYCorner, .layerMinXMaxYCorner]
    /// The corners at the right of the strip.
    private static let rightCorners: CACornerMask = [.layerMaxXMinYCorner, .layerMaxXMaxYCorner]

    /// The strip on `side`, `MiniScreenLayout.stripWidth` wide and `MiniScreenLayout.gripSize` tall. The height of the
    /// panel is the caller's to set: until a taller frame arrives the strip holds its grip and no hide button.
    init(side: MiniScreenSide) {
        self.side = side
        hideElement = HideElement()
        super.init(
            frame: NSRect(x: 0, y: 0, width: MiniScreenLayout.stripWidth, height: MiniScreenLayout.gripSize))
        wantsLayer = true
        layer?.backgroundColor = MiniScreenTheme.stripGround.cgColor
        hideElement.strip = self
        applySide()
    }

    required init?(coder: NSCoder) {
        fatalError("MiniScreenStripView is created in code only")
    }

    /// Coordinates are the window list's, top-left origin, like every other mini screen view. AppKit only reads this, so
    /// it is overridden here rather than set.
    override var isFlipped: Bool { true }

    /// The ground is `MiniScreenTheme.stripGround`, which is translucent and keeps the map's default opacity
    /// whatever the opacity settings hold, so a little of what is behind the panel shows through and the view
    /// is not opaque.
    override var isOpaque: Bool { false }

    /// The grip in this view's coordinates: the square `MiniScreenLayout.gripSize` high at the top of the strip, as wide
    /// as the strip.
    var gripFrame: CGRect {
        let grip = MiniScreenLayout.gripSize
        return CGRect(x: bounds.minX, y: bounds.minY, width: bounds.width, height: grip)
    }

    /// The hide button in this view's coordinates: the strip below the grip, which is the rest of its height.
    var hideFrame: CGRect {
        let grip = MiniScreenLayout.gripSize
        return CGRect(
            x: bounds.minX, y: bounds.minY + grip, width: bounds.width, height: bounds.height - grip)
    }

    /// The strip answers the first click, even though the panel is never key, so a touch on it reaches the touch
    /// adapter without a click before it. The strip has no mouse handling of its own.
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    /// What the strip draws over the ground its layer fills: the resize grip in the outer top corner of the grip
    /// square, and the hide button's chevron centred in `hideFrame`. The ground and the rounded corners belong to the
    /// layer, so nothing here is clipped by hand.
    override func draw(_ dirtyRect: NSRect) {
        drawGrip()
        drawChevron()
    }

    /// The resize grip: `MiniScreenTheme.gripLineCount` short strokes across the outer top corner of the grip
    /// square, `MiniScreenTheme.gripLineWidth` thick, `MiniScreenTheme.gripLineSpacing` apart, in
    /// `MiniScreenTheme.gripColour`. They run parallel to the diagonal across that corner, which on side `.right`
    /// runs from its top right to its bottom left and is mirrored on `.left`, so the strokes read as one grip in the
    /// corner a resize pulls from.
    private func drawGrip() {
        MiniScreenTheme.gripColour.setStroke()
        for stroke in gripStrokes() {
            stroke.lineWidth = MiniScreenTheme.gripLineWidth
            stroke.stroke()
        }
    }

    /// The grip's strokes, one path each and in this view's coordinates. The two ends of the first stroke stay
    /// `MiniScreenTheme.gripLineWidth` clear of the two outer edges of the corner, which is the reach left to a stroke
    /// whose centre is `MiniScreenTheme.gripInset` in from both of them. A corner too small to leave a reach, which
    /// the theme's own sizes never make, holds no stroke at all rather than a stroke past the edge of the strip.
    private func gripStrokes() -> [NSBezierPath] {
        let reach = MiniScreenTheme.gripInset - MiniScreenTheme.gripLineWidth
        guard reach > 0 else { return [] }
        return (0..<MiniScreenTheme.gripLineCount).map { index in gripStroke(index: index, reach: reach) }
    }

    /// One stroke of the grip at `index`, counted from the outer top corner of the grip square: a short segment across
    /// that corner, whose centre is `MiniScreenTheme.gripInset` in from both of the corner's edges on the first
    /// stroke and one `MiniScreenTheme.gripLineSpacing` further out along the corner's diagonal on each stroke after
    /// it, and whose two ends are `reach` from its centre along each axis.
    private func gripStroke(index: Int, reach: CGFloat) -> NSBezierPath {
        let grip = gripFrame
        let step = MiniScreenStripView.stepAcross(MiniScreenTheme.gripLineSpacing)
        let shift = MiniScreenTheme.gripInset + CGFloat(index) * step
        let corner = side == .right ? grip.minX : grip.maxX
        let direction: CGFloat = side == .right ? 1 : -1
        let centre = NSPoint(x: corner + direction * shift, y: grip.minY + shift)
        let stroke = NSBezierPath()
        stroke.move(to: NSPoint(x: centre.x + direction * reach, y: centre.y - reach))
        stroke.line(to: NSPoint(x: centre.x - direction * reach, y: centre.y + reach))
        return stroke
    }

    /// The hide button's chevron, centred in `hideFrame` and drawn in the colour it was built with,
    /// `MiniScreenTheme.chevronColour`. A symbol name the system does not know leaves `chevron` nil and nothing is
    /// drawn then: an unknown name is a mistake in this file, and a strip with no chevron shows it without stopping
    /// the app.
    private func drawChevron() {
        guard let chevron else { return }
        let size = chevron.size
        let target = NSRect(
            x: hideFrame.midX - size.width / 2, y: hideFrame.midY - size.height / 2, width: size.width,
            height: size.height)
        chevron.draw(in: target)
    }

    /// The strip is no element of its own: VoiceOver walks into it as the container that holds the hide button.
    override func isAccessibilityElement() -> Bool { false }

    /// The one element the strip holds, the hide button, and always the same one, so VoiceOver keeps the button in its
    /// place while the panel is shown and hidden. The grip has no element and no action.
    override func accessibilityChildren() -> [Any]? { [hideElement] }

    /// Gives the strip the look of `side`: the chevron that points away from the map, the corners the panel's outer
    /// edge rounds, and a redraw, since the grip's corner is the other one on the other side.
    private func applySide() {
        chevron = MiniScreenStripView.chevron(for: side)
        layer?.cornerRadius = MiniScreenTheme.panelCornerRadius
        layer?.maskedCorners = MiniScreenStripView.roundedCorners(for: side)
        needsDisplay = true
    }

    /// The corners the strip rounds: the pair at the panel's outer edge, which is the left pair on side `.right` and
    /// the right pair on `.left`. The other pair meets the map and stays square.
    private static func roundedCorners(for side: MiniScreenSide) -> CACornerMask {
        side == .right ? Self.leftCorners : Self.rightCorners
    }

    /// The hide button's chevron for `side`: `chevron.right` on `.right` and `chevron.left` on `.left`, so that it
    /// points away from the map, at `MiniScreenTheme.chevronPointSize` in `MiniScreenTheme.chevronColour`. Nil when
    /// the system knows no symbol of that name, which is a mistake in this file: the strip then draws no chevron
    /// rather than failing.
    private static func chevron(for side: MiniScreenSide) -> NSImage? {
        let name = side == .right ? "chevron.right" : "chevron.left"
        let description = MiniScreenTheme.hideAccessibilityName
        guard let image = NSImage(systemSymbolName: name, accessibilityDescription: description) else {
            return nil
        }
        let configuration = NSImage.SymbolConfiguration(
            pointSize: MiniScreenTheme.chevronPointSize, weight: .medium)
        let sized = image.withSymbolConfiguration(configuration) ?? image
        return tinted(sized, with: MiniScreenTheme.chevronColour)
    }

    /// The symbol in `colour`: the symbol's own shape filled with the colour, the way a bar button tints its template
    /// symbol, since a template image drawn as it is would be black on the strip's dark ground.
    private static func tinted(_ image: NSImage, with colour: NSColor) -> NSImage {
        let shape = NSRect(origin: .zero, size: image.size)
        return NSImage(size: image.size, flipped: false) { _ in
            image.draw(in: shape)
            colour.set()
            shape.fill(using: .sourceAtop)
            return true
        }
    }

    /// How far one step of `spacing` across the grip's strokes runs along one axis of the strip. The strokes run at 45
    /// degrees to the strip's edges and a step is taken at right angles to them, so the step spends the same part of
    /// itself on each axis, and the two parts together are its own length.
    private static func stepAcross(_ spacing: CGFloat) -> CGFloat {
        spacing / CGFloat(Double(2).squareRoot())
    }

    /// The accessibility element of the hide button: the one thing VoiceOver can reach in the strip, so the strip is
    /// read as a container holding a button whose press hides the panel. The grip has no element of its own. Main
    /// thread only: it is built there, and AppKit asks for its frame and its press on that thread.
    private final class HideElement: NSAccessibilityElement {
        /// The strip the button belongs to, held weakly so the strip can go first, and nil once it has. The strip
        /// sets it as it is built, since an initializer cannot be handed a `self` that is not yet whole.
        weak var strip: MiniScreenStripView?

        /// The element is an element in its own right: the strip holds no view per control to be the element.
        override func isAccessibilityElement() -> Bool { true }

        /// The control is a button, since its one action is the press that hides the panel.
        override func accessibilityRole() -> NSAccessibility.Role? { .button }

        /// The name VoiceOver reads: `MiniScreenTheme.hideAccessibilityName`.
        override func accessibilityLabel() -> String? { MiniScreenTheme.hideAccessibilityName }

        /// The strip, so the button sits under the strip in the accessibility tree, or nil once the strip is gone,
        /// which takes the button out of the tree with it.
        override func accessibilityParent() -> Any? { strip }

        /// Where the button sits on the screen, which is what the accessibility tree asks in: the strip's `hideFrame`
        /// taken through the strip's flip by `convert(_:to:)` and then to the screen. With the strip in no window
        /// there is no screen to place the button on, so the frame is empty.
        override func accessibilityFrame() -> NSRect {
            precondition(Thread.isMainThread, "MiniScreenStripView is read on the main thread only")
            guard let strip, let window = strip.window else { return .zero }
            return window.convertToScreen(strip.convert(strip.hideFrame, to: nil))
        }

        /// Hides the panel when VoiceOver presses the button. The press is taken, since the element has handled it.
        override func accessibilityPerformPress() -> Bool {
            strip?.onHide?()
            return true
        }
    }
}
