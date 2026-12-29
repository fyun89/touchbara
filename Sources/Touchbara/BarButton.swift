import AppKit
import TouchbaraCore

/// A dark rounded button for the Touch Bar: an SF Symbol, a title, or both. A toggle shows an on state (blue) and an
/// off state (grey). A disabled button is dimmed. It accepts the first mouse click, so a click works while another app
/// is active. Each button shows its icon and title as one unit, centred in the button by `BarButtonCell`, and cuts a
/// title that does not fit with an ellipsis at its end.
final class BarButton: NSButton {
    /// Called on each press.
    var onPress: (() -> Void)?
    /// Called when the bar refreshes its controls, so that a toggle can follow the system value.
    var onRefresh: (() -> Void)?
    /// Called when the press is held for `GroupPicker.holdDuration`, and when the button is right clicked. The hold
    /// takes the press, so its release is no tap. Nil for a button with no hold: every button but the group switch
    /// when a picker is available.
    var onHold: (() -> Void)?
    /// Whether the press under way has reached its hold, so that its release is not a tap.
    private var holdFired = false
    /// Whether a toggle is on. A plain button stays off.
    private(set) var isOn = false
    /// The width the item has in the bar, which a title is cut to. Nil when the item gave none.
    private var itemWidth: CGFloat?
    /// The colour of a template symbol on this button, or nil for the button's own tint. The title keeps
    /// the button's own tint, and a picture or an app icon is never a template, so it is never tinted.
    var symbolTint: NSColor? {
        didSet { needsDisplay = true }
    }
    /// Whether the app badge is drawn. An Edit Bar item with a remove mark hides it. The room the badge takes beside a
    /// title stays, so the bar's layout does not change in edit mode.
    var showsBadge = true {
        didSet { needsDisplay = true }
    }

    /// Whether the cell cuts the title short in the width the item has, beside the symbol the button shows. A cut title
    /// is drawn with an ellipsis, so its full text is the tooltip that `BarItemLabel.tooltip` gives it. False without a
    /// width, since nothing is cut without one.
    var isTitleTruncated: Bool {
        guard let itemWidth, let unitCell = cell as? BarButtonCell else { return false }
        return unitCell.cutsTitle(title, image: image, width: itemWidth)
    }

    /// The text a hover shows above the button, and nil when the button has no tooltip. Setting it installs
    /// the tracking area that reports the hover, and it sets the button's accessible help to the same text.
    ///
    /// AppKit's own `toolTip` is never set here: the bar's app is almost never active, so the system would
    /// not show its tooltip, and both would show when the app is active. `BarTooltip` shows ours instead.
    var tooltip: String? {
        didSet {
            updateTrackingAreas()
            setAccessibilityHelp(tooltip)
        }
    }

    /// `width` is the width the item has in the bar. When the title and the symbol do not both fit in it, the symbol is
    /// left out, so that a short title is not cut. Without a width the symbol always shows, and nothing is cut.
    ///
    /// `keepsSymbol` keeps the symbol even when the symbol and the title do not both fit in `width`, so the icon never
    /// goes missing. The group switch uses it, and cuts its own title at its end. A button that keeps its symbol keeps
    /// its side margins beside it too, as the group switch's look always has.
    ///
    /// `centresUnit` lays the symbol and the title out as one unit, centred in the button, with `BarTheme.symbolGap`
    /// between them. It is true by default and for every button in the app. False keeps the stock cell, which puts
    /// the symbol at the leading edge; no caller asks for it.
    ///
    /// `showsChevron` draws the picker's chevron at the right end of that unit. Only the centred cell draws it, so it
    /// needs `centresUnit`.
    ///
    /// `badge` is the app icon drawn at the top right corner, the app badge of an app command button. It needs
    /// `centresUnit` too. The symbol is fitted in the width that the badge leaves beside a title.
    init(
        title: String, symbol: NSImage? = nil, width: CGFloat? = nil, keepsSymbol: Bool = false,
        centresUnit: Bool = true, showsChevron: Bool = false, badge: NSImage? = nil
    ) {
        super.init(frame: .zero)
        precondition(!showsChevron || centresUnit, "Only the centred cell draws a chevron")
        precondition(badge == nil || centresUnit, "Only the centred cell draws a badge")
        if centresUnit {
            // The stock cell puts the symbol at the leading edge and spaces it from the title with its own gap.
            // This cell lays the two out as one unit, centred in the button. The cell holds the title and the image,
            // so it is set before either of them.
            let unitCell = BarButtonCell()
            unitCell.showsChevron = showsChevron
            unitCell.keepsMargins = keepsSymbol
            unitCell.badge = badge
            cell = unitCell
        }
        itemWidth = width
        // The symbol is fitted in the width the badge leaves, so no title is cut under the badge.
        let fittingWidth = width.map { $0 - BarButtonCell.badgeRoom(for: badge) }
        let shownSymbol = keepsSymbol ? symbol : Self.symbol(symbol, fitting: title, in: fittingWidth)
        self.title = title
        image = shownSymbol
        imagePosition = shownSymbol == nil ? .noImage : (title.isEmpty ? .imageOnly : .imageLeading)
        font = BarTheme.titleFont
        isBordered = false
        target = self
        action = #selector(pressed)
        wantsLayer = true
        layer?.cornerRadius = BarTheme.buttonCornerRadius
        applyLook()
    }

    required init?(coder: NSCoder) {
        fatalError("BarButton is created in code only")
    }

    override var isEnabled: Bool {
        didSet { applyLook() }
    }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool {
        true
    }

    /// Sets the on state of a toggle and redraws it.
    func setOn(_ on: Bool) {
        isOn = on
        applyLook()
    }

    /// Asks the owner to read its value again.
    func refresh() {
        onRefresh?()
    }

    @objc private func pressed() {
        // A hold has taken this press for the picker, so its release is not a tap.
        guard !holdFired else { return }
        onPress?()
    }

    /// Starts the clock of a hold: after `GroupPicker.holdDuration` the hold fires once. The timer is in the common
    /// modes, since the click's own tracking runs in the event-tracking mode, where a default timer does not fire.
    private func armHold() -> Timer {
        let timer = Timer(timeInterval: GroupPicker.holdDuration, repeats: false) { [weak self] _ in
            self?.fireHold()
        }
        RunLoop.main.add(timer, forMode: .common)
        return timer
    }

    /// The hold has had its time: this press is no tap any more, and the owner hears of the hold once.
    private func fireHold() {
        holdFired = true
        onHold?()
    }

    /// Keeps the tracking area in step with the size of the button: the bar builds a button and puts it in
    /// the window before it sets its frame, so the frame is the change that gives the area its rectangle.
    override func setFrameSize(_ newSize: NSSize) {
        super.setFrameSize(newSize)
        updateTrackingAreas()
    }

    /// Keeps the tracking area in step with `tooltip`. The area is active while another app is active, which
    /// is what makes the hover reach us at all.
    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        for area in Array(trackingAreas) {
            removeTrackingArea(area)
        }
        guard tooltip != nil else { return }
        let options: NSTrackingArea.Options = [.activeAlways, .mouseEnteredAndExited, .inVisibleRect]
        let area = NSTrackingArea(rect: bounds, options: options, owner: self, userInfo: nil)
        addTrackingArea(area)
    }

    override func mouseEntered(with event: NSEvent) {
        super.mouseEntered(with: event)
        guard let tooltip else { return }
        BarTooltip.shared.schedule(text: tooltip, for: self)
    }

    override func mouseExited(with event: NSEvent) {
        super.mouseExited(with: event)
        BarTooltip.shared.hide()
    }

    /// A press on a button with a hold starts the hold's clock. The click's own tracking runs inside `super`, and its
    /// release reaches `pressed` before `super` returns, so the clock stops and the hold is cleared after that.
    override func mouseDown(with event: NSEvent) {
        BarTooltip.shared.hide()
        let hold = onHold == nil ? nil : armHold()
        super.mouseDown(with: event)
        hold?.invalidate()
        holdFired = false
    }

    /// A right click on a button with a hold does what the hold does, at once. A right click is no tap.
    override func rightMouseDown(with event: NSEvent) {
        guard let onHold else {
            super.rightMouseDown(with: event)
            return
        }
        BarTooltip.shared.hide()
        onHold()
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        if window == nil {
            BarTooltip.shared.hide()
        }
        updateTrackingAreas()
    }

    /// The symbol when LabelFit keeps it beside the title in `width`, otherwise nil. The symbol stays while the title,
    /// the symbol and the gap fit the width, and goes before the title is cut. Without a width it always stays.
    private static func symbol(_ symbol: NSImage?, fitting title: String, in width: CGFloat?) -> NSImage? {
        guard let symbol else { return nil }
        guard let width else { return symbol }
        let fit = LabelFit.choose(
            titleWidth: BarButtonCell.titleSize(title).width, hasSymbol: true, width: width,
            symbolWidth: symbol.size.width, gap: BarTheme.symbolGap, margin: BarTheme.buttonContentMargin)
        switch fit {
        case .symbolAndTitle, .symbolOnly:
            return symbol
        case .titleOnly, .truncatedTitle:
            return nil
        }
    }

    private func applyLook() {
        layer?.backgroundColor = (isOn ? BarTheme.toggleOnFill : BarTheme.buttonFill).cgColor
        contentTintColor = isEnabled ? BarTheme.foreground : BarTheme.disabledForeground
        alphaValue = isEnabled ? 1 : BarTheme.disabledAlpha
    }
}
