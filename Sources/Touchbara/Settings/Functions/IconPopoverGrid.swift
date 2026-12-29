import AppKit
import TouchbaraCore

/// The grid of the icon popover: a heading over each category's rows of 30-point tiles, eight to a row, in a
/// scroll view. The grid is the one keyboard stop of the rows: its key presses go to the popover, and a tile
/// never takes the keyboard focus, so the arrow keys always reach the grid. Each tile is a button, so a click
/// and a VoiceOver press work as they do for any button, and each tile is named by the words of its preset.
/// Main thread only.
final class IconPopoverGrid: NSView {
    /// Called with the key code of a key pressed in the grid. It answers true when the popover used the key.
    var onKey: ((UInt16) -> Bool)?
    /// Called with the symbol of the tile that was pressed.
    var onChoose: ((String) -> Void)?

    /// The side, in points, of a tile's cell (30 points).
    private static let cellSide: CGFloat = 30
    /// The point size of a symbol in a tile (16 points).
    private static let symbolPointSize: CGFloat = 16
    /// The fill of the tile the mark is on.
    private static let markFill = NSColor.controlAccentColor.withAlphaComponent(0.35).cgColor

    /// The scroll view that holds the headings and rows, and the stack that lays them out inside it.
    private let scroll = NSScrollView()
    private let rows = NSStackView()
    /// The tiles of the grid by symbol, for the mark and for scrolling the marked tile into view.
    private var tiles: [String: NSButton] = [:]

    /// Builds the empty grid, which `show(sections:marked:)` fills.
    init() {
        super.init(frame: .zero)
        buildScroll()
    }

    required init?(coder: NSCoder) {
        fatalError("IconPopoverGrid is created in code only")
    }

    /// The grid takes the keyboard focus, so its arrow keys reach it.
    override var acceptsFirstResponder: Bool {
        true
    }

    /// A key the popover does not use goes on to the responder chain.
    override func keyDown(with event: NSEvent) {
        guard onKey?(event.keyCode) == true else {
            super.keyDown(with: event)
            return
        }
    }

    /// Fills the grid with `sections`, a heading over each category's rows, and marks the tile of `marked`.
    func show(sections: [IconGridSection], marked: String?) {
        for old in rows.arrangedSubviews {
            rows.removeArrangedSubview(old)
            old.removeFromSuperview()
        }
        tiles = [:]
        for section in sections {
            rows.addArrangedSubview(heading(section.title))
            for icons in section.rows {
                rows.addArrangedSubview(tileRow(icons))
            }
        }
        mark(marked)
    }

    /// Moves the mark to the tile of `symbol`, or clears it when `symbol` is nil, and scrolls that tile into view.
    func mark(_ symbol: String?) {
        for (name, tile) in tiles {
            tile.layer?.backgroundColor = name == symbol ? Self.markFill : nil
        }
        guard let symbol, let tile = tiles[symbol] else { return }
        tile.scrollToVisible(tile.bounds)
    }

    /// Lays the scroll view over the whole grid, with the rows as its document, as wide as the visible strip.
    private func buildScroll() {
        scroll.translatesAutoresizingMaskIntoConstraints = false
        scroll.hasVerticalScroller = true
        scroll.hasHorizontalScroller = false
        scroll.drawsBackground = false
        scroll.borderType = .noBorder
        rows.orientation = .vertical
        rows.alignment = .leading
        rows.spacing = 4
        rows.translatesAutoresizingMaskIntoConstraints = false
        scroll.documentView = rows
        addSubview(scroll)
        NSLayoutConstraint.activate([
            scroll.leadingAnchor.constraint(equalTo: leadingAnchor),
            scroll.trailingAnchor.constraint(equalTo: trailingAnchor),
            scroll.topAnchor.constraint(equalTo: topAnchor),
            scroll.bottomAnchor.constraint(equalTo: bottomAnchor),
            rows.leadingAnchor.constraint(equalTo: scroll.contentView.leadingAnchor),
            rows.topAnchor.constraint(equalTo: scroll.contentView.topAnchor),
            rows.widthAnchor.constraint(equalTo: scroll.contentView.widthAnchor)
        ])
    }

    /// A category's heading: its title in small secondary text.
    private func heading(_ title: String) -> NSTextField {
        let label = NSTextField(labelWithString: title)
        label.font = NSFont.systemFont(ofSize: 11, weight: .semibold)
        label.textColor = .secondaryLabelColor
        return label
    }

    /// One row of tiles, in the order of `icons`.
    private func tileRow(_ icons: [PresetIcon]) -> NSStackView {
        let tiles: [NSView] = icons.map { makeTile($0) }
        let line = NSStackView(views: tiles)
        line.orientation = .horizontal
        line.alignment = .centerY
        line.spacing = 0
        return line
    }

    /// The tile of one preset: its symbol in a 30-point cell, named by the words of the preset, and never a focus stop.
    private func makeTile(_ icon: PresetIcon) -> NSButton {
        let name = IconPopoverWords.tileName(symbol: icon.symbol)
        let tile = NSButton(title: "", target: self, action: #selector(tilePressed(_:)))
        tile.image = IconWell.symbolGlyph(named: icon.symbol, pointSize: Self.symbolPointSize)
        tile.imagePosition = .imageOnly
        tile.isBordered = false
        tile.identifier = NSUserInterfaceItemIdentifier(icon.symbol)
        tile.toolTip = name
        tile.setAccessibilityLabel(name)
        tile.refusesFirstResponder = true
        tile.wantsLayer = true
        tile.layer?.cornerRadius = 4
        tile.widthAnchor.constraint(equalToConstant: Self.cellSide).isActive = true
        tile.heightAnchor.constraint(equalToConstant: Self.cellSide).isActive = true
        tiles[icon.symbol] = tile
        return tile
    }

    /// A tile was pressed: it chooses the symbol it stands for.
    @objc private func tilePressed(_ sender: NSButton) {
        guard let symbol = sender.identifier?.rawValue else { return }
        onChoose?(symbol)
    }
}
