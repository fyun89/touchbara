import AppKit
import CoreGraphics
import Foundation
import TouchbaraCore

/// The look of a tooltip at a scale: its font, and the size of one line of text with the padding of the label
/// on every side. A tooltip is drawn at the scale of the button it belongs to, 1 at full size. The arithmetic is
/// `TooltipScale` in TouchbaraCore; this type measures the text and makes the AppKit font.
enum TooltipMetrics {
    /// The theme's tooltip font at `scale`: the font's size as `TooltipScale` scales it.
    static func font(scale: CGFloat) -> NSFont {
        NSFont.systemFont(ofSize: TooltipScale.fontSize(base: BarTheme.tooltipFont.pointSize, factor: scale))
    }

    /// The size a tooltip for `text` takes at `scale`: the text in its font, with the padding on every side.
    static func size(for text: String, scale: CGFloat) -> NSSize {
        let textSize = (text as NSString).size(withAttributes: [.font: font(scale: scale)])
        return TooltipScale.size(textSize: textSize, basePadding: BarTheme.tooltipPadding, factor: scale)
    }
}

/// A tooltip's window: it shows one line of text above the button under the pointer. It is borderless,
/// non-activating, takes no mouse events, and never becomes key or main, so it shows over another app's
/// window while the bar's app stays inactive. It joins every Space, and its level is one above the bar's, so
/// it draws over the bar. Main thread only.
final class TooltipPanel: NSPanel {
    /// The content of a tooltip: one line of text on a small dark rounded background.
    private final class Label: NSView {
        /// The one line of text.
        var text: String = "" {
            didSet {
                needsDisplay = true
            }
        }

        /// The scale the label is drawn at: its font and its corner radius take it, and the panel's frame
        /// is the design size at the same scale.
        var scale: CGFloat = 1 {
            didSet {
                layer?.cornerRadius = BarScale.realLength(design: BarTheme.tooltipCornerRadius, factor: scale)
                needsDisplay = true
            }
        }

        init() {
            super.init(frame: .zero)
            wantsLayer = true
            layer?.cornerRadius = BarTheme.tooltipCornerRadius
            layer?.backgroundColor = BarTheme.tooltipBackground.cgColor
        }

        required init?(coder: NSCoder) {
            fatalError("The tooltip's label is created in code only")
        }

        /// The size the label needs for its text at its scale: the text plus the padding on every side.
        override var intrinsicContentSize: NSSize { TooltipMetrics.size(for: text, scale: scale) }

        override func draw(_ dirtyRect: NSRect) {
            let font = TooltipMetrics.font(scale: scale)
            let size = (text as NSString).size(withAttributes: [.font: font])
            let origin = NSPoint(x: (bounds.width - size.width) / 2, y: (bounds.height - size.height) / 2)
            let attributes: [NSAttributedString.Key: Any] = [
                .font: font, .foregroundColor: BarTheme.tooltipText
            ]
            (text as NSString).draw(at: origin, withAttributes: attributes)
        }
    }

    /// The dark rounded label that carries the one line of text. It is the panel's content view.
    private let label = Label()

    override var canBecomeKey: Bool {
        false
    }

    override var canBecomeMain: Bool {
        false
    }

    /// Shows `text` at `scale` in `frame`, a screen rectangle, and brings the panel to the front.
    func show(text: String, scale: CGFloat, in frame: NSRect) {
        label.text = text
        label.scale = scale
        setFrame(frame, display: true)
        orderFrontRegardless()
    }

    /// Takes the panel off the screen. The panel is kept, so the next hover shows the same one again.
    func hide() {
        orderOut(nil)
    }

    static func make() -> TooltipPanel {
        let panel = TooltipPanel(
            contentRect: NSRect(x: 0, y: 0, width: 1, height: 1),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false)
        panel.isFloatingPanel = true
        // The bar sits one below the Dock's level, so one above the bar is the Dock's own level.
        panel.level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.dockWindow)))
        panel.collectionBehavior = [.canJoinAllSpaces, .stationary]
        panel.hidesOnDeactivate = false
        panel.isReleasedWhenClosed = false
        panel.ignoresMouseEvents = true
        panel.hasShadow = false
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.appearance = NSAppearance(named: .darkAqua)
        panel.contentView = panel.label
        return panel
    }
}

/// The bar's tooltip: one line of text above the button under the pointer, shown after
/// `BarTheme.tooltipDelay` of hovering, and hidden when the mouse leaves the button, when the button is
/// pressed, when the button leaves its window, or when the bar is taken off the screen or edited.
///
/// AppKit's own tooltip never shows for this app. The bar's panel is non-activating
/// and never becomes key, and the app is an accessory app, so the system stays quiet
/// while another app is active, which is nearly always. So the bar has a tooltip
/// of its own, shown from a tracking area that is active while the app is inactive.
///
/// One shared instance, main thread only.
final class BarTooltip {
    /// The one tooltip of the app: there is one bar, and one hover at a time.
    static let shared = BarTooltip()

    /// The button the tooltip belongs to. Held weakly, because the bar owns its buttons.
    private weak var anchor: NSView?
    /// The text that waits for its delay to end, and nil when nothing waits.
    private var pendingText: String?
    private var timer: Timer?
    /// The one panel, built the first time a tooltip shows,
    /// so that nothing of it exists while nothing is hovered.
    private var panel: TooltipPanel?
    private var isShowing = false
    /// Whether hover labels are turned off. It is true while the bar
    /// is being edited, since the overlays of the items take the mouse.
    /// The names of the group tabs are the one exception: `schedule` lets them through.
    var isSuppressed: Bool = false {
        didSet {
            guard isSuppressed else { return }
            hide()
        }
    }

    private init() {}

    /// Waits `BarTheme.tooltipDelay`, then shows `text` above `view`. A call
    /// cancels the wait of an earlier hover. It does nothing while `isSuppressed`
    /// is true, so no hover label shows over a bar that is being edited, unless
    /// `evenWhileSuppressed` is true. The group tabs pass it, since their strip
    /// is not under the overlays of the items.
    func schedule(text: String, for view: NSView, evenWhileSuppressed: Bool = false) {
        precondition(Thread.isMainThread, "BarTooltip is used on the main thread only")
        guard !isSuppressed || evenWhileSuppressed else { return }
        cancelPending()
        let delay = BarTheme.tooltipDelay
        anchor = view
        pendingText = text
        timer = Timer.scheduledTimer(withTimeInterval: delay, repeats: false) { [weak self] _ in
            self?.showPending()
        }
    }

    /// Hides the tooltip, and drops a show that has not happened yet.
    func hide() {
        precondition(Thread.isMainThread, "BarTooltip is used on the main thread only")
        cancelPending()
        guard isShowing, let panel else { return }
        isShowing = false
        anchor = nil
        panel.hide()
    }

    /// Drops the wait and its timer, so that nothing shows after the mouse has moved on.
    private func cancelPending() {
        timer?.invalidate()
        timer = nil
        pendingText = nil
    }

    /// Shows the text that waited above the button it belongs to, on the
    /// screen that button is on, drawn at the button's scale. Nothing shows when the button is not on the
    /// screen: the bar's window is hidden, so a label would hang over nothing.
    private func showPending() {
        timer = nil
        guard let anchor, let text = pendingText, anchor.window?.isVisible == true,
            let anchorRect = Self.screenRect(of: anchor), let visibleFrame = Self.visibleFrame(of: anchor)
        else {
            return
        }
        pendingText = nil
        // The button is drawn at its width on the screen over its design width: that is the tooltip's scale.
        let scale = TooltipScale.drawnFactor(drawnWidth: anchorRect.width, designWidth: anchor.bounds.width)
        let size = TooltipMetrics.size(for: text, scale: scale)
        let gap = BarScale.realLength(design: BarTheme.tooltipGap, factor: scale)
        let frame = TooltipPlacement.frame(above: anchorRect, size: size, gap: gap, in: visibleFrame)
        let shown = self.panel ?? TooltipPanel.make()
        self.panel = shown
        shown.show(text: text, scale: scale, in: frame)
        isShowing = true
    }

    /// The rectangle `view` occupies in screen coordinates, and nil when the view is in no window.
    private static func screenRect(of view: NSView) -> NSRect? {
        guard let window = view.window else { return nil }
        return window.convertToScreen(view.convert(view.bounds, to: nil))
    }

    /// The visible frame of the screen `view` is on, and nil when there is no screen to place a tooltip on.
    private static func visibleFrame(of view: NSView) -> NSRect? {
        guard let screen = view.window?.screen ?? NSScreen.main ?? NSScreen.screens.first else { return nil }
        return screen.visibleFrame
    }
}
