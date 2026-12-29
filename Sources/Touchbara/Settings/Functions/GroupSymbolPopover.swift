import AppKit
import TouchbaraCore

/// The icon popover of a group: a grid of the symbols in
/// `GroupSymbols.all`, six to a row. A click or Return on a tile chooses its symbol and closes the popover. The
/// arrow keys move the mark, which starts on the group's current icon when the grid offers it, and on no tile
/// otherwise. The popover reports the choice through `onChoose` and changes no icon itself. Main thread only.
final class GroupSymbolPopover {
    /// Called with the symbol a person chose, after the popover has closed.
    var onChoose: ((String) -> Void)?

    /// The grid of tiles, which is the content of the popover.
    private let grid = GroupSymbolGridView()

    /// The popover that shows the grid beside an anchor, closing on an outside click.
    private let popover = NSPopover()

    /// Builds the popover around the grid. A choice closes it and Escape closes it.
    init() {
        let controller = NSViewController()
        controller.view = grid
        popover.contentViewController = controller
        popover.behavior = .transient
        grid.onChoose = { [weak self] symbol in self?.choose(symbol) }
        grid.onCancel = { [weak self] in self?.popover.performClose(nil) }
    }

    /// Opens the popover beside `rect` of `anchor`, with the mark on the tile of `current` when the grid offers
    /// that symbol, and gives the keyboard to the grid so the arrow keys work at once.
    func show(current: String, relativeTo rect: NSRect, of anchor: NSView) {
        grid.setMark(GroupSymbolGrid.index(of: current))
        popover.show(relativeTo: rect, of: anchor, preferredEdge: .maxX)
        grid.window?.makeFirstResponder(grid)
    }

    /// Closes the popover, then reports the symbol.
    private func choose(_ symbol: String) {
        popover.performClose(nil)
        onChoose?(symbol)
    }
}

/// The grid of symbol tiles inside the popover. The grid is the one keyboard stop: its arrow keys move the mark,
/// Return chooses the marked tile and Escape closes the popover. Each tile is a button, so a click and a VoiceOver
/// press work as they do for any button, and each tile has the words of its symbol as its accessible name and its
/// tooltip. A tile never takes the keyboard focus, so the arrow keys always reach the grid.
private final class GroupSymbolGridView: NSView {
    /// The side of a tile, the gap between two tiles and the margin round the grid, in points.
    private static let tileSide: CGFloat = 28
    private static let tileGap: CGFloat = 4
    private static let margin: CGFloat = 8

    /// The side of the symbol inside a tile, in points.
    private static let symbolSide: CGFloat = 16

    /// The Escape key code (HIToolbox Events.h).
    private static let escapeKey: UInt16 = 53

    /// Called with the symbol a tile chooses: by a click or a press on the tile, or by Return on the mark.
    var onChoose: ((String) -> Void)?

    /// Called when Escape is pressed in the grid.
    var onCancel: (() -> Void)?

    /// The tiles, in the order of `GroupSymbols.all`.
    private var tiles: [NSButton] = []

    /// The tile the mark is on, or nil when the mark is on no tile.
    private var markedIndex: Int?

    /// Builds one tile per symbol and sizes the grid to hold them.
    init() {
        let rows = (GroupSymbols.all.count + GroupSymbolGrid.columns - 1) / GroupSymbolGrid.columns
        super.init(frame: NSRect(origin: .zero, size: Self.size(rows: rows)))
        for (place, symbol) in GroupSymbols.all.enumerated() {
            let tile = makeTile(symbol: symbol, place: place)
            addSubview(tile)
            tiles.append(tile)
        }
    }

    /// The grid is created in code only.
    required init?(coder: NSCoder) {
        fatalError("GroupSymbolGridView is created in code only")
    }

    /// The first tile is at the top left, so the rows read down the grid.
    override var isFlipped: Bool {
        true
    }

    /// The grid takes the keyboard, so its arrow keys reach it.
    override var acceptsFirstResponder: Bool {
        true
    }

    /// Marks the tile at `index`, or no tile when `index` is nil, so an icon the grid does not offer marks nothing.
    func setMark(_ index: Int?) {
        markedIndex = index
        for (place, tile) in tiles.enumerated() {
            tile.state = place == index ? .on : .off
        }
    }

    /// Escape closes the popover. An arrow key moves the mark, and Return chooses the marked tile. Any other key
    /// goes on to the responder chain.
    override func keyDown(with event: NSEvent) {
        if event.keyCode == Self.escapeKey {
            onCancel?()
            return
        }
        guard let key = GroupSymbolKeyRule.key(forKeyCode: event.keyCode) else {
            super.keyDown(with: event)
            return
        }
        switch key {
        case .move(let step):
            setMark(GroupSymbolGrid.moved(from: markedIndex, by: step))
        case .choose:
            chooseMarked()
        }
    }

    /// Chooses the symbol of the marked tile, and does nothing when the mark is on no tile.
    private func chooseMarked() {
        guard let markedIndex else { return }
        choose(at: markedIndex)
    }

    /// Chooses the symbol of the tile at `place`.
    private func choose(at place: Int) {
        guard GroupSymbols.all.indices.contains(place) else { return }
        onChoose?(GroupSymbols.all[place])
    }

    /// A tile was pressed: it chooses the symbol it stands for, by its place in the grid.
    @objc private func tilePressed(_ sender: NSButton) {
        choose(at: sender.tag)
    }

    /// The button of the tile for `symbol` at `place`: its symbol, its words as the tooltip and the accessible name,
    /// a push-on button so the mark shows as a pressed tile, and no keyboard focus of its own.
    private func makeTile(symbol: String, place: Int) -> NSButton {
        let words = GroupSymbolGrid.label(for: symbol)
        let frame = NSRect(
            origin: Self.origin(of: place), size: NSSize(width: Self.tileSide, height: Self.tileSide))
        let tile = NSButton(frame: frame)
        tile.setButtonType(.pushOnPushOff)
        tile.bezelStyle = .regularSquare
        tile.image = GroupSymbolImage.template(named: symbol, pointSize: Self.symbolSide, description: words)
        tile.imagePosition = .imageOnly
        tile.refusesFirstResponder = true
        tile.tag = place
        tile.target = self
        tile.action = #selector(tilePressed(_:))
        tile.toolTip = words
        tile.setAccessibilityLabel(words)
        return tile
    }

    /// The top left corner of the tile at `place`, counted in rows of `GroupSymbolGrid.columns` tiles.
    private static func origin(of place: Int) -> NSPoint {
        let column = CGFloat(place % GroupSymbolGrid.columns)
        let row = CGFloat(place / GroupSymbolGrid.columns)
        let step = tileSide + tileGap
        return NSPoint(x: margin + column * step, y: margin + row * step)
    }

    /// The size that holds `rows` rows of tiles, with the margin round them.
    private static func size(rows: Int) -> NSSize {
        let columns = CGFloat(GroupSymbolGrid.columns)
        let rowCount = CGFloat(rows)
        let width = 2 * margin + columns * tileSide + (columns - 1) * tileGap
        let height = 2 * margin + rowCount * tileSide + (rowCount - 1) * tileGap
        return NSSize(width: width, height: height)
    }
}
