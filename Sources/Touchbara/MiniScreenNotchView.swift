import AppKit
import TouchbaraCore

/// The small bar left at the edge of the display while the mini screen panel is hidden. The view fills
/// the notch's touch area, `MiniScreenLayout.notchHitSize`, but draws only `notchDrawnSize` of it: a
/// short rounded bar flush with the display's edge on the panel's side, centred vertically, and
/// nothing else, so the rest stays transparent. A tap brings the panel back, but the touch adapter
/// decides taps, so this view only draws the bar and answers VoiceOver. Main thread only.
final class MiniScreenNotchView: NSView {
    /// The side of the screen the notch sits against. Setting it moves the drawn bar to the other edge.
    var side: MiniScreenSide {
        didSet {
            guard side != oldValue else { return }
            needsDisplay = true
        }
    }

    /// Called when VoiceOver presses the notch. Nil until a caller sets it.
    var onShow: (() -> Void)?

    /// A transparent view of `side`'s touch area with the drawn bar against the display's edge on that side.
    init(side: MiniScreenSide) {
        self.side = side
        super.init(frame: NSRect(origin: .zero, size: MiniScreenLayout.notchHitSize))
        setAccessibilityElement(true)
        setAccessibilityRole(.button)
        setAccessibilityLabel(MiniScreenTheme.showAccessibilityName)
    }

    required init?(coder: NSCoder) {
        fatalError("MiniScreenNotchView is created in code only")
    }

    /// Coordinates are the window list's, top-left origin, like every other mini screen view. AppKit only reads
    /// this, so it is overridden here rather than set.
    override var isFlipped: Bool { true }

    /// Nothing beyond the drawn bar is filled, so the view's edges and what is behind them show through.
    override var isOpaque: Bool { false }

    /// The touch area of the notch, so the panel can lay it out without repeating its size.
    override var intrinsicContentSize: NSSize { MiniScreenLayout.notchHitSize }

    /// The drawn bar in this view's coordinates: `MiniScreenLayout.notchDrawnSize` wide and high, flush with the
    /// view's edge on `side` and centred vertically, which is where the notch sits against the display.
    var drawnFrame: CGRect {
        let size = MiniScreenLayout.notchDrawnSize
        let left = side == .right ? bounds.maxX - size.width : bounds.minX
        let top = bounds.midY - size.height / 2
        return CGRect(x: left, y: top, width: size.width, height: size.height)
    }

    /// The notch answers the first click, even though the panel is never key.
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    /// One rounded bar at `drawnFrame`, filled with `MiniScreenTheme.notchColour`. Nothing else is drawn.
    override func draw(_ dirtyRect: NSRect) {
        let radius = MiniScreenTheme.notchCornerRadius
        let path = NSBezierPath(roundedRect: drawnFrame, xRadius: radius, yRadius: radius)
        MiniScreenTheme.notchColour.setFill()
        path.fill()
    }

    /// The one action the notch offers is press, so VoiceOver sees it as a button.
    override func accessibilityActionNames() -> [NSAccessibility.Action] {
        [.press]
    }

    /// Shows the panel when VoiceOver presses the notch.
    override func accessibilityPerformPress() -> Bool {
        onShow?()
        return true
    }
}
