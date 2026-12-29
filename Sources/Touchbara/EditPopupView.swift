import AppKit
import TouchbaraCore
import TouchbaraSystem

/// What the popup shows: the title of its reset button, the inventory, the line of text, and whether the question is
/// open. The group tabs above the popup take the rest: the group being edited, the groups in order and the look of the
/// bar, whose ground the selected tab takes.
struct EditPopupModel: Equatable {
    /// "Reset Group" for a prebuilt group and "Clear Group" for a user group (`GroupControls.resetTitle`).
    let resetTitle: String
    /// The group being edited, which its tab marks as the selected one.
    let layer: GroupID
    /// The groups of the draft in config order, one tab each. `BarGroup` is used rather than a tuple, because a tuple
    /// cannot be Equatable.
    let groups: [BarGroup]
    /// The look the draft holds, which the selected tab's ground follows (`EditGroupTabsPanel.groundFill`).
    let appearance: Appearance
    let inventory: [BarItem]
    let message: String?
    let asksToSave: Bool
    /// The line under the tabs, which shows when no message does: what the app tab or a copy's tab says. Nil for a
    /// group.
    let line: String?
    /// True when the app tab on screen is locked: its tiles are dimmed and Reset Group is off.
    let isLocked: Bool
    /// The accessible names of the tabs the strip names by their app, keyed by group id.
    let tabNames: [GroupID: String]
    /// The bundle id of the app whose icon each tab draws, keyed by group id. Only the app tab is listed, so a copy's
    /// tab and a group keep their symbols.
    let appIconBundleIDs: [GroupID: String]
}

/// The popup's content: a header with the reset, Cancel and Save buttons, one line for a message or for the question
/// about saving, and the inventory as a row of tiles that can be dragged onto the bar. Main thread only.
final class EditPopupView: NSView {
    private weak var commands: EditCommands?
    private let editor: EditBarDelegate
    private let context: BarItemContext
    /// The height of the tile row in design points: the bar's height at the popup's scale (see `setBarHeight`).
    private var barHeight: CGFloat
    /// The height constraint of the tile row, kept so that a new bar height can move the row.
    private var tileHeightConstraint: NSLayoutConstraint?
    /// The inventory as the tiles show it. A change of the inventory rebuilds the tiles.
    private var shownInventory: [BarItem]?

    private let resetButton = NSButton(title: "Reset Group", target: nil, action: nil)
    private let cancelButton = NSButton(title: "Cancel", target: nil, action: nil)
    private let doneButton = NSButton(title: "Save", target: nil, action: nil)
    private let messageLine = NSTextField(labelWithString: "")
    private let questionCaption = NSTextField(labelWithString: "Save changes to the bar?")
    private let saveButton = NSButton(title: "Save", target: nil, action: nil)
    private let discardButton = NSButton(title: "Discard", target: nil, action: nil)
    private let keepButton = NSButton(title: "Keep Editing", target: nil, action: nil)
    private let questionLine = NSStackView()
    private let tileScroll = NSScrollView()
    private let tiles = NSView()

    init(commands: EditCommands, editor: EditBarDelegate, context: BarItemContext, barHeight: CGFloat) {
        self.commands = commands
        self.editor = editor
        self.context = context
        self.barHeight = barHeight
        super.init(frame: .zero)
        wantsLayer = true
        layer?.backgroundColor = BarTheme.popupBackground.cgColor
        wireButtons()
        buildRows()
        questionLine.isHidden = true
    }

    required init?(coder: NSCoder) {
        fatalError("EditPopupView is created in code only")
    }

    /// Shows the newest state of edit mode. Tiles are rebuilt only when the inventory changes, because a drag that takes
    /// a tile out of the popup must keep that tile's view until the drag ends.
    func apply(_ model: EditPopupModel) {
        resetButton.title = model.resetTitle
        resetButton.isEnabled = !model.isLocked
        messageLine.stringValue = model.message ?? model.line ?? ""
        messageLine.isHidden = model.asksToSave
        questionLine.isHidden = !model.asksToSave
        tiles.alphaValue = model.isLocked ? BarTheme.disabledAlpha : 1
        if model.inventory != shownInventory {
            showTiles(model.inventory)
        }
    }

    /// Sets the tile row's height in design points: the bar's height at the popup's scale.
    /// A new height lays the tiles out again, which removes their views, so no drag may hold one.
    /// A new scale always comes with `EditModeController.barWidthChanged`, which ends any drag first.
    func setBarHeight(_ height: CGFloat) {
        guard height != barHeight else { return }
        barHeight = height
        tileHeightConstraint?.constant = height
        if let inventory = shownInventory {
            showTiles(inventory)
        }
    }

    private func wireButtons() {
        resetButton.target = self
        resetButton.action = #selector(resetPressed)
        cancelButton.target = self
        cancelButton.action = #selector(cancelPressed)
        doneButton.target = self
        doneButton.action = #selector(donePressed)
        doneButton.keyEquivalent = "\r"
        saveButton.target = self
        saveButton.action = #selector(savePressed)
        discardButton.target = self
        discardButton.action = #selector(discardPressed)
        keepButton.target = self
        keepButton.action = #selector(keepPressed)
    }

    /// The header, the message slot and the tile row, one under another, with the padding of the popup.
    private func buildRows() {
        let spacer = NSView()
        spacer.setContentHuggingPriority(.defaultLow, for: .horizontal)
        let header = NSStackView(views: [resetButton, spacer, cancelButton, doneButton])
        header.orientation = .horizontal
        header.alignment = .centerY
        header.spacing = BarTheme.popupRowSpacing * 2
        let slot = buildMessageSlot()
        tileScroll.documentView = tiles
        tileScroll.hasHorizontalScroller = true
        tileScroll.hasVerticalScroller = false
        tileScroll.drawsBackground = false
        tileScroll.borderType = .noBorder
        let rows: [NSView] = [header, slot, tileScroll]
        for row in rows {
            row.translatesAutoresizingMaskIntoConstraints = false
            addSubview(row)
            NSLayoutConstraint.activate([
                row.leadingAnchor.constraint(equalTo: leadingAnchor, constant: BarTheme.popupPadding),
                row.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -BarTheme.popupPadding)
            ])
        }
        let gap = BarTheme.popupRowSpacing
        let tileRowHeight = tileScroll.heightAnchor.constraint(equalToConstant: barHeight)
        tileHeightConstraint = tileRowHeight
        NSLayoutConstraint.activate([
            header.topAnchor.constraint(equalTo: topAnchor, constant: BarTheme.popupPadding),
            header.heightAnchor.constraint(equalToConstant: BarTheme.popupHeaderHeight),
            slot.topAnchor.constraint(equalTo: header.bottomAnchor, constant: gap),
            slot.heightAnchor.constraint(equalToConstant: BarTheme.popupLineHeight),
            tileScroll.topAnchor.constraint(equalTo: slot.bottomAnchor, constant: gap),
            tileRowHeight
        ])
    }

    /// One line that holds either the message or the question about saving. The question takes the message's place.
    private func buildMessageSlot() -> NSView {
        for label in [messageLine, questionCaption] {
            label.font = BarTheme.popupMessageFont
            label.textColor = BarTheme.popupText
        }
        questionLine.orientation = .horizontal
        questionLine.alignment = .centerY
        questionLine.spacing = BarTheme.popupRowSpacing * 2
        questionLine.setViews([questionCaption, saveButton, discardButton, keepButton], in: .leading)
        let slot = NSView()
        for row in [messageLine, questionLine] as [NSView] {
            row.translatesAutoresizingMaskIntoConstraints = false
            slot.addSubview(row)
            NSLayoutConstraint.activate([
                row.leadingAnchor.constraint(equalTo: slot.leadingAnchor),
                row.centerYAnchor.constraint(equalTo: slot.centerYAnchor)
            ])
        }
        return slot
    }

    /// Rebuilds the tiles for `inventory`: each item drawn as it is on the bar, with an overlay that starts a drag.
    private func showTiles(_ inventory: [BarItem]) {
        shownInventory = inventory
        tiles.subviews.forEach { $0.removeFromSuperview() }
        let tileHeight = barHeight - 2 * BarTheme.itemInset
        let tileContext = contextWithAppWords(for: inventory)
        var x = BarTheme.itemSpacing
        for (index, item) in inventory.enumerated() {
            let tile = BarItemViewFactories.factory(for: item.kind).makeView(for: item, context: tileContext)
            tile.frame = NSRect(x: x, y: BarTheme.itemInset, width: item.width.preferred, height: tileHeight)
            tiles.addSubview(tile)
            EditFocusGuard.refuseFocus(in: tile)
            addSpacerName(to: tile, for: item)
            let isSpacer = item.kind == .spacer
            let overlay = EditItemOverlay(
                payload: .inventory(index: index), covering: tile, removable: false, draggable: true,
                outlined: isSpacer,
                markStyle: isSpacer ? BarTheme.editSpacerMarkStyle : BarTheme.editMarkStyle,
                editor: editor)
            if isSpacer {
                // The tooltip and accessible label carry the name, because the 16 pt tile is too narrow for text.
                // They sit on the overlay, which covers the tile and takes every mouse event.
                // A plain NSView is not an accessibility element, so a label set on the tile would not name it.
                let spacerName = SpacerVariant.label(forSpacerWidth: item.width.preferred)
                overlay.toolTip = spacerName
                overlay.setAccessibilityElement(true)
                overlay.setAccessibilityRole(.button)
                overlay.setAccessibilityLabel(spacerName)
                // The overlay names the tile, so the tile's own text label must not be read a second time by VoiceOver.
                tile.setAccessibilityChildren([])
            }
            tiles.addSubview(overlay)
            x += item.width.preferred + BarTheme.itemSpacing
        }
        tiles.frame = NSRect(x: 0, y: 0, width: x, height: barHeight)
    }

    /// The popup's context with the words of its app command tiles added, so each tile has the tooltip its bar button
    /// has, such as "Split side by side in Herdr". The other tiles keep the words the context already holds.
    private func contextWithAppWords(for inventory: [BarItem]) -> BarItemContext {
        var tileContext = context
        tileContext.help.merge(AppCommandPresentation.words(for: inventory)) { _, appWords in appWords }
        return tileContext
    }

    /// Draws the name of a wide spacer tile centred in the tile, on one line at 9 points. The Wide Spacer name is about
    /// 56 points wide and its tile is 60. The Spacer tile is too narrow for text, so it has no name on the tile.
    private func addSpacerName(to tile: NSView, for item: BarItem) {
        let width = item.width.preferred
        guard item.kind == .spacer, let variant = SpacerVariant.wideVariant(forSpacerWidth: width) else {
            return
        }
        let name = NSTextField(wrappingLabelWithString: variant.label)
        name.font = NSFont.systemFont(ofSize: 9)
        name.textColor = BarTheme.popupText
        name.alignment = .center
        name.maximumNumberOfLines = 1
        name.preferredMaxLayoutWidth = width
        name.translatesAutoresizingMaskIntoConstraints = false
        tile.addSubview(name)
        NSLayoutConstraint.activate([
            name.centerXAnchor.constraint(equalTo: tile.centerXAnchor),
            name.centerYAnchor.constraint(equalTo: tile.centerYAnchor),
            name.leadingAnchor.constraint(greaterThanOrEqualTo: tile.leadingAnchor),
            name.trailingAnchor.constraint(lessThanOrEqualTo: tile.trailingAnchor)
        ])
    }

    @objc private func resetPressed() {
        commands?.resetGroup()
    }

    @objc private func cancelPressed() {
        commands?.escape()
    }

    @objc private func donePressed() {
        commands?.done()
    }

    @objc private func savePressed() {
        commands?.answer(.save)
    }

    @objc private func discardPressed() {
        commands?.answer(.discard)
    }

    @objc private func keepPressed() {
        commands?.answer(.keepEditing)
    }
}
