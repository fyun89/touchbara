import AppKit
import CoreGraphics
import TouchbaraCore

/// Every view of the Settings > Functions tab, built and laid out here and nowhere else: the groups column,
/// the Displayed and Hidden lists, the buttons of the two lists, the row of the selected item, the status
/// line and the row with Revert and Save. The class keeps no state of its own and takes no decision: the
/// tab's view controller reads the pure rules of Core and sets, on the views named here, only what those
/// rules answer. Main thread only.
final class FunctionsTabControls {
    /// The width of the tab's content, in points, which the window of the tab follows.
    static let width: CGFloat = 760
    /// The height of the tab's content, in points: the room the two lists grow in with the rows they hold.
    static let height: CGFloat = 470

    /// The margin the tab keeps at every edge of its content, in points.
    private static let margin: CGFloat = 20
    /// The gap between two columns of the tab, in points.
    private static let columnGap: CGFloat = 16
    /// The gap between two rows of the tab, in points.
    private static let rowGap: CGFloat = 8
    /// The room the status line leaves above the bottom row, in points.
    private static let bottomGap: CGFloat = 12
    /// The gap between two buttons of one row, in points.
    private static let buttonGap: CGFloat = 6
    /// The least height a list grows to, in points, so a short list still leaves room to drop into.
    private static let minimumListHeight: CGFloat = 200
    /// The height the status line keeps, empty included, in points, so nothing moves under it when a message
    /// arrives or goes.
    private static let statusHeight: CGFloat = 22
    /// The side of an SF Symbol of the tab, in points: the arrows of the two move buttons and the warning
    /// symbol of the status line share it, so every picture of the tab reads at one size.
    private static let symbolSide: CGFloat = 11
    /// The gap between the warning symbol and the text of the status line, in points.
    private static let statusIconGap: CGFloat = 6
    /// The point size of the text of the status line.
    private static let statusTextSize: CGFloat = 11

    /// The view of the whole tab, which the view controller of the tab takes as its own.
    let view: NSView
    /// The pane of `list`: the Displayed list or the Hidden list.
    func pane(for list: FunctionsDropList) -> FunctionsListPane {
        switch list {
        case .displayed:
            return displayed
        case .hidden:
            return hidden
        }
    }
    /// The groups column, with the header, the source list of the groups and the space the group controls of
    /// a later lane keep free.
    let groupList = FunctionsGroupList()
    /// The Displayed list: the items of the shown group in bar order.
    let displayed: FunctionsListPane
    /// The Hidden list: what the popup offers for the shown group, with its headings and its messages.
    let hidden: FunctionsListPane
    /// The search box in the header row of the Hidden list, which filters the list as the user types.
    let search: FunctionsSearchField
    /// A clear button with no size that holds Command-F, which focuses the search box while the tab is shown.
    let findButton = NSButton(title: "", target: nil, action: nil)
    /// The row of the buttons of the Displayed list, under that list.
    let buttonRow = NSStackView()
    /// The button that takes the item the Displayed list holds selected out of the bar.
    let hideButton = NSButton(title: "Hide →", target: nil, action: nil)
    /// The button that moves the selected Displayed row one place up.
    let upButton = NSButton(title: "", target: nil, action: nil)
    /// The button that moves the selected Displayed row one place down.
    let downButton = NSButton(title: "", target: nil, action: nil)
    /// The button that puts the prebuilt items of the shown group back.
    let resetButton = NSButton(title: "Reset Group", target: nil, action: nil)
    /// The row under the lists that holds the controls of the one selected item.
    let selectedItemRow = FunctionsSelectedItemRow()
    /// The button that places the entry the Hidden list holds selected on the shown group.
    let showButton = NSButton(title: "← Show", target: nil, action: nil)
    /// The button that opens the button sheet for a new button, after Show on the Hidden row. Command-N
    /// is its key equivalent, so it works while the tab is shown.
    let newButton = NSButton(title: ButtonSheetWords.newButtonTitle, target: nil, action: nil)
    /// The button that opens the button sheet for the selected user-built button, after New Button....
    let editButton = NSButton(title: ButtonSheetWords.editButtonTitle, target: nil, action: nil)
    /// The row under the Hidden list that holds Show, New Button... and Edit..., on one line.
    let hiddenButtonRow = NSStackView()
    /// The status line: the warning symbol, the text and the one button, all on one row of a fixed height.
    let statusRow = NSView()
    /// The bottom row, which holds Revert and Save at its right end.
    let bottomRow = NSStackView()
    /// The button that puts the draft back to what config.json holds.
    let revertButton = NSButton(title: "Revert", target: nil, action: nil)
    /// The button that writes the draft to config.json. It carries the Return key, so it is the default
    /// button of the window.
    let saveButton = NSButton(title: "Save", target: nil, action: nil)
    /// The warning symbol of the status line, shown by the states that carry a warning.
    private let statusIcon = NSImageView()
    /// The text of the status line.
    private let statusLabel = NSTextField(labelWithString: "")
    /// The one button of the status line, hidden while the state it shows carries no button.
    private let statusButton = NSButton(title: "", target: nil, action: nil)

    /// Builds every view of the tab, gives the buttons and the status line their look, and lays the whole tab
    /// out. The view controller of the tab takes `view` and sets no constraint of its own. `pendingPicture` gives
    /// the two lists the pictures the draft holds before Save.
    init(pendingPicture: @escaping (String) -> CGImage?) {
        view = NSView()
        displayed = FunctionsListPane(
            list: .displayed, title: "Displayed (left to right)", accessibilityName: "Displayed items",
            pendingPicture: pendingPicture)
        let search = FunctionsSearchField(frame: .zero)
        self.search = search
        hidden = FunctionsListPane(
            list: .hidden, title: "Hidden", accessibilityName: "Hidden items", pendingPicture: pendingPicture,
            headerAccessory: search)
        prepareSearch()
        prepareButtons()
        prepareStatusLine()
        buildRows()
        buildLayout()
        prepareFindButton()
    }

    /// The look and the words of the search box: the small size of the tab's controls, the placeholder "Search" and
    /// the accessible name "Search hidden items".
    private func prepareSearch() {
        search.controlSize = .small
        search.placeholderString = "Search"
        search.setAccessibilityLabel("Search hidden items")
    }

    /// Command-F focuses the search box. The button that holds the key draws nothing and takes no click, so the key
    /// is its only work.
    private func prepareFindButton() {
        findButton.keyEquivalent = "f"
        findButton.keyEquivalentModifierMask = [.command]
        findButton.alphaValue = 0
        findButton.setAccessibilityElement(false)
        findButton.frame = .zero
        view.addSubview(findButton)
    }

    /// The words, the colour and the warning symbol of the status line. The row keeps its height whatever it
    /// shows, so a message arriving or going moves nothing under it, and the symbol takes the colour of the
    /// text, so one state reads in one colour.
    func setStatus(text: String, color: NSColor, showsIcon: Bool) {
        statusLabel.stringValue = text
        statusLabel.textColor = color
        statusIcon.isHidden = !showsIcon
        statusIcon.contentTintColor = color
    }

    /// The one button of the status line: `title` with the action `action` on `target`, and hidden while
    /// `title` is empty, which is how a state with no button of its own reads. The view controller owns both
    /// the words and what the button does, so it sets them here.
    func setActionButton(title: String, target: AnyObject?, action: Selector?) {
        statusButton.isHidden = title.isEmpty
        statusButton.title = title
        statusButton.target = target
        statusButton.action = action
    }

    /// The look every button of the tab wears: the rounded bezel and the small size of a button that
    /// stands in a row of the tab, the arrow symbols of the two move buttons with the same words as their
    /// tooltip and as their accessible label, and the Return key of Save, which makes it the default button.
    private func prepareButtons() {
        let buttons: [NSButton] = [
            hideButton, upButton, downButton, resetButton, showButton, newButton, editButton, revertButton,
            saveButton
        ]
        for button in buttons {
            button.bezelStyle = .rounded
            button.controlSize = .small
        }
        hideButton.setAccessibilityLabel("Hide")
        showButton.setAccessibilityLabel("Show")
        prepareArrow(upButton, name: "Move Up", symbol: "arrow.up")
        prepareArrow(downButton, name: "Move Down", symbol: "arrow.down")
        newButton.toolTip = ButtonSheetWords.newButtonTooltip
        newButton.keyEquivalent = "n"
        newButton.keyEquivalentModifierMask = [.command]
        saveButton.keyEquivalent = "\r"
    }

    /// One of the two move buttons: the arrow as its whole face, and the same words as its tooltip and as its
    /// accessible label, since an arrow says nothing to a reader who cannot see it.
    private func prepareArrow(_ button: NSButton, name: String, symbol: String) {
        button.image = Self.symbol(named: symbol, description: name)
        button.imagePosition = .imageOnly
        button.toolTip = name
        button.setAccessibilityLabel(name)
    }

    /// The status line: the text in one line that is cut before the button it leaves, the warning symbol in a
    /// slot of its own that keeps its room whether or not the symbol shows, so the text never jumps, and the
    /// button at the right end.
    private func prepareStatusLine() {
        statusLabel.font = NSFont.systemFont(ofSize: Self.statusTextSize)
        statusLabel.maximumNumberOfLines = 1
        statusLabel.lineBreakMode = .byTruncatingTail
        statusLabel.setContentHuggingPriority(.defaultLow, for: .horizontal)
        statusLabel.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        statusIcon.image = Self.symbol(named: "exclamationmark.triangle", description: "Warning")
        statusIcon.isHidden = true
        statusButton.bezelStyle = .rounded
        statusButton.controlSize = .small
        statusButton.isHidden = true
    }

    /// The rows that hold more than one view: the buttons of the Displayed list, the buttons of the Hidden
    /// list, the status line, and the bottom row, whose empty leading view pushes Revert and Save to the right
    /// end.
    private func buildRows() {
        fill(buttonRow, with: [hideButton, upButton, downButton, resetButton])
        fill(hiddenButtonRow, with: [showButton, newButton, editButton])
        buildStatusRow()
        let spacer = NSView()
        spacer.setContentHuggingPriority(.defaultLow, for: .horizontal)
        fill(bottomRow, with: [spacer, revertButton, saveButton])
    }

    /// One row of buttons: the views in order, spaced by the gap a row keeps and aligned on their centres, so
    /// a button of another height does not move its neighbours.
    private func fill(_ row: NSStackView, with views: [NSView]) {
        row.orientation = .horizontal
        row.spacing = Self.buttonGap
        row.alignment = .centerY
        for arranged in views {
            row.addArrangedSubview(arranged)
        }
    }

    /// The three parts of the status line and their constraints. The text gives way before the button, which
    /// keeps the width it needs, so a long message is cut and the button stays whole.
    private func buildStatusRow() {
        let parts: [NSView] = [statusIcon, statusLabel, statusButton]
        for part in parts {
            part.translatesAutoresizingMaskIntoConstraints = false
            statusRow.addSubview(part)
        }
        NSLayoutConstraint.activate([
            statusIcon.leadingAnchor.constraint(equalTo: statusRow.leadingAnchor),
            statusIcon.centerYAnchor.constraint(equalTo: statusRow.centerYAnchor),
            statusIcon.widthAnchor.constraint(equalToConstant: Self.symbolSide),
            statusIcon.heightAnchor.constraint(equalToConstant: Self.symbolSide),
            statusLabel.leadingAnchor.constraint(
                equalTo: statusIcon.trailingAnchor, constant: Self.statusIconGap),
            statusLabel.centerYAnchor.constraint(equalTo: statusRow.centerYAnchor),
            statusLabel.trailingAnchor.constraint(
                lessThanOrEqualTo: statusButton.leadingAnchor, constant: -Self.buttonGap),
            statusButton.trailingAnchor.constraint(equalTo: statusRow.trailingAnchor),
            statusButton.centerYAnchor.constraint(equalTo: statusRow.centerYAnchor)
        ])
    }

    /// Puts the whole tab together inside its margins: the groups column and the two lists on the top, the
    /// buttons of the Displayed list and the Show button under them, the row of the selected item under the
    /// buttons, the status line under all of them at the full width of the tab, and the bottom row last.
    private func buildLayout() {
        let rows: [NSView] = [
            groupList, displayed, hidden, buttonRow, hiddenButtonRow, selectedItemRow, statusRow, bottomRow
        ]
        for row in rows {
            row.translatesAutoresizingMaskIntoConstraints = false
            view.addSubview(row)
        }
        NSLayoutConstraint.activate([
            groupList.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: Self.margin),
            groupList.topAnchor.constraint(equalTo: view.topAnchor, constant: Self.margin),
            groupList.bottomAnchor.constraint(equalTo: displayed.bottomAnchor),
            displayed.leadingAnchor.constraint(equalTo: groupList.trailingAnchor, constant: Self.columnGap),
            displayed.topAnchor.constraint(equalTo: view.topAnchor, constant: Self.margin),
            displayed.heightAnchor.constraint(greaterThanOrEqualToConstant: Self.minimumListHeight),
            hidden.leadingAnchor.constraint(equalTo: displayed.trailingAnchor, constant: Self.columnGap),
            hidden.topAnchor.constraint(equalTo: displayed.topAnchor),
            hidden.heightAnchor.constraint(equalTo: displayed.heightAnchor),
            hidden.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -Self.margin),
            displayed.widthAnchor.constraint(equalTo: hidden.widthAnchor)
        ])
        buildListRows()
        buildBottomRows()
    }

    /// The rows under the two lists: the four buttons of the Displayed list under that list, the Show, New
    /// Button... and Edit... buttons under the Hidden one on the same line, the row of the selected item under
    /// the buttons, and the status line under all of them.
    private func buildListRows() {
        NSLayoutConstraint.activate([
            buttonRow.leadingAnchor.constraint(equalTo: displayed.leadingAnchor),
            buttonRow.trailingAnchor.constraint(lessThanOrEqualTo: displayed.trailingAnchor),
            buttonRow.topAnchor.constraint(equalTo: displayed.bottomAnchor, constant: Self.rowGap),
            hiddenButtonRow.leadingAnchor.constraint(equalTo: hidden.leadingAnchor),
            hiddenButtonRow.centerYAnchor.constraint(equalTo: buttonRow.centerYAnchor),
            hiddenButtonRow.trailingAnchor.constraint(lessThanOrEqualTo: hidden.trailingAnchor),
            selectedItemRow.leadingAnchor.constraint(equalTo: displayed.leadingAnchor),
            selectedItemRow.trailingAnchor.constraint(equalTo: displayed.trailingAnchor),
            selectedItemRow.topAnchor.constraint(equalTo: buttonRow.bottomAnchor, constant: Self.rowGap),
            statusRow.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: Self.margin),
            statusRow.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -Self.margin),
            statusRow.topAnchor.constraint(equalTo: selectedItemRow.bottomAnchor, constant: Self.rowGap)
        ])
    }

    /// The status line and the bottom row: the status line keeps its fixed height, and the two buttons at the
    /// bottom sit at its right end with the tab's margin below them, which is what fixes the height of the
    /// tab.
    private func buildBottomRows() {
        NSLayoutConstraint.activate([
            statusRow.heightAnchor.constraint(equalToConstant: Self.statusHeight),
            bottomRow.leadingAnchor.constraint(equalTo: statusRow.leadingAnchor),
            bottomRow.trailingAnchor.constraint(equalTo: statusRow.trailingAnchor),
            bottomRow.topAnchor.constraint(equalTo: statusRow.bottomAnchor, constant: Self.bottomGap),
            bottomRow.bottomAnchor.constraint(equalTo: view.bottomAnchor, constant: -Self.margin)
        ])
    }

    /// The SF Symbol `name` as a template image of the size every symbol of the tab is drawn at, so it takes
    /// the colour of the view that shows it, or nil when the system knows no such symbol, which leaves the
    /// view blank rather than wrong.
    private static func symbol(named name: String, description: String) -> NSImage? {
        guard let image = NSImage(systemSymbolName: name, accessibilityDescription: description) else {
            return nil
        }
        let configuration = NSImage.SymbolConfiguration(pointSize: Self.symbolSide, weight: .regular)
        let sized = image.withSymbolConfiguration(configuration) ?? image
        sized.isTemplate = true
        return sized
    }
}
