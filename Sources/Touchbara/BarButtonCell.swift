import AppKit
import TouchbaraCore

/// The cell of a bar button: it draws the icon and the title as one unit, centred in the button, with the theme's gap
/// between them, and cuts a title that does not fit with an ellipsis at its end.
///
/// The stock `NSButtonCell` puts the icon at the leading edge and centres the title in the room left of it, so the
/// icon and the title of a bar button sat to the left, and a title too wide for that room was clipped at the trailing
/// edge with no ellipsis. Where the unit sits, and how much of the title is drawn, is decided by `BarButtonUnit` in
/// TouchbaraCore, where the numbers can be tested without drawing anything.
///
/// Everything else stays as the stock cell does it: the title and the chevron take the button's `contentTintColor`,
/// and the disabled look comes from the button's own alpha. A template symbol takes the button's `symbolTint`
/// while the button is enabled, and the same `contentTintColor` otherwise.
///
/// With `showsChevron` the cell also draws the picker's chevron at the right end, and the unit is centred in the room
/// that is left of it.
final class BarButtonCell: NSButtonCell {
    /// Whether the cell draws the picker's chevron. The group switch shows it with three or more groups, where a
    /// hold or a right click opens the picker.
    var showsChevron = false
    /// Whether a whole title beside the icon also keeps both side margins. The group switch keeps them, as its look
    /// always has. Every other button lets its margins shrink, so that a title which fits beside its icon is never cut.
    var keepsMargins = false
    /// The app badge at the top right corner of the button: the app's own icon, or nil for a button with no badge.
    /// The room the badge takes beside a drawn title is part of the layout, so it is set when the button is made.
    var badge: NSImage?

    /// The spacing the unit is laid out with: the theme's gap and margin, whether the margins are kept, and the room
    /// the badge takes beside a drawn title.
    private var spacing: BarButtonUnit.Spacing {
        BarButtonUnit.Spacing(
            gap: BarTheme.symbolGap, margin: BarTheme.buttonContentMargin, keepsMargins: keepsMargins,
            badgeRoom: Self.badgeRoom(for: badge))
    }

    /// Whether the cell cuts `title` short in a button `width` wide, beside `image` (nil for none). It is the
    /// arithmetic `drawInterior` runs, asked before anything is drawn, so that a tooltip can give the full title of a
    /// cut one.
    func cutsTitle(_ title: String, image: NSImage?, width: CGFloat) -> Bool {
        let contentWidth = width - Self.chevronRoom(for: Self.chevron(showing: showsChevron))
        return !BarButtonUnit.titleFits(
            naturalTitleWidth: Self.titleSize(title).width, iconWidth: image?.size.width ?? 0,
            buttonWidth: contentWidth, spacing: spacing)
    }

    override func drawInterior(withFrame cellFrame: NSRect, in controlView: NSView) {
        // A cell draws what its control shows. A bar button is the only control that uses this cell.
        guard let button = controlView as? NSButton else {
            preconditionFailure("A bar button cell draws an NSButton, and got \(Swift.type(of: controlView))")
        }
        let tint = button.contentTintColor ?? BarTheme.foreground
        // A template symbol takes the symbol colour of its button while the button is enabled, and the button's own
        // tint otherwise, so a disabled symbol is always grey whatever made the button disabled.
        let symbolTint = button.isEnabled ? ((button as? BarButton)?.symbolTint ?? tint) : tint
        let chevron = Self.chevron(showing: showsChevron)
        let contentWidth = cellFrame.width - Self.chevronRoom(for: chevron)
        let titleSize = Self.titleSize(button.title)
        let icon = button.image
        let unit = BarButtonUnit.layout(
            naturalTitleWidth: titleSize.width, iconWidth: icon?.size.width ?? 0,
            buttonWidth: contentWidth, spacing: spacing,
            cutWidth: { room in Self.cutWidth(button.title, in: room, tint: tint) })
        if let icon, unit.iconWidth > 0 {
            let iconFrame = Self.frame(unit.start, size: icon.size, in: cellFrame)
            let drawn = icon.isTemplate ? Self.tinted(icon, with: symbolTint) : icon
            drawImage(drawn, withFrame: iconFrame, in: controlView)
        }
        drawChevron(chevron, tint: tint, in: cellFrame, controlView: controlView)
        drawBadge(in: cellFrame, controlView: controlView)
        guard unit.titleWidth > 0 else { return }
        // The title is drawn in the room the unit gives it, so a cut title ends with its ellipsis where the measuring
        // pass cut it. It is left aligned in that room, from the place the unit gives its start.
        let titleRoom = NSSize(width: unit.titleRoom, height: titleSize.height)
        let titleFrame = Self.frame(unit.start + unit.iconWidth + unit.gap, size: titleRoom, in: cellFrame)
        drawTitle(Self.attributed(button.title, tint: tint), withFrame: titleFrame, in: controlView)
    }

    /// The picker's chevron when `showing` is set, and nil otherwise.
    static func chevron(showing: Bool) -> NSImage? {
        showing ? SymbolImage.make(named: "chevron.up", description: "Choose a group") : nil
    }

    /// The room the chevron takes at the right end of the button: its width and the gap that keeps the title off it.
    /// Nothing without a chevron.
    private static func chevronRoom(for chevron: NSImage?) -> CGFloat {
        guard let chevron else { return 0 }
        return chevron.size.width + BarTheme.symbolGap
    }

    /// Draws the chevron at the right end of the button, inside the content margin and centred vertically, in the
    /// tint of the title. Nothing is drawn without a chevron.
    private func drawChevron(_ chevron: NSImage?, tint: NSColor, in cellFrame: NSRect, controlView: NSView) {
        guard let chevron else { return }
        let x = cellFrame.width - BarTheme.buttonContentMargin - chevron.size.width
        let frame = Self.frame(x, size: chevron.size, in: cellFrame)
        drawImage(Self.tinted(chevron, with: tint), withFrame: frame, in: controlView)
    }

    /// The room a badge takes beside a drawn title: the badge's side and the gap beside it, and nothing with no badge.
    static func badgeRoom(for badge: NSImage?) -> CGFloat {
        badge == nil ? 0 : BarTheme.appBadgeSize + BarTheme.symbolGap
    }

    /// Draws the app badge in the top right corner of the button, `BarTheme.appBadgeInset` in from its right and top
    /// edges, when the button has a badge and shows it. The button is not flipped, so its top edge is the largest y.
    /// The button's own alpha dims the badge when the button is disabled, so the badge is drawn at full strength here
    /// and is not dimmed twice.
    private func drawBadge(in cellFrame: NSRect, controlView: NSView) {
        guard let badge, (controlView as? BarButton)?.showsBadge ?? true else { return }
        let side = BarTheme.appBadgeSize
        let inset = BarTheme.appBadgeInset
        let frame = NSRect(
            x: cellFrame.maxX - inset - side, y: cellFrame.maxY - inset - side, width: side, height: side)
        drawImage(badge, withFrame: frame, in: controlView)
    }

    /// The width the title draws in a room `room` points wide: the title is laid out on one line in a text container
    /// the width of the room, and cut with an ellipsis at its end. The one-line limit and the cut are set on the
    /// container and on the string's own paragraph style, so the width measured is the width the cell draws.
    private static func cutWidth(_ title: String, in room: CGFloat, tint: NSColor) -> CGFloat {
        let container = NSTextContainer(size: NSSize(width: room, height: .greatestFiniteMagnitude))
        container.lineFragmentPadding = 0
        container.maximumNumberOfLines = 1
        container.lineBreakMode = .byTruncatingTail
        let layout = NSLayoutManager()
        let storage = NSTextStorage(attributedString: Self.attributed(title, tint: tint))
        storage.addLayoutManager(layout)
        layout.addTextContainer(container)
        layout.ensureLayout(for: container)
        return layout.usedRect(for: container).width
    }

    /// The title's own size in the font a bar button uses, and zero for no title.
    static func titleSize(_ title: String) -> NSSize {
        guard !title.isEmpty else { return .zero }
        return (title as NSString).size(withAttributes: [.font: BarTheme.titleFont])
    }

    /// The title as the cell draws it: the tint of the button on the theme's font, and a paragraph style that cuts a
    /// title which does not fit with an ellipsis at its end, so that a long title never pushes its icon out.
    private static func attributed(_ title: String, tint: NSColor) -> NSAttributedString {
        let paragraph = NSMutableParagraphStyle()
        paragraph.lineBreakMode = .byTruncatingTail
        let attributes: [NSAttributedString.Key: Any] = [
            .font: BarTheme.titleFont,
            .foregroundColor: tint,
            .paragraphStyle: paragraph
        ]
        return NSAttributedString(string: title, attributes: attributes)
    }

    /// A template icon in the tint of the button: the icon's own shape, filled with `colour`. The cell draws the icon
    /// itself, so no one tints it later, and a template image drawn as it is would be black on the dark fill.
    private static func tinted(_ image: NSImage, with colour: NSColor) -> NSImage {
        let shape = NSRect(origin: .zero, size: image.size)
        return NSImage(size: image.size, flipped: false) { _ in
            image.draw(in: shape)
            colour.set()
            shape.fill(using: .sourceAtop)
            return true
        }
    }

    /// The frame of one part of the unit: `x` points from the button's left edge, the part's own size, capped to the
    /// button, and centred vertically in it.
    private static func frame(_ x: CGFloat, size: NSSize, in cellFrame: NSRect) -> NSRect {
        let width = min(size.width, cellFrame.width)
        let height = min(size.height, cellFrame.height)
        let origin = NSPoint(x: cellFrame.minX + x, y: cellFrame.minY + (cellFrame.height - height) / 2)
        return NSRect(origin: origin, size: NSSize(width: width, height: height))
    }
}
