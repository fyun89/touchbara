import AppKit
import TouchbaraCore

/// The content of the icon popover, 300 points wide: the search field, the kind row, the grid, the colour
/// row and the note under it, in the order Tab follows. It keeps the popover's state and asks Core for every
/// rule. Escape closes the popover through `onCancel`. Main thread only.
final class IconPopoverView: NSView {
    /// Called with what the person picked. An icon closes the popover, and a colour keeps it open.
    var onPick: ((IconPick) -> Void)?
    /// Called when Picture… is chosen: the popover closes, and the sheet opens the picture panel.
    var onChoosePicture: (() -> Void)?
    /// Called when Custom… is chosen: the popover closes, and the sheet opens the colour panel.
    var onChooseCustomColour: (() -> Void)?
    /// Called when Escape is pressed: the popover closes and nothing changes.
    var onCancel: (() -> Void)?

    /// The key code of Escape (HIToolbox).
    private static let escapeKey: UInt16 = 53
    /// The padding around the column, in points.
    private static let inset: CGFloat = 12
    /// The height of the grid's visible strip, in points, which keeps the popover about 380 points high.
    private static let gridHeight: CGFloat = 180

    /// The state of the open popover: the search and the mark. Each open starts a new one.
    private var state = IconPopoverState(current: .noIcon)
    /// The icon and colour of the button as the popover last loaded them, and the kinds its kind row offers.
    private var icon: TouchbaraCore.ButtonIcon = .noIcon
    private var colour: HexColor?
    private var kinds: [IconKindChoice] = []

    /// The search field, which is the first stop of the popover.
    private let searchField = NSSearchField()
    /// The kind row's buttons, in `IconKindChoice.allCases` order, and the grid of icons.
    private var kindButtons: [NSButton] = []
    private let grid = IconPopoverGrid()
    /// The line that shows in place of the grid when the search matches no icon.
    private let noMatchLabel = NSTextField(labelWithString: IconPopoverWords.noMatches)
    /// The colour row: its title, its swatch buttons in `Swatches.all` order, its Custom… button and its note.
    private let colourTitle = NSTextField(labelWithString: IconPopoverWords.colourTitle)
    private var swatchButtons: [NSButton] = []
    private let customButton = NSButton(title: IconPopoverWords.customTitle, target: nil, action: nil)
    private let colourNote = NSTextField(labelWithString: "")

    /// Builds the content with no icon loaded. `load(icon:kinds:colour:)` fills it for each open.
    init() {
        super.init(frame: NSRect(origin: .zero, size: IconPopover.size))
        kindButtons = IconKindChoice.allCases.enumerated().map { makeKindButton($0.element, tag: $0.offset) }
        swatchButtons = Swatches.all.indices.map { makeSwatchButton(tag: $0) }
        customButton.target = self
        customButton.action = #selector(customPressed(_:))
        searchField.delegate = self
        grid.onKey = { [weak self] keyCode in self?.gridKeyPressed(keyCode) ?? false }
        grid.onChoose = { [weak self] symbol in self?.chooseIcon(.symbol(symbol)) }
        buildLayout()
        linkKeyViews()
    }

    required init?(coder: NSCoder) {
        fatalError("IconPopoverView is created in code only")
    }

    /// Fills the content for an open: the button's icon and colour, the kinds its kind row offers, an empty search,
    /// and the mark on the icon's tile when that icon is a preset symbol.
    func load(icon: TouchbaraCore.ButtonIcon, kinds: [IconKindChoice], colour: HexColor?) {
        self.icon = icon
        self.kinds = kinds
        self.colour = colour
        state = IconPopoverState(current: icon)
        searchField.stringValue = ""
        refreshGrid()
        refreshKinds()
        refreshColours()
    }

    /// Puts the keyboard focus in the search field, so the person can type at once, and scrolls the marked tile into
    /// view. It runs once the popover is on screen, so the layout is settled first.
    func focusSearch() {
        layoutSubtreeIfNeeded()
        grid.mark(state.markedSymbol)
        window?.makeFirstResponder(searchField)
    }

    /// Stacks the controls into one column: the search field and the grid as wide as the column, the colour row last.
    private func buildLayout() {
        let kindRow = NSStackView(views: kindButtons)
        kindRow.orientation = .horizontal
        kindRow.spacing = 6
        let swatchRow = NSStackView(views: swatchButtons)
        swatchRow.orientation = .horizontal
        swatchRow.spacing = 5
        let colourBlock = NSStackView(views: [colourTitle, swatchRow, customButton, colourNote])
        colourBlock.orientation = .vertical
        colourBlock.alignment = .leading
        colourBlock.spacing = 6
        let column = NSStackView(views: [searchField, kindRow, noMatchLabel, grid, colourBlock])
        column.orientation = .vertical
        column.alignment = .leading
        column.spacing = 8
        column.translatesAutoresizingMaskIntoConstraints = false
        addSubview(column)
        searchField.placeholderString = IconPopoverWords.searchPlaceholder
        searchField.setAccessibilityLabel(IconPopoverWords.searchPlaceholder)
        styleLabels()
        NSLayoutConstraint.activate([
            column.leadingAnchor.constraint(equalTo: leadingAnchor, constant: Self.inset),
            column.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -Self.inset),
            column.topAnchor.constraint(equalTo: topAnchor, constant: Self.inset),
            searchField.widthAnchor.constraint(equalTo: column.widthAnchor),
            grid.widthAnchor.constraint(equalTo: column.widthAnchor),
            grid.heightAnchor.constraint(equalToConstant: Self.gridHeight)
        ])
    }

    /// Sets the small text of the titles and notes, and hides the two lines that show only sometimes.
    private func styleLabels() {
        let small = NSFont.systemFont(ofSize: 11)
        colourTitle.font = NSFont.systemFont(ofSize: 11, weight: .semibold)
        colourTitle.textColor = .secondaryLabelColor
        noMatchLabel.font = small
        noMatchLabel.isHidden = true
        colourNote.font = small
        colourNote.isHidden = true
    }

    /// Links the stops of the popover in the order Tab follows: the search field, the kind row, the grid, the colours.
    private func linkKeyViews() {
        var stops: [NSView] = [searchField]
        for button in kindButtons {
            stops.append(button)
        }
        stops.append(grid)
        for button in swatchButtons {
            stops.append(button)
        }
        stops.append(customButton)
        for (index, stop) in stops.enumerated() {
            stop.nextKeyView = stops[(index + 1) % stops.count]
        }
    }

    /// The kind button of `kind`: it chooses that kind when pressed, and is named by its words.
    private func makeKindButton(_ kind: IconKindChoice, tag: Int) -> NSButton {
        let button = NSButton(
            title: IconPopoverWords.kindTitle(kind), target: self, action: #selector(kindPressed(_:)))
        button.setButtonType(.pushOnPushOff)
        button.bezelStyle = .rounded
        button.tag = tag
        button.setAccessibilityLabel(IconPopoverWords.kindName(kind))
        return button
    }

    /// The swatch button for the swatch at `tag` in `Swatches.all`: a disc of its colour, sized as the row draws it.
    private func makeSwatchButton(tag: Int) -> NSButton {
        let button = NSButton(title: "", target: self, action: #selector(swatchPressed(_:)))
        button.isBordered = false
        button.imagePosition = .imageOnly
        button.tag = tag
        button.widthAnchor.constraint(equalToConstant: IconWell.swatchSide).isActive = true
        button.heightAnchor.constraint(equalToConstant: IconWell.swatchSide).isActive = true
        return button
    }

    /// Shows the grid of the search, or the no-match line when the search matches no icon, and marks the tile.
    private func refreshGrid() {
        grid.show(sections: IconGrid.sections(matching: state.query), marked: state.markedSymbol)
        grid.isHidden = state.showsNoMatch
        noMatchLabel.isHidden = !state.showsNoMatch
    }

    /// Sets the kind row: the kinds of the button's type are shown, and the kind the icon chooses is on.
    private func refreshKinds() {
        let chosen = IconPopoverRules.chosenKind(for: icon)
        for (kind, button) in zip(IconKindChoice.allCases, kindButtons) {
            button.isHidden = !kinds.contains(kind)
            button.state = kind == chosen ? .on : .off
        }
    }

    /// Sets the colour row: enabled only where Core enables it, the chosen colour shows its check mark, and
    /// the note shows for a custom colour that is hard to see on the bar.
    private func refreshColours() {
        let enabled = IconPopoverRules.colourRowEnabled(for: icon)
        let selection = IconPopoverRules.colourSelection(for: colour)
        for (swatch, button) in zip(Swatches.all, swatchButtons) {
            let chosen = selection == .swatch(swatch)
            button.image = IconWell.swatchImage(for: swatch.color, chosen: chosen)
            button.isEnabled = enabled
            button.setAccessibilityLabel(IconPopoverWords.swatchName(swatch, isChosen: chosen))
        }
        refreshCustom(selection: selection, enabled: enabled)
        let note = IconPopoverRules.colourNote(for: colour, icon: icon)
        colourNote.stringValue = note ?? ""
        colourNote.isHidden = note == nil
    }

    /// The Custom… button: enabled with the colour row and named as a custom colour, with "selected" while a colour
    /// that no swatch holds is chosen.
    private func refreshCustom(selection: ColourSelection, enabled: Bool) {
        var chosen = false
        if case .custom = selection {
            chosen = true
        }
        customButton.isEnabled = enabled
        let name =
            chosen
            ? IconPopoverWords.customName + IconPopoverWords.selectedSuffix : IconPopoverWords.customName
        customButton.setAccessibilityLabel(name)
    }

    /// A key pressed in the grid: the arrows move the mark, Return, keypad Enter or Space choose the marked
    /// icon, and Escape closes the popover. It answers false for any other key, which the grid passes on.
    private func gridKeyPressed(_ keyCode: UInt16) -> Bool {
        if keyCode == Self.escapeKey {
            onCancel?()
            return true
        }
        guard let key = IconPopoverKeyRule.key(forKeyCode: keyCode) else { return false }
        switch key {
        case .move(let step):
            state.move(step)
            grid.mark(state.markedSymbol)
        case .choose:
            chooseMarked()
        }
        return true
    }

    /// Down from the search field enters the grid: the first tile is marked when no tile is, and the grid takes focus.
    private func enterGrid() {
        if state.markedSymbol == nil {
            state.move(.downArrow)
        }
        grid.mark(state.markedSymbol)
        window?.makeFirstResponder(grid)
    }

    /// Chooses the marked icon. A mark on no tile chooses nothing.
    private func chooseMarked() {
        guard let symbol = state.markedSymbol else { return }
        chooseIcon(.symbol(symbol))
    }

    /// Reports an icon the person chose. The popover closes on an icon.
    private func chooseIcon(_ chosen: TouchbaraCore.ButtonIcon) {
        onPick?(.icon(chosen))
    }

    /// Chooses `chosen` as the colour: the popover stays open, redraws its check mark and reports the colour.
    private func choose(colour chosen: HexColor) {
        colour = chosen
        refreshColours()
        onPick?(.colour(chosen))
    }

    /// A kind button was pressed: None and App Icon choose that icon, and Picture… asks the sheet for a picture.
    @objc private func kindPressed(_ sender: NSButton) {
        switch IconKindChoice.allCases[sender.tag] {
        case .noIcon:
            chooseIcon(.noIcon)
        case .appIcon:
            chooseIcon(.appIcon)
        case .picture:
            onChoosePicture?()
        }
    }

    /// A swatch was pressed: its colour is chosen.
    @objc private func swatchPressed(_ sender: NSButton) {
        choose(colour: Swatches.all[sender.tag].color)
    }

    /// Custom… was pressed: the popover closes and the sheet opens the colour panel for the custom colour.
    @objc private func customPressed(_ sender: NSButton) {
        onChooseCustomColour?()
    }
}

extension IconPopoverView: NSSearchFieldDelegate {
    /// The search text changed: the grid shows the icons that match it, and the mark goes when its icon is hidden.
    func controlTextDidChange(_ notification: Notification) {
        state.setQuery(searchField.stringValue)
        refreshGrid()
    }

    /// Down enters the grid, Return chooses the marked icon, and Escape closes. Other keys are the field's.
    func control(_ control: NSControl, textView: NSTextView, doCommandBy commandSelector: Selector) -> Bool {
        switch commandSelector {
        case #selector(NSResponder.moveDown(_:)):
            enterGrid()
        case #selector(NSResponder.insertNewline(_:)):
            chooseMarked()
        case #selector(NSResponder.cancelOperation(_:)):
            onCancel?()
        default:
            return false
        }
        return true
    }
}
