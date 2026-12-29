import AppKit
import TouchbaraCore

/// Every view of the button sheet, built and laid out here: the form in its 460 pt width, the label column, the
/// captions, the note line and the buttons. The class takes no decision: `ButtonSheetController` asks the pure rules of
/// Core and sets, on the views named here, only what those rules answer. The whole sheet is a drop target for an app
/// dragged from Finder, which the controller answers. Main thread only.
final class ButtonSheetControls {
    /// The width of the sheet, in points.
    static let width: CGFloat = 460
    /// The margin the sheet keeps at every edge, in points.
    private static let margin: CGFloat = 20
    /// The width of the label column, in points, whose labels are right aligned.
    private static let labelWidth: CGFloat = 90
    /// The gap between the label column and the controls, in points.
    private static let labelGap: CGFloat = 8
    /// The gap between two rows of the form, in points.
    private static let rowGap: CGFloat = 8
    /// The width of the controls column: the sheet's width less both margins and the label column.
    private static let controlWidth: CGFloat = width - 2 * margin - labelWidth - labelGap
    /// The width of the column that indents the rows without a label, so they line up with the controls.
    private static let indent: CGFloat = labelWidth + labelGap
    /// The point size of the captions, the note and the copies caption.
    private static let captionSize: CGFloat = 11
    /// The side of the app icon of the App row, in points.
    static let appIconSide: CGFloat = 16
    /// The side of a symbol beside a line of words, and the gap after it (the note and the warning line).
    private static let symbolSide: CGFloat = 14
    private static let symbolGap: CGFloat = 4

    /// The view of the whole sheet, which the sheet window takes as its content and which takes an app dropped on it.
    let view = ButtonSheetDropView()
    /// The bold title of the sheet, "New Button" or "Edit Button".
    private let titleLabel = NSTextField(labelWithString: "")
    /// The Type pop-up, which lists the kinds of this build.
    let typePopUp = NSPopUpButton(frame: .zero, pullsDown: false)
    /// The app's icon in the App row, hidden while no app is chosen.
    private let appIconView = NSImageView()
    /// The name of the chosen app, read-only, with the placeholder "No app chosen" while none is chosen.
    private let appNameField = NSTextField(string: "")
    /// The Choose… button of the App row, which opens the open panel for an app.
    let chooseAppButton = NSButton(title: ButtonSheetWords.chooseAppTitle, target: nil, action: nil)
    /// The Address field of the Open Website row.
    let addressField = NSTextField(string: "")
    /// The recorder of the Send Shortcut row.
    let recorder = ShortcutRecorderField(shortcut: nil)
    /// The two captions under the recorder, 11 pt in the secondary colour.
    private let captionLabels = [
        NSTextField(labelWithString: ButtonSheetWords.shortcutCaption),
        NSTextField(labelWithString: ButtonSheetWords.keysGoToFrontApp)
    ]
    /// The warning line under the captions, shown while Accessibility is missing: its symbol and words, then the Open
    /// Settings link, which a click opens.
    private let accessibilityWarningIcon = NSImageView()
    private let accessibilityWarningWords = NSTextField(
        labelWithString: ButtonSheetWords.accessibilityMissing)
    let accessibilityButton = NSButton(title: ButtonSheetWords.openSettingsTitle, target: nil, action: nil)
    /// The Script row: the read-only name of the chosen file and its Choose… button.
    let scriptNameField = NSTextField(string: "")
    /// The file icon in front of the Script row's name, 16 pt, hidden while no file is chosen.
    private let scriptIconView = NSImageView()
    let chooseScriptButton = NSButton(title: ScriptRowWords.chooseTitle, target: nil, action: nil)
    /// The caption under the Script row, 11 pt in the secondary colour.
    private let scriptCaptionLabel = NSTextField(labelWithString: ScriptRowWords.caption)
    /// The warning under the caption while script buttons are off: its symbol and words, then the Turn On… link.
    private let scriptOffIcon = NSImageView()
    private let scriptOffWords = NSTextField(labelWithString: ScriptRowWords.offWarning)
    let turnOnButton = NSButton(title: ScriptRowWords.turnOnTitle, target: nil, action: nil)
    private let scriptRow = NSStackView()
    private let scriptCaptionRow = NSStackView()
    private let scriptOffRow = NSStackView()
    /// The Title field, which cuts what is typed at the limit.
    let titleField = NSTextField(string: "")
    /// The Icon row's button: it shows the current icon with its chevron, and a press opens the icon popover.
    let iconPopUp = IconPopUpButton(frame: .zero, pullsDown: false)
    /// The preview strip of the one button the sheet makes.
    let preview = ButtonSheetPreview()
    /// The warning symbol in front of the note line, shown with a note.
    private let noteIcon = NSImageView()
    /// The one note line, in red, which is empty while no note stands, so that the line keeps its height.
    private let noteLabel = NSTextField(wrappingLabelWithString: "")
    /// The copies caption of an edit on two or more groups.
    private let copiesLabel = NSTextField(wrappingLabelWithString: "")
    /// Delete Button…, which only an edit shows.
    let deleteButton = NSButton(title: ButtonSheetWords.deleteButtonTitle, target: nil, action: nil)
    /// Cancel, which Esc presses too.
    let cancelButton = NSButton(title: ButtonSheetWords.cancelTitle, target: nil, action: nil)
    /// Add for a new button and OK for an edit: the default button, which Return presses.
    let confirmButton = NSButton(title: ButtonSheetWords.addTitle, target: nil, action: nil)

    /// The rows that show only for some states, so the sheet can hide each as a whole.
    private let appRow = NSStackView()
    private let addressRow = NSStackView()
    private let shortcutRow = NSStackView()
    private let captionRow = NSStackView()
    private let accessibilityRow = NSStackView()
    private let copiesRow = NSStackView()
    /// The lines of the form. Each holds a row with its label, indent or caption, so the sheet hides the whole line
    /// when that part has nothing to show, and not only the control inside it.
    private lazy var appLine = labeled(ButtonSheetWords.appLabel, appRow)
    private lazy var addressLine = labeled(ButtonSheetWords.addressLabel, addressRow)
    private lazy var shortcutLine = labeled(ButtonSheetWords.shortcutLabel, shortcutRow)
    private lazy var captionLine = indented(captionRow)
    private lazy var accessibilityLine = indented(accessibilityRow)
    private lazy var copiesLine = indented(copiesRow)
    private lazy var scriptLine = labeled(ScriptRowWords.label, scriptRow)
    private lazy var scriptCaptionLine = indented(scriptCaptionRow)
    private lazy var scriptOffLine = indented(scriptOffRow)

    /// Builds every view of the sheet with its look and its words, then lays the form out in the sheet's width.
    init() {
        prepareControls()
        buildRows()
        buildLayout()
    }

    /// Shows the one target row `target` names and hides the other two. A nil target shows none.
    func showTarget(_ target: ButtonSheetTarget?) {
        appLine.isHidden = target != .app
        addressLine.isHidden = target != .address
        shortcutLine.isHidden = target != .shortcut
        captionLine.isHidden = target != .shortcut
        scriptLine.isHidden = target != .script
        scriptCaptionLine.isHidden = target != .script
    }

    /// Sets the Script row's icon and name to the file of `path`: the file's icon, and its file name with the full path
    /// as the tooltip. An empty `path` shows the placeholder and no icon.
    func setScriptPath(_ path: String) {
        scriptNameField.stringValue = path.isEmpty ? "" : ButtonNames.scriptFileName(path)
        scriptNameField.toolTip = path.isEmpty ? nil : path
        scriptIconView.image = path.isEmpty ? nil : scriptFileIcon(atPath: path)
        scriptIconView.isHidden = scriptIconView.image == nil
    }

    /// Shows the off warning under the caption, or hides it.
    func showScriptOffWarning(_ shows: Bool) {
        scriptOffLine.isHidden = !shows
    }

    /// Shows the warning line under the captions, or hides it.
    func showAccessibilityWarning(_ shows: Bool) {
        accessibilityLine.isHidden = !shows
    }

    /// Shows the copies caption with `text`, or hides it when `text` is nil.
    func setCopiesCaption(_ text: String?) {
        copiesLabel.stringValue = text ?? ""
        copiesLine.isHidden = text == nil
    }

    /// Sets the one note line: the words in red with the warning symbol, or nothing while no note stands.
    func setNote(_ text: String?) {
        noteLabel.stringValue = text ?? ""
        noteIcon.isHidden = text == nil
    }

    /// Sets the title of the sheet and its Add or OK button for `isEdit`, and shows the Delete button only when
    /// `showsDelete` says so. Both come from the rule's answers, so the view holds no rule of its own.
    func setMode(isEdit: Bool, showsDelete: Bool) {
        titleLabel.stringValue = isEdit ? ButtonSheetWords.editTitle : ButtonSheetWords.newTitle
        deleteButton.isHidden = !showsDelete
        confirmButton.title = isEdit ? ButtonSheetWords.okTitle : ButtonSheetWords.addTitle
    }

    /// Sets the App row to the app's name and icon, or to the placeholder and no icon while no app is chosen.
    func setApp(name: String?, icon: NSImage?) {
        appNameField.stringValue = name ?? ""
        appIconView.image = icon
        appIconView.isHidden = icon == nil
    }

    /// Sets the Icon row to show the current icon, its image alone, or its readable name when it has no image, and names
    /// the row "Icon, <name>" for VoiceOver. The row stays enabled: a press opens the icon popover.
    func setIcon(name: String, image: NSImage?) {
        iconPopUp.removeAllItems()
        iconPopUp.addItem(withTitle: image == nil ? name : "")
        iconPopUp.item(at: 0)?.image = image
        iconPopUp.setAccessibilityLabel("\(ButtonSheetWords.iconLabel), \(name)")
    }

    /// Selects the kind at `index` of the Type pop-up.
    func selectType(at index: Int) {
        typePopUp.selectItem(at: index)
    }

    /// Sets the Add or OK button's enablement, which the rule answers.
    func setConfirmEnabled(_ enabled: Bool) {
        confirmButton.isEnabled = enabled
    }

    /// Puts the Address and Title fields and the recorder to the words of the draft. A field is set only when it
    /// differs, so the caret stays where the user is typing.
    func setFieldValues(address: String, title: String, shortcut: ButtonShortcut?) {
        if addressField.stringValue != address {
            addressField.stringValue = address
        }
        if titleField.stringValue != title {
            titleField.stringValue = title
        }
        recorder.show(shortcut)
    }

    /// Prepares the buttons, fields and labels with their words, look and accessible names.
    private func prepareControls() {
        titleLabel.font = NSFont.boldSystemFont(ofSize: 13)
        prepareAppRow()
        prepareFields()
        prepareCaptions()
        prepareScriptRow()
        prepareButtons()
        prepareIconAndNote()
    }

    /// The App row's icon, read-only name field with its placeholder, and Choose… button.
    private func prepareAppRow() {
        appNameField.placeholderString = ButtonSheetWords.noAppChosen
        appNameField.isEditable = false
        appNameField.isBezeled = true
        appNameField.bezelStyle = .roundedBezel
        appNameField.setAccessibilityLabel(ButtonSheetWords.appLabel)
        appNameField.setContentHuggingPriority(.defaultLow, for: .horizontal)
        appIconView.imageScaling = .scaleProportionallyUpOrDown
        chooseAppButton.bezelStyle = .rounded
        chooseAppButton.controlSize = .small
        chooseAppButton.setAccessibilityLabel(ButtonSheetWords.chooseAppName)
    }

    /// The Script row's name field and Choose… button, its caption and the off warning under it.
    /// The caption and the warning are the stacks the layout shows for a Run Script draft only.
    private func prepareScriptRow() {
        scriptNameField.placeholderString = ScriptRowWords.noScript
        scriptNameField.isEditable = false
        scriptNameField.isBezeled = true
        scriptNameField.bezelStyle = .roundedBezel
        scriptNameField.setAccessibilityLabel(ScriptRowWords.label)
        scriptNameField.setContentHuggingPriority(.defaultLow, for: .horizontal)
        chooseScriptButton.bezelStyle = .rounded
        chooseScriptButton.controlSize = .small
        chooseScriptButton.setAccessibilityLabel(ScriptRowWords.chooseName)
        scriptCaptionLabel.font = .systemFont(ofSize: Self.captionSize)
        scriptCaptionLabel.textColor = .secondaryLabelColor
        scriptOffIcon.image = SymbolImage.make(
            named: "exclamationmark.triangle", description: ScriptRowWords.offWarning)
        scriptOffWords.font = .systemFont(ofSize: Self.captionSize)
        turnOnButton.isBordered = false
        turnOnButton.contentTintColor = .linkColor
        scriptIconView.imageScaling = .scaleProportionallyUpOrDown
        scriptIconView.translatesAutoresizingMaskIntoConstraints = false
        scriptIconView.widthAnchor.constraint(equalToConstant: Self.appIconSide).isActive = true
        scriptIconView.heightAnchor.constraint(equalToConstant: Self.appIconSide).isActive = true
        scriptRow.setViews([scriptIconView, scriptNameField, chooseScriptButton], in: .leading)
        scriptRow.orientation = .horizontal
        scriptRow.alignment = .centerY
        scriptRow.spacing = 6
        scriptCaptionRow.setViews([scriptCaptionLabel], in: .leading)
        scriptCaptionRow.orientation = .vertical
        scriptCaptionRow.alignment = .leading
        scriptCaptionRow.spacing = 2
        scriptOffRow.setViews([scriptOffIcon, scriptOffWords, turnOnButton], in: .leading)
        scriptOffRow.orientation = .horizontal
        scriptOffRow.alignment = .centerY
        scriptOffRow.spacing = Self.symbolGap
    }

    /// The Type pop-up, the Address and Title fields, with their placeholder and accessible names.
    private func prepareFields() {
        typePopUp.setAccessibilityLabel(ButtonSheetWords.typeLabel)
        fillTypePopUp(ButtonSheetState.kinds)
        addressField.placeholderString = ButtonSheetWords.addressPlaceholder
        addressField.setAccessibilityLabel(ButtonSheetWords.webAddressName)
        titleField.setAccessibilityLabel(ButtonSheetWords.titleLabel)
    }

    /// Fills the Type pop-up with the words of `kinds`, in their order.
    private func fillTypePopUp(_ kinds: [ButtonType]) {
        typePopUp.removeAllItems()
        typePopUp.addItems(withTitles: kinds.map(\.title))
    }

    /// The captions under the recorder, and the warning line with its symbol and the existing words.
    private func prepareCaptions() {
        for caption in captionLabels {
            caption.font = NSFont.systemFont(ofSize: Self.captionSize)
            caption.textColor = .secondaryLabelColor
        }
        accessibilityWarningIcon.image = NSImage(
            systemSymbolName: "exclamationmark.triangle", accessibilityDescription: "Warning")
        accessibilityWarningIcon.contentTintColor = .systemRed
        accessibilityWarningWords.font = NSFont.systemFont(ofSize: Self.captionSize)
        accessibilityWarningWords.textColor = .systemRed
        accessibilityButton.isBordered = false
        accessibilityButton.attributedTitle = NSAttributedString(
            string: ButtonSheetWords.openSettingsTitle,
            attributes: [
                .font: NSFont.systemFont(ofSize: Self.captionSize), .foregroundColor: NSColor.linkColor
            ])
    }

    /// The three buttons of the foot: Delete at the left, Cancel and Add or OK at the right, with Esc on Cancel and
    /// Return on the default button.
    private func prepareButtons() {
        for button in [deleteButton, cancelButton, confirmButton] {
            button.bezelStyle = .rounded
        }
        deleteButton.setAccessibilityLabel(ButtonSheetWords.deleteButtonName)
        cancelButton.keyEquivalent = "\u{1b}"
        confirmButton.keyEquivalent = "\r"
    }

    /// The Icon pop-up's accessible name, the note's symbol and words, and the copies caption's look.
    private func prepareIconAndNote() {
        iconPopUp.setAccessibilityLabel(ButtonSheetWords.iconLabel)
        noteIcon.image = NSImage(
            systemSymbolName: "exclamationmark.triangle", accessibilityDescription: "Warning")
        noteIcon.contentTintColor = .systemRed
        noteLabel.font = NSFont.systemFont(ofSize: Self.captionSize)
        noteLabel.textColor = .systemRed
        noteLabel.preferredMaxLayoutWidth = Self.controlWidth - Self.symbolSide - Self.symbolGap
        copiesLabel.font = NSFont.systemFont(ofSize: Self.captionSize)
        copiesLabel.textColor = .secondaryLabelColor
        copiesLabel.preferredMaxLayoutWidth = Self.controlWidth
        for symbol in [noteIcon, accessibilityWarningIcon] {
            symbol.translatesAutoresizingMaskIntoConstraints = false
            symbol.widthAnchor.constraint(equalToConstant: Self.symbolSide).isActive = true
            symbol.heightAnchor.constraint(equalToConstant: Self.symbolSide).isActive = true
        }
    }

    /// Builds the rows that hold more than one view: the App row, the captions and the warning line, and the copies
    /// caption, which stacks its own views.
    private func buildRows() {
        appRow.setViews([appIconView, appNameField, chooseAppButton], in: .leading)
        appRow.orientation = .horizontal
        appRow.alignment = .centerY
        appRow.spacing = 6
        appIconView.translatesAutoresizingMaskIntoConstraints = false
        appIconView.widthAnchor.constraint(equalToConstant: Self.appIconSide).isActive = true
        appIconView.heightAnchor.constraint(equalToConstant: Self.appIconSide).isActive = true
        addressRow.setViews([addressField], in: .leading)
        shortcutRow.setViews([recorder], in: .leading)
        captionRow.setViews(captionLabels, in: .leading)
        accessibilityRow.setViews(
            [accessibilityWarningIcon, accessibilityWarningWords, accessibilityButton], in: .leading)
        accessibilityRow.orientation = .horizontal
        accessibilityRow.alignment = .centerY
        accessibilityRow.spacing = Self.symbolGap
        copiesRow.setViews([copiesLabel], in: .leading)
        for stack in [captionRow, copiesRow] {
            stack.orientation = .vertical
            stack.alignment = .leading
            stack.spacing = 2
        }
    }

    /// Lays the sheet out: the form inside its margins, with the title first, the rows in reading order and the buttons
    /// last, and the sheet's height that follows the rows it shows.
    private func buildLayout() {
        let rows: [NSView] = [
            titleLabel,
            labeled(ButtonSheetWords.typeLabel, typePopUp),
            appLine,
            addressLine,
            shortcutLine,
            scriptLine,
            scriptCaptionLine,
            scriptOffLine,
            captionLine,
            accessibilityLine,
            labeled(ButtonSheetWords.titleLabel, titleField),
            labeled(ButtonSheetWords.iconLabel, iconPopUp),
            labeled(ButtonSheetWords.previewLabel, preview),
            indented(noteRow()),
            copiesLine,
            separator(),
            buttonRow()
        ]
        let form = NSStackView(views: rows)
        form.orientation = .vertical
        form.alignment = .leading
        form.spacing = Self.rowGap
        let margin = Self.margin
        form.edgeInsets = NSEdgeInsets(top: margin, left: margin, bottom: margin, right: margin)
        form.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(form)
        NSLayoutConstraint.activate([
            form.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            form.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            form.topAnchor.constraint(equalTo: view.topAnchor),
            form.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            view.widthAnchor.constraint(equalToConstant: Self.width)
        ])
        pinControlWidths()
    }

    /// A row that holds a label in the label column and the control beside it, on the first line of the control.
    private func labeled(_ text: String, _ control: NSView) -> NSStackView {
        let label = NSTextField(labelWithString: text)
        label.alignment = .right
        label.translatesAutoresizingMaskIntoConstraints = false
        label.widthAnchor.constraint(equalToConstant: Self.labelWidth).isActive = true
        let row = NSStackView(views: [label, control])
        row.orientation = .horizontal
        row.alignment = .firstBaseline
        row.spacing = Self.labelGap
        return row
    }

    /// A row without a label that starts where the controls start, so it lines up with the labelled rows.
    private func indented(_ content: NSView) -> NSStackView {
        let spacer = NSView()
        spacer.translatesAutoresizingMaskIntoConstraints = false
        spacer.widthAnchor.constraint(equalToConstant: Self.indent).isActive = true
        let row = NSStackView(views: [spacer, content])
        row.orientation = .horizontal
        row.alignment = .top
        row.spacing = 0
        return row
    }

    /// The note line: the symbol and the words. An empty line keeps its height, because its label stays in the form.
    private func noteRow() -> NSStackView {
        let row = NSStackView(views: [noteIcon, noteLabel])
        row.orientation = .horizontal
        row.alignment = .top
        row.spacing = Self.symbolGap
        return row
    }

    /// The thin rule above the buttons, as wide as the form's content.
    private func separator() -> NSBox {
        let box = NSBox()
        box.boxType = .separator
        box.widthAnchor.constraint(equalToConstant: Self.width - 2 * Self.margin).isActive = true
        return box
    }

    /// The button row: Delete at the left, a flexible gap, then Cancel and Add or OK at the right.
    private func buttonRow() -> NSStackView {
        let gap = NSView()
        gap.setContentHuggingPriority(.defaultLow, for: .horizontal)
        let row = NSStackView(views: [deleteButton, gap, cancelButton, confirmButton])
        row.orientation = .horizontal
        row.alignment = .centerY
        row.spacing = 8
        row.widthAnchor.constraint(equalToConstant: Self.width - 2 * Self.margin).isActive = true
        return row
    }

    /// Fixes the width of every row and field that fills the controls column, so the fields and the preview line up.
    private func pinControlWidths() {
        let fixed: [NSView] = [
            appRow, addressRow, shortcutRow, addressField, recorder, titleField, preview, copiesRow
        ]
        for control in fixed {
            control.widthAnchor.constraint(equalToConstant: Self.controlWidth).isActive = true
        }
    }
}

/// The content of the button sheet as a drop target: an app file dragged from Finder onto the sheet is
/// offered to the sheet, which chooses it and switches the kind to Open App. Only an app file is accepted,
/// so any other drop is refused and the drag shows no copy. Main thread only.
final class ButtonSheetDropView: NSView {
    /// Called with the app file of a drop, and answers whether the sheet took it.
    var onDropApp: ((URL) -> Bool)?

    /// Registers the view for file drops, which a drag from Finder carries.
    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        registerForDraggedTypes([.fileURL])
    }

    required init?(coder: NSCoder) {
        fatalError("ButtonSheetDropView is created in code only")
    }

    override func draggingEntered(_ sender: NSDraggingInfo) -> NSDragOperation {
        appFile(in: sender) == nil ? [] : .copy
    }

    override func performDragOperation(_ sender: NSDraggingInfo) -> Bool {
        guard let url = appFile(in: sender) else { return false }
        return onDropApp?(url) ?? false
    }

    /// The first app file the drag carries, or nil when it carries none.
    private func appFile(in sender: NSDraggingInfo) -> URL? {
        let options: [NSPasteboard.ReadingOptionKey: Any] = [.urlReadingFileURLsOnly: true]
        let urls = sender.draggingPasteboard.readObjects(forClasses: [NSURL.self], options: options) as? [URL]
        return urls?.first(where: ButtonEditability.isAppFile)
    }
}

/// The icon of the file at `path`, drawn at the App row's icon size in the file's own colours, or nil when no file
/// is at `path`, so a missing script shows its name and no icon.
private func scriptFileIcon(atPath path: String) -> NSImage? {
    guard FileManager.default.fileExists(atPath: path) else { return nil }
    let icon = NSWorkspace.shared.icon(forFile: path)
    icon.size = NSSize(width: ButtonSheetControls.appIconSide, height: ButtonSheetControls.appIconSide)
    icon.isTemplate = false
    return icon
}

/// The words of the Script row and its off warning.
private enum ScriptRowWords {
    static let label = "Script"
    static let chooseTitle = "Choose…"
    static let chooseName = "Choose Script"
    static let noScript = "No script chosen"
    static let caption = "Runs with your permissions. Only use scripts you wrote or trust."
    static let offWarning = "Script buttons are off."
    static let turnOnTitle = "Turn On…"
}
