import AppKit
import CoreGraphics
import TouchbaraCore

/// The numbers a Functions row is drawn by: the width of the icon slot at its left, the side of a symbol, and
/// the dashed box of a spacer, which is a quarter of the spacer's own width held between two limits. They
/// live in one place, so the row, its slot and its box agree on every measurement.
private enum RowCellMetrics {
    /// The width in points of the icon slot at the left of a row.
    static let iconSlotWidth: CGFloat = 32
    /// The side in points of a symbol, which is square, so one number names both of its sides.
    static let symbolSide: CGFloat = 16
    /// The height in points of the dashed box of a spacer, which stays the same for every width.
    static let boxHeight: CGFloat = 10
    /// The share of a spacer's own width its box is drawn at, so a 16, a 60 and a 126 point spacer read as a
    /// small, a medium and a large box.
    static let boxScale: CGFloat = 0.25
    /// The narrowest a box is drawn, so a narrow spacer still reads as a box.
    static let boxMinWidth: CGFloat = 6
    /// The widest a box is drawn, which is the icon slot itself, so no box leaves the slot it stands in.
    static let boxMaxWidth: CGFloat = 32
    /// The two lengths the dashes of a box are drawn in, and the gap between them.
    static let boxDash: [CGFloat] = [2, 2]
    /// The gap in points between the icon slot and the title.
    static let iconGap: CGFloat = 2
    /// The room in points the title keeps before the detail text of a row.
    static let textGap: CGFloat = 6
    /// The room in points left between the detail text and the end of the row.
    static let trailingInset: CGFloat = 4
    /// The point size the title and the detail text share, so the two sit on one line.
    static let textSize: CGFloat = 11
    /// The opacity a dimmed row is drawn at: the row of an item the bar drops at its width is still readable,
    /// but it is not what the bar draws.
    static let dimmedAlpha: CGFloat = 0.5
}

/// The dashed rectangle of a spacer row: a spacer is a stretch of nothing, and the dashes say so. The row
/// cell gives it its width and keeps its height small, so that a narrow, a medium and a wide spacer read as
/// small, medium and large.
final class SpacerBoxView: NSView {
    /// Builds the box over `frameRect`, the frame the row cell gives it, so the box is a view with a frame of
    /// its own like every other view this app builds in code.
    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
    }

    override func draw(_ dirtyRect: NSRect) {
        let path = NSBezierPath(rect: bounds.insetBy(dx: 0.5, dy: 0.5))
        path.lineWidth = 1
        path.setLineDash(RowCellMetrics.boxDash, count: RowCellMetrics.boxDash.count, phase: 0)
        NSColor.secondaryLabelColor.setStroke()
        path.stroke()
    }

    required init?(coder: NSCoder) {
        fatalError("SpacerBoxView is created in code only")
    }
}

/// One row of a Functions list: the icon slot with the symbol of the row or the dashed box of a spacer, the
/// title, and the detail text at the right end. It draws what a `FunctionsRow` says and decides nothing of
/// its own, so every `configure(with:)` starts from an empty cell and resets it fully.
final class FunctionsRowCell: NSTableCellView {
    /// The height in points one row takes, which the table of the list sets as its row height.
    static let rowHeight: CGFloat = 24
    /// The identifier the table reuses its row cells by.
    static let reuseID = NSUserInterfaceItemIdentifier("FunctionsRowCell")

    private let iconSlot = NSView()
    private let iconView = NSImageView()
    /// The pictures the row icons draw: the draft's pictures not saved yet, then the saved ones in `images/`.
    /// The cell keeps its own, which it reuses for every row it shows.
    private let pictures: ItemPictures
    private let boxView = SpacerBoxView(frame: .zero)
    private let titleLabel = NSTextField(labelWithString: "")
    private let detailLabel = NSTextField(labelWithString: "")
    /// The width of the dashed box, which `configure(with:)` sets from the width of the spacer of the row.
    private var boxWidth: NSLayoutConstraint?

    /// A cell that draws its pictures through `pendingPicture`, which gives the picture the draft holds for a file name
    /// before Save, and otherwise reads `images/`. The pane gives every cell it creates the same source.
    init(frame: NSRect, pendingPicture: @escaping (String) -> CGImage?) {
        pictures = ItemPictures(pendingImage: pendingPicture)
        super.init(frame: frame)
        // The table gives the cell the frame of the row it draws, so the cell keeps the frame it is given and
        // lays its own parts out inside that frame.
        translatesAutoresizingMaskIntoConstraints = true
        buildContent()
    }

    required init?(coder: NSCoder) {
        fatalError("FunctionsRowCell is created in code only")
    }

    /// Shows `row`: its whole title as the tooltip, its kind column text at the right end ("Button, 4 units"), the
    /// title and the kind column text as the accessible label, the dimmed look of a row the bar drops, and the icon
    /// of the row. Every part is set here, so a cell reused for another row keeps nothing of the row it drew before.
    func configure(with row: FunctionsRow) {
        toolTip = row.title
        alphaValue = row.isDimmed ? RowCellMetrics.dimmedAlpha : 1
        titleLabel.stringValue = row.title
        detailLabel.stringValue = row.kindColumnText
        setAccessibilityLabel(row.accessibleLabel)
        showIcon(of: row)
    }

    /// The three parts of the row and their constraints: the icon slot of a fixed width at the left, the
    /// title after it, which takes the room the detail text leaves, and the detail text at the right end. The
    /// title is cut first, so the detail text is never truncated before it.
    private func buildContent() {
        prepareIconViews()
        prepareLabels()
        let parts: [NSView] = [iconSlot, titleLabel, detailLabel]
        for part in parts {
            part.translatesAutoresizingMaskIntoConstraints = false
            addSubview(part)
        }
        let boxWidth = boxView.widthAnchor.constraint(equalToConstant: RowCellMetrics.boxMinWidth)
        self.boxWidth = boxWidth
        NSLayoutConstraint.activate([
            iconSlot.leadingAnchor.constraint(equalTo: leadingAnchor),
            iconSlot.topAnchor.constraint(equalTo: topAnchor),
            iconSlot.bottomAnchor.constraint(equalTo: bottomAnchor),
            iconSlot.widthAnchor.constraint(equalToConstant: RowCellMetrics.iconSlotWidth),
            iconView.centerXAnchor.constraint(equalTo: iconSlot.centerXAnchor),
            iconView.centerYAnchor.constraint(equalTo: iconSlot.centerYAnchor),
            iconView.widthAnchor.constraint(equalToConstant: RowCellMetrics.symbolSide),
            iconView.heightAnchor.constraint(equalToConstant: RowCellMetrics.symbolSide),
            boxView.centerXAnchor.constraint(equalTo: iconSlot.centerXAnchor),
            boxView.centerYAnchor.constraint(equalTo: iconSlot.centerYAnchor),
            boxView.heightAnchor.constraint(equalToConstant: RowCellMetrics.boxHeight),
            boxWidth,
            titleLabel.leadingAnchor.constraint(
                equalTo: iconSlot.trailingAnchor, constant: RowCellMetrics.iconGap),
            titleLabel.centerYAnchor.constraint(equalTo: centerYAnchor),
            detailLabel.leadingAnchor.constraint(
                greaterThanOrEqualTo: titleLabel.trailingAnchor, constant: RowCellMetrics.textGap),
            detailLabel.trailingAnchor.constraint(
                equalTo: trailingAnchor, constant: -RowCellMetrics.trailingInset),
            detailLabel.centerYAnchor.constraint(equalTo: centerYAnchor)
        ])
    }

    /// The two pictures the icon slot can hold, the symbol and the box of a spacer. `showIcon(of:)` shows one
    /// of them or none, so both start hidden and a cell that draws no icon keeps its slot blank.
    private func prepareIconViews() {
        iconView.isEditable = false
        iconView.imageScaling = .scaleProportionallyUpOrDown
        iconView.isHidden = true
        boxView.isHidden = true
        let pictures: [NSView] = [iconView, boxView]
        for picture in pictures {
            picture.translatesAutoresizingMaskIntoConstraints = false
            iconSlot.addSubview(picture)
        }
    }

    /// The two words of the row: the title, which is cut in the middle when it does not fit and stays whole
    /// as the tooltip, and the detail text at the right end in the secondary colour. The detail text keeps
    /// its width first, since it says what the row is, and the title gives way before it.
    private func prepareLabels() {
        let font = NSFont.systemFont(ofSize: RowCellMetrics.textSize)
        titleLabel.font = font
        titleLabel.maximumNumberOfLines = 1
        titleLabel.usesSingleLineMode = true
        titleLabel.lineBreakMode = .byTruncatingMiddle
        titleLabel.setContentHuggingPriority(.defaultLow, for: .horizontal)
        titleLabel.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        detailLabel.font = font
        detailLabel.textColor = .secondaryLabelColor
        detailLabel.alignment = .right
        detailLabel.maximumNumberOfLines = 1
        detailLabel.usesSingleLineMode = true
        detailLabel.setContentHuggingPriority(.required, for: .horizontal)
        detailLabel.setContentCompressionResistancePriority(.required, for: .horizontal)
    }

    /// What the icon slot of `row` draws: the dashed box of a spacer row, the icon of any other row, and a
    /// blank slot when the row has neither, which is what a reused cell is reset to.
    private func showIcon(of row: FunctionsRow) {
        guard let spacerWidth = row.spacerWidth else {
            showItemIcon(of: row)
            return
        }
        iconView.image = nil
        iconView.isHidden = true
        boxView.isHidden = false
        boxWidth?.constant = Self.boxWidth(ofSpacer: spacerWidth)
    }

    /// The width in points of the box of a spacer: a quarter of the spacer's own width, held between the
    /// narrowest box that still reads as a box and the width of the icon slot, so no box leaves its slot.
    private static func boxWidth(ofSpacer spacerWidth: CGFloat) -> CGFloat {
        let scaled = spacerWidth * RowCellMetrics.boxScale
        return min(max(scaled, RowCellMetrics.boxMinWidth), RowCellMetrics.boxMaxWidth)
    }

    /// The icon of a row that is not a spacer, by the rule the bar's buttons follow: its picture or app icon
    /// as it is, else its symbol in the label colour (the secondary colour on the pinned group switch row),
    /// else a blank slot.
    private func showItemIcon(of row: FunctionsRow) {
        boxView.isHidden = true
        boxWidth?.constant = RowCellMetrics.boxMinWidth
        let symbol = Self.symbol(named: row.symbol)
        let icon = ButtonIcon.resolve(
            for: row, symbol: symbol, pictures: pictures, side: RowCellMetrics.symbolSide)
        iconView.image = icon.image
        iconView.contentTintColor = row.isPinned ? .secondaryLabelColor : .labelColor
        iconView.isHidden = icon.image == nil
    }

    /// The SF Symbol `name` as a 16 point template image, or nil when there is no name or the system knows no
    /// such symbol, in which case the slot stays blank and the row shows its title alone. A template image
    /// takes the colour the icon view tints it with, so one image serves light and dark.
    private static func symbol(named name: String?) -> NSImage? {
        guard let name else { return nil }
        guard let image = NSImage(systemSymbolName: name, accessibilityDescription: name) else { return nil }
        let configuration = NSImage.SymbolConfiguration(
            pointSize: RowCellMetrics.symbolSide, weight: .regular)
        let sized = image.withSymbolConfiguration(configuration) ?? image
        sized.isTemplate = true
        return sized
    }
}
