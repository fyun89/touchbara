import AppKit
import TouchbaraCore

/// The row of group controls under the Groups list: the add control (+), the remove control (-) and the action menu
/// (an ellipsis pop-up) with Rename, Change Icon and one Restore entry per prebuilt group the draft does not hold. The
/// list gives the row the 24 pt strip it reserves, so the controls cannot move the list. While a refused name is being
/// edited, the row shows that name's note in place of the controls, with a warning symbol, and the controls come back
/// when the note goes. The row holds no rule of its own: enabled states, tooltips and restore entries come from
/// `GroupControls`, and a press only reports its intent through a closure. Until the tab gives it controls, the row
/// shows nothing. Main thread only.
final class FunctionsGroupFooter: NSView {
    /// The label of the add control: its accessible label, and its tooltip while the list has room for a group.
    private static let addLabel = "Add Group"
    /// The label of the remove control: its accessible label, and its tooltip while a group may go.
    private static let removeLabel = "Remove Group"
    /// The label of the action menu: its accessible label and its tooltip.
    private static let actionsLabel = "Group Actions"
    /// The title of the Rename entry of the action menu.
    private static let renameTitle = "Rename"
    /// The title of the Change Icon entry of the action menu.
    private static let changeIconTitle = "Change Icon"
    /// The gap between two controls of the row, in points.
    private static let controlGap: CGFloat = 6
    /// The side of the symbols of the three controls, in points: the size of the arrows of the tab's buttons.
    private static let symbolSide: CGFloat = 11
    /// The gap between the warning symbol and the note, in points.
    private static let noteGap: CGFloat = 4
    /// The size of the note's words, in points, small enough that a sentence fits the strip in two lines.
    private static let noteFont = NSFont.systemFont(ofSize: 10)

    /// Called when the add control is pressed.
    var onAdd: (() -> Void)?
    /// Called when the remove control is pressed. The list names the selected group.
    var onRemove: (() -> Void)?
    /// Called when Rename is picked. The list names the selected group.
    var onRename: (() -> Void)?
    /// Called when Change Icon is picked. The list names the selected group.
    var onChangeIcon: (() -> Void)?
    /// Called when a Restore entry is picked, with the id of the prebuilt group it puts back.
    var onRestore: ((GroupID) -> Void)?

    /// The add control: a plus sign in a small rounded button.
    private let addButton = NSButton(title: "", target: nil, action: nil)
    /// The remove control: a minus sign in a small rounded button.
    private let removeButton = NSButton(title: "", target: nil, action: nil)
    /// The action menu: a pull-down with an ellipsis as its face, whose items are the entries of the menu.
    private let actionMenu = NSPopUpButton(frame: .zero, pullsDown: true)
    /// The warning symbol in front of a note.
    private let noteSymbol = NSImageView()
    /// The note of a refused name, in two lines at most.
    private let noteLabel = NSTextField(wrappingLabelWithString: "")
    /// True once the tab has given the footer its controls. Until then the controls stay hidden.
    private var hasControls = false
    /// The note on show, or nil when none is.
    private var note: String?

    /// Builds the three controls and the note with their symbols, labels and actions, and lays them out from the
    /// leading edge. They start hidden, until `update` gives them the controls of the tab.
    init() {
        super.init(frame: .zero)
        prepare(addButton, symbol: "plus", label: Self.addLabel, action: #selector(addPressed))
        prepare(removeButton, symbol: "minus", label: Self.removeLabel, action: #selector(removePressed))
        prepareActionMenu()
        prepareNote()
        buildLayout()
        update(nil, canEditSelected: false)
    }

    /// The footer is created in code only.
    required init?(coder: NSCoder) {
        fatalError("FunctionsGroupFooter is created in code only")
    }

    /// Sets the three controls from `controls`, or hides all of them when it is nil, so the row shows nothing. The add
    /// and remove controls take their enabled state and tooltip from `controls`, and each restore entry takes its own
    /// from its `RestorableGroup`. Rename and Change Icon need a selected group the reader may edit, which
    /// `GroupControls` does not say, so `canEditSelected` carries that answer from the list.
    func update(_ controls: GroupControls?, canEditSelected: Bool) {
        hasControls = controls != nil
        refreshVisibility()
        addButton.isEnabled = controls?.canAdd ?? false
        addButton.toolTip = controls?.addTooltip ?? Self.addLabel
        removeButton.isEnabled = controls?.canRemove ?? false
        removeButton.toolTip = controls?.removeTooltip ?? Self.removeLabel
        rebuildMenu(restorable: controls?.restorable ?? [], canEditSelected: canEditSelected)
    }

    /// Shows `text` as the note of the row, in place of the three controls, which come back when the note goes. A nil
    /// text takes the note away.
    func showNote(_ text: String?) {
        note = text
        noteLabel.stringValue = text ?? ""
        refreshVisibility()
    }

    /// The three controls of the row in the order the Tab key follows them: Add, Remove and the action menu. The list
    /// hands them to the tab, which puts them into the key view loop after the groups table.
    var focusableControls: [NSView] {
        [addButton, removeButton, actionMenu]
    }

    /// Shows the controls when the tab has given them and no note stands, and the note while one stands.
    private func refreshVisibility() {
        let showsControls = hasControls && note == nil
        for control in [addButton, removeButton, actionMenu] as [NSView] {
            control.isHidden = !showsControls
        }
        noteSymbol.isHidden = note == nil
        noteLabel.isHidden = note == nil
    }

    /// Gives one of the two plus and minus controls its symbol, its accessible label, its tooltip until the tab says
    /// otherwise, and its action on the footer.
    private func prepare(_ button: NSButton, symbol: String, label: String, action: Selector) {
        button.bezelStyle = .rounded
        button.controlSize = .small
        button.image = Self.symbolImage(named: symbol, description: label)
        button.imagePosition = .imageOnly
        button.target = self
        button.action = action
        button.setAccessibilityLabel(label)
        button.toolTip = label
    }

    /// The action menu is a pull-down with its own image as the face. Its title is not taken from its first item, so
    /// every item of the menu is drawn when it opens.
    private func prepareActionMenu() {
        actionMenu.usesItemFromMenu = false
        actionMenu.image = Self.symbolImage(named: "ellipsis", description: Self.actionsLabel)
        actionMenu.imagePosition = .imageOnly
        actionMenu.bezelStyle = .rounded
        actionMenu.controlSize = .small
        actionMenu.setAccessibilityLabel(Self.actionsLabel)
        actionMenu.toolTip = Self.actionsLabel
    }

    /// Gives the note its warning symbol and its words in the colour of a failure. Both stay hidden until a note
    /// stands.
    private func prepareNote() {
        noteSymbol.image = Self.symbolImage(named: "exclamationmark.triangle", description: "Warning")
        noteSymbol.contentTintColor = .systemRed
        noteLabel.font = Self.noteFont
        noteLabel.textColor = .systemRed
        noteLabel.maximumNumberOfLines = 2
        noteLabel.lineBreakMode = .byWordWrapping
    }

    /// Rebuilds the menu: Rename and Change Icon, then, after a separator and only while a prebuilt group is missing,
    /// one Restore entry per restorable group. The pop-up is enabled while one of its entries is.
    private func rebuildMenu(restorable: [RestorableGroup], canEditSelected: Bool) {
        guard let menu = actionMenu.menu else { return }
        menu.removeAllItems()
        menu.autoenablesItems = false
        menu.addItem(entry(Self.renameTitle, isEnabled: canEditSelected, action: #selector(renamePressed)))
        menu.addItem(
            entry(Self.changeIconTitle, isEnabled: canEditSelected, action: #selector(changeIconPressed)))
        if !restorable.isEmpty {
            menu.addItem(.separator())
        }
        for group in restorable {
            menu.addItem(restoreEntry(for: group))
        }
        actionMenu.isEnabled = canEditSelected || restorable.contains { $0.isEnabled }
    }

    /// One entry of the action menu, which sends `action` to the footer.
    private func entry(_ title: String, isEnabled: Bool, action: Selector) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: "")
        item.target = self
        item.isEnabled = isEnabled
        return item
    }

    /// The Restore entry of a prebuilt group the draft does not hold. It carries the id of the group it puts back,
    /// and when `GroupControls` gives a reason it is disabled with that reason as its tooltip.
    private func restoreEntry(for restorable: RestorableGroup) -> NSMenuItem {
        let item = entry(
            "Restore \(restorable.group.name)", isEnabled: restorable.isEnabled,
            action: #selector(restorePressed(_:)))
        item.representedObject = restorable.group.id
        item.toolTip = restorable.tooltip
        return item
    }

    /// Lays the three controls out in a row from the leading edge, each centred in the height of the footer, and the
    /// note from the same edge, so a note takes the strip the controls leave.
    private func buildLayout() {
        for control in [addButton, removeButton, actionMenu, noteSymbol, noteLabel] as [NSView] {
            control.translatesAutoresizingMaskIntoConstraints = false
            addSubview(control)
        }
        NSLayoutConstraint.activate([
            addButton.leadingAnchor.constraint(equalTo: leadingAnchor),
            addButton.centerYAnchor.constraint(equalTo: centerYAnchor),
            removeButton.leadingAnchor.constraint(
                equalTo: addButton.trailingAnchor, constant: Self.controlGap),
            removeButton.centerYAnchor.constraint(equalTo: centerYAnchor),
            actionMenu.leadingAnchor.constraint(
                equalTo: removeButton.trailingAnchor, constant: Self.controlGap),
            actionMenu.centerYAnchor.constraint(equalTo: centerYAnchor),
            noteSymbol.leadingAnchor.constraint(equalTo: leadingAnchor),
            noteSymbol.centerYAnchor.constraint(equalTo: centerYAnchor),
            noteLabel.leadingAnchor.constraint(equalTo: noteSymbol.trailingAnchor, constant: Self.noteGap),
            noteLabel.trailingAnchor.constraint(equalTo: trailingAnchor),
            noteLabel.centerYAnchor.constraint(equalTo: centerYAnchor),
            noteLabel.topAnchor.constraint(greaterThanOrEqualTo: topAnchor),
            noteLabel.bottomAnchor.constraint(lessThanOrEqualTo: bottomAnchor)
        ])
    }

    /// The SF Symbol `name` as a template image of the size the row's symbols share, so it takes the colour of the
    /// control that shows it, or nil when the system knows no such symbol.
    private static func symbolImage(named name: String, description: String) -> NSImage? {
        GroupSymbolImage.template(named: name, pointSize: symbolSide, description: description)
    }

    /// The add control was pressed.
    @objc private func addPressed() {
        onAdd?()
    }

    /// The remove control was pressed.
    @objc private func removePressed() {
        onRemove?()
    }

    /// Rename was picked.
    @objc private func renamePressed() {
        onRename?()
    }

    /// Change Icon was picked.
    @objc private func changeIconPressed() {
        onChangeIcon?()
    }

    /// A Restore entry was picked: the entry carries the id of the group it puts back.
    @objc private func restorePressed(_ sender: NSMenuItem) {
        guard let id = sender.representedObject as? GroupID else { return }
        onRestore?(id)
    }
}
