import AppKit
import CoreGraphics
import TouchbaraCore
import TouchbaraSystem

/// What the tab answers to Add or OK: the draft was taken and the sheet closes, or it was refused and the sheet stays
/// open, with the note of the refusal when there is one.
enum ButtonSheetResult {
    /// The tab took the draft, so the sheet closes.
    case applied
    /// The tab refused the draft, so the sheet stays open and shows `note` in its note line.
    case refused(note: String?)
}

/// The button sheet of the Functions tab: one sheet for a new button or for an edit of one, opened by New
/// Button…, Edit…, a double click or a right-click entry. The sheet holds its own copy of the draft and reads every
/// answer from the pure rules of Core; the views it sets are `ButtonSheetControls`. Add or OK hands the draft and its
/// width to `onConfirm`, which applies it to the tab's draft, so an edit applies to the draft as it is then (the owner
/// can rebase it while the sheet is open). Delete asks first and then calls `onDelete`. Main thread only.
final class ButtonSheetController: NSObject {
    /// The draft the sheet edits. The tab hears of it only on Add or OK.
    private(set) var draft: ButtonDraft
    /// The draft as the sheet opened with, kept so `hasChanges` can tell typed work from an untouched sheet.
    private let startingDraft: ButtonDraft
    /// The mode of the sheet: a new button, or an edit of a button that is on a number of groups.
    private let mode: ButtonSheetMode
    /// The id of the button an edit changes, nil for a new button.
    private let editedID: String?
    /// The look the preview is drawn in: the appearance the config holds.
    private let look: Appearance
    /// Applies the draft to the tab with its width on Add or OK, and answers whether the tab took it.
    private let onConfirm: (ButtonDraft, ButtonWidth) -> ButtonSheetResult
    /// Deletes the button of an edit, once the alert confirms it.
    private let onDelete: () -> Void
    /// Called once when the sheet has closed, so the tab can let it go.
    private let onClose: () -> Void
    /// Reads whether the tab is read-only now: Edit Bar holds the file, or the config cannot be used. Every answer asks
    /// it again, so a change made while the sheet is open reaches the rule.
    private let isTabReadOnly: () -> Bool
    /// The pictures the sheet draws: the saved ones, read once from `images/`, and a picked one that the draft holds until
    /// Save. The preview and the Icon row draw a picture button's picture, and the width counts it.
    private let pictures: ItemPictures
    /// Imports a picture file for the button with the item id given. The draft keeps the picture and the name it gets is
    /// returned, or nil when the file is refused.
    private let importPicture: (URL, String) -> String?
    /// Says whether the picture `name` cannot be drawn, by the draft's own rule, which Save also follows.
    private let pictureIsMissingNamed: (String) -> Bool
    /// The icon popover of the Icon row, and the open panel for a picture while the panel is open.
    private let iconPopover = IconPopover()
    private var picturePanel: NSOpenPanel?
    /// True while the shared colour panel reports its colours to this sheet, so the sheet releases it when it closes.
    private var colourPanelIsOpen = false
    /// Every view of the sheet, built here and laid out by `ButtonSheetControls`.
    let controls = ButtonSheetControls()
    /// The window of the sheet while it is open, and the window it is attached to.
    private var sheetWindow: NSWindow?
    private weak var parentWindow: NSWindow?
    /// The note of a refused Add or OK, which shows until the sheet changes next.
    private var refusal: String?
    /// The script side: the switch, the state of the chosen file and the approval Add or OK records.
    private let scripts: ScriptSettingsHost
    /// True while Add or OK waits for the script's approval to be read, so a second press does not start another read.
    private var awaitingApproval = false

    /// Builds the sheet over `draft` in `mode`, with `editedID` as the button an edit changes. The handlers are given
    /// once here, and the sheet is shown with `present(on:)`. `isTabReadOnly` says whether the tab is read-only now. Its
    /// default reads the tab as read-only, so a sheet built without its tab's state closes rather than stays editable.
    /// `importPicture` takes a picture file into the draft, and `pendingPicture` draws a picture the draft holds before
    /// Save; their defaults leave the sheet to the saved pictures alone. `pictureIsMissing` is the draft's own rule for
    /// a picture name. It has no default, so a sheet never reports a missing picture as present by omission.
    init(
        draft: ButtonDraft, mode: ButtonSheetMode, editedID: String?, look: Appearance,
        onConfirm: @escaping (ButtonDraft, ButtonWidth) -> ButtonSheetResult, onDelete: @escaping () -> Void,
        onClose: @escaping () -> Void, isTabReadOnly: @escaping () -> Bool = { true },
        importPicture: @escaping (URL, String) -> String? = { _, _ in nil },
        pictureIsMissing: @escaping (String) -> Bool, scripts: ScriptSettingsHost,
        pendingPicture: @escaping (String) -> CGImage? = { _ in nil }
    ) {
        self.draft = draft
        self.startingDraft = draft
        self.scripts = scripts
        self.mode = mode
        self.editedID = editedID
        self.look = look
        self.onConfirm = onConfirm
        self.onDelete = onDelete
        self.onClose = onClose
        self.isTabReadOnly = isTabReadOnly
        self.importPicture = importPicture
        self.pictureIsMissingNamed = pictureIsMissing
        pictures = ItemPictures(pendingImage: pendingPicture)
        super.init()
        wireControls()
    }

    /// Shows the sheet on `window` and puts the focus where the state starts it: on Type for a new button,
    /// on Title for an edit.
    func present(on window: NSWindow) {
        let sheet = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: ButtonSheetControls.width, height: 200),
            styleMask: [.titled], backing: .buffered, defer: false)
        sheet.contentView = controls.view
        sheetWindow = sheet
        parentWindow = window
        let state = refresh()
        setKeyViewOrder()
        sheet.initialFirstResponder = controls.typePopUp
        window.beginSheet(sheet)
        sheet.makeFirstResponder(state.startsOnTitle ? controls.titleField : controls.typePopUp)
    }

    /// Closes the sheet and changes nothing: the tab uses it when Edit Bar holds the file or the config cannot be used.
    /// It also closes the sheet after a delete, with the icon popover and the picture panel, which change nothing either.
    /// Closing twice does nothing.
    func dismiss() {
        guard let sheet = sheetWindow else { return }
        picturePanel?.cancel(nil)
        picturePanel = nil
        iconPopover.close()
        releaseColourPanel()
        sheetWindow = nil
        parentWindow?.endSheet(sheet)
        sheet.orderOut(nil)
        onClose()
    }

    /// Binds every control of the sheet to its handler: the pop-up, the fields, the recorder, the buttons, the warning
    /// line and the Finder drop. Each handler only sets the draft and asks for a refresh.
    private func wireControls() {
        controls.typePopUp.target = self
        controls.typePopUp.action = #selector(typeChosen)
        controls.chooseAppButton.target = self
        controls.chooseAppButton.action = #selector(choosePressed)
        controls.addressField.delegate = self
        controls.titleField.delegate = self
        controls.recorder.onChange = { [weak self] shortcut in
            self?.recorderChanged(to: shortcut)
        }
        controls.recorder.onRecordingChanged = { [weak self] recording in
            self?.setDefaultKeys(enabled: !recording)
        }
        controls.accessibilityButton.target = self
        controls.accessibilityButton.action = #selector(accessibilityPressed)
        controls.iconPopUp.onPress = { [weak self] in self?.iconPressed() }
        controls.iconPopUp.onConfirm = { [weak self] in self?.confirmPressed() }
        controls.iconPopUp.isConfirmEnabled = { [weak self] in
            self?.controls.confirmButton.isEnabled ?? false
        }
        iconPopover.onPick = { [weak self] pick in self?.iconPicked(pick) }
        iconPopover.onChoosePicture = { [weak self] in self?.choosePicture() }
        iconPopover.onChooseCustomColour = { [weak self] in self?.chooseCustomColour() }
        wireButtons()
        controls.view.onDropApp = { [weak self] url in
            self?.chooseApp(url) ?? false
        }
    }

    /// The three buttons of the foot: Delete, Cancel and Add or OK.
    private func wireButtons() {
        controls.deleteButton.target = self
        controls.deleteButton.action = #selector(deletePressed)
        controls.cancelButton.target = self
        controls.cancelButton.action = #selector(cancelPressed)
        controls.confirmButton.target = self
        controls.confirmButton.action = #selector(confirmPressed)
        controls.chooseScriptButton.target = self
        controls.chooseScriptButton.action = #selector(chooseScriptPressed)
        controls.turnOnButton.target = self
        controls.turnOnButton.action = #selector(turnOnPressed)
    }

    /// Puts the controls of the sheet in the order Tab follows: the kind, the target field and its Choose button, the
    /// recorder and its clear button, the Open Settings link while Accessibility is missing, Title, Icon, Delete Button,
    /// Cancel and Add or OK. The Icon row is a stop: a press, Space or an arrow opens the icon popover.
    func setKeyViewOrder() {
        let order: [NSView] = [
            controls.typePopUp, controls.chooseAppButton, controls.addressField, controls.recorder,
            controls.recorder.clearButton, controls.accessibilityButton, controls.chooseScriptButton,
            controls.turnOnButton, controls.titleField,
            controls.iconPopUp,
            controls.deleteButton, controls.cancelButton, controls.confirmButton
        ]
        for (index, control) in order.enumerated() {
            control.nextKeyView = order[(index + 1) % order.count]
        }
    }

    /// True when the draft differs from the one the sheet opened with, so a quit can tell a sheet that holds
    /// typed fields from an untouched one.
    var hasChanges: Bool { draft != startingDraft }

    /// The rules' answer for the draft as it is now. The tab's read-only state is read at this moment, so the answer
    /// follows a change made while the sheet is open. The tab asks it to decide whether the sheet closes.
    var currentState: ButtonSheetState {
        ButtonSheetState.answer(
            draft: draft, mode: mode, appIsMissing: appIsMissing, isReadOnly: isTabReadOnly(),
            accessibilityIsMissing: !AccessibilityPermission.isTrusted, pictureIsMissing: pictureIsMissing,
            scriptState: scriptState, scriptButtonsAreOff: !scripts.isSwitchOn)
    }

    /// The state of the chosen script's file with the switch ignored, read now, for a Run Script draft. Nil for other
    /// kinds. The off warning comes from the switch itself, so a refused file keeps its own note.
    private var scriptState: ScriptState? {
        draft.type == .runScript ? scripts.fileState(forPath: draft.scriptPath) : nil
    }

    /// Redraws the sheet from the draft and the rules: the target row, the fields, the preview, the note, the copies
    /// caption and the Add or OK button. Every change of the draft ends here, and nothing else writes the controls. It
    /// returns the answer it drew from, so the caller reads the rule's focus answer from the same draw.
    @discardableResult
    func refresh() -> ButtonSheetState {
        let state = currentState
        controls.setMode(isEdit: state.startsOnTitle, showsDelete: state.showsDelete)
        controls.showTarget(state.target)
        controls.showAccessibilityWarning(state.showsAccessibilityWarning)
        controls.setCopiesCaption(state.copiesCaption)
        controls.setNote(refusal ?? state.note)
        controls.setScriptPath(draft.scriptPath)
        controls.showScriptOffWarning(state.showsScriptOffWarning)
        controls.setConfirmEnabled(state.canConfirm)
        refreshValues()
        refreshPreview()
        resizeToFit()
        return state
    }

    /// Sets the values of the fields, the kind, the app and the icon from the draft.
    private func refreshValues() {
        controls.selectType(at: ButtonSheetState.kinds.firstIndex(of: draft.type) ?? 0)
        controls.setApp(name: draft.appURL.map(ButtonNames.app), icon: draft.appURL.flatMap(appIcon(at:)))
        controls.setFieldValues(address: draft.websiteText, title: draft.title, shortcut: draft.shortcut)
        let image = IconWell.image(for: previewItem, pictures: pictures)
        controls.setIcon(name: ButtonSheetWords.iconName(draft.icon), image: image)
    }

    /// Draws the one button of the draft in the preview at the width the builder gives it, and names the preview for
    /// VoiceOver with that title and width.
    private func refreshPreview() {
        let item = previewItem
        let width = makeWidth(for: item)
        let points = width.width(for: item).preferred
        controls.preview.show(item, width: points, look: look, pictures: pictures)
        controls.preview.setAccessibilityLabel(ButtonSheetWords.previewName(title: item.title, width: points))
    }

    /// The bar item the sheet previews and, on Add or OK, makes: the draft's item under the edited id, or a stand-in id
    /// for a new button, which the tab replaces with the id it gives.
    private var previewItem: BarItem {
        draft.previewItem(id: editedID ?? draft.baseID)
    }

    /// The width the builder gives `item`: the smallest fitting grid width, with the icon's width from the icon the
    /// item draws and the title measured at the bar's font.
    private func makeWidth(for item: BarItem) -> ButtonWidth {
        let iconWidth = ButtonIcon.resolve(for: item, pictures: pictures).image?.size.width ?? 0
        // The width rule measures the title of each copy it is given, so the measure is the bar's own, read on the main
        // actor, which the rule's callers always run on.
        return BuilderWidthMeasure.width(iconWidth: iconWidth)
    }

    /// True when the app the draft chose is no longer where it was.
    private var appIsMissing: Bool {
        draft.appURL.map { !FileManager.default.fileExists(atPath: $0.path) } ?? false
    }

    /// The icon of the chosen app at the size of the App row, or nil when no app is at `url`.
    private func appIcon(at url: URL) -> NSImage? {
        ButtonIcon.appIcon(at: url, side: ButtonSheetControls.appIconSide)
    }

    /// Sizes the sheet to the rows it shows, which change with the kind, without any animation.
    private func resizeToFit() {
        guard let sheet = sheetWindow else { return }
        let height = controls.view.fittingSize.height
        sheet.setContentSize(NSSize(width: ButtonSheetControls.width, height: height))
    }

    /// The kind the Type pop-up picked: the draft switches to it and keeps the entry of every other kind.
    @objc private func typeChosen() {
        let index = controls.typePopUp.indexOfSelectedItem
        guard ButtonSheetState.kinds.indices.contains(index) else { return }
        draft.setType(ButtonSheetState.kinds[index])
        changed()
    }

    /// Opens the open panel for an app, which the sheet takes as the app of the Open App target.
    @objc private func choosePressed() {
        guard let sheet = sheetWindow else { return }
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.application]
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        panel.beginSheetModal(for: sheet) { [weak self] response in
            guard response == .OK, let url = panel.url else { return }
            self?.chooseApp(url)
        }
    }

    /// Takes an app file as the app of the draft, switching the kind to Open App. Any other file is refused,
    /// and nothing changes. Returns whether the draft took it.
    @discardableResult
    private func chooseApp(_ url: URL) -> Bool {
        guard draft.chooseApp(url) else { return false }
        changed()
        return true
    }

    /// The Icon row was pressed: the icon popover opens below it, for the draft's icon, kind and colour.
    private func iconPressed() {
        iconPopover.show(
            icon: draft.icon, type: draft.type, colour: draft.symbolColor, below: controls.iconPopUp)
    }

    /// The popover reported a pick: the draft takes it when it can, and the sheet redraws. A pick the draft refuses, such
    /// as a colour for an app icon or a picture, changes nothing.
    private func iconPicked(_ pick: IconPick) {
        guard draft.apply(pick) else { return }
        changed()
    }

    /// Opens the picture panel on the sheet, for a PNG, JPEG, HEIC, TIFF or PDF file. Cancel changes nothing.
    private func choosePicture() {
        guard let sheet = sheetWindow else { return }
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.png, .jpeg, .heic, .tiff, .pdf]
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        picturePanel = panel
        panel.beginSheetModal(for: sheet) { [weak self] response in
            self?.pictureFinished(response == .OK ? panel.url : nil)
        }
    }

    /// The picture panel closed. A chosen file goes on to the draft, and a closed panel changes nothing.
    private func pictureFinished(_ url: URL?) {
        picturePanel = nil
        guard let url else { return }
        pictureImported(from: url)
    }

    /// Imports the file as the picture of the button and makes it the icon. A file the builder refuses keeps the icon as
    /// it was and shows the refusal in the note line.
    private func pictureImported(from url: URL) {
        guard let name = importPicture(url, editedID ?? draft.baseID) else {
            refusal = PictureNote.refused
            refresh()
            return
        }
        draft.apply(.icon(.picture(name)))
        changed()
    }

    /// Custom… opened the colour panel: its colour is the button's colour, and each change in it is a pick.
    private func chooseCustomColour() {
        let panel = NSColorPanel.shared
        panel.showsAlpha = false
        panel.color = NSColor(hexColor: draft.symbolColor ?? Swatches.defaultSwatch.color)
        panel.setTarget(self)
        panel.setAction(#selector(customColourChanged(_:)))
        panel.orderFront(nil)
        colourPanelIsOpen = true
    }

    /// The colour panel changed. Its colour, when it has an sRGB reading, is a pick of the colour row.
    @objc private func customColourChanged(_ sender: NSColorPanel) {
        guard let colour = sender.color.hexColor else { return }
        iconPicked(.colour(colour))
    }

    /// Stops the colour panel from reporting to this sheet, and closes it when it was opened for this sheet, so a
    /// panel that outlives the sheet never calls it.
    private func releaseColourPanel() {
        guard colourPanelIsOpen else { return }
        colourPanelIsOpen = false
        NSColorPanel.shared.setTarget(nil)
        NSColorPanel.shared.orderOut(nil)
    }

    /// True when the picture the draft names cannot be drawn, by the draft's rule for that name.
    private var pictureIsMissing: Bool {
        guard case .picture(let name) = draft.icon else { return false }
        return pictureIsMissingNamed(name)
    }

    /// The recorder recorded a shortcut, or the clear button removed it.
    private func recorderChanged(to shortcut: ButtonShortcut?) {
        draft.setShortcut(shortcut)
        changed()
    }

    /// While the recorder records, Return and Esc are its keys, so Add or OK and Cancel give them up and take them back
    /// when it stops.
    private func setDefaultKeys(enabled: Bool) {
        controls.confirmButton.keyEquivalent = enabled ? "\r" : ""
        controls.cancelButton.keyEquivalent = enabled ? "\u{1b}" : ""
    }

    /// Opens the settings that grant Accessibility, which the warning line under the captions names.
    @objc private func accessibilityPressed() {
        AccessibilityPermission.requestWithPrompt()
        NSWorkspace.shared.open(AccessibilityPermission.settingsURL)
    }

    /// Asks before the button is deleted from every group and from Hidden, on the sheet.
    @objc private func deletePressed() {
        guard let sheet = sheetWindow else { return }
        ButtonDeleteAlert.present(for: draft.title, on: sheet) { [weak self] in
            self?.confirmDelete()
        }
    }

    /// The alert confirmed the delete: the owner deletes the button, and the sheet closes.
    private func confirmDelete() {
        onDelete()
        dismiss()
    }

    /// Cancel and Esc close the sheet, and nothing in the tab changes.
    @objc private func cancelPressed() {
        dismiss()
    }

    /// Add or OK hands the draft to the tab with its width. A Run Script draft first has its file read and approved,
    /// as the file is now. The tab takes the draft and the sheet closes, or refuses it and the sheet stays
    /// open with the refusal's note (the owner write).
    @objc private func confirmPressed() {
        guard draft.type == .runScript else {
            finishConfirm()
            return
        }
        guard !awaitingApproval, let sheet = sheetWindow else { return }
        awaitingApproval = true
        let read = ScriptReadDraft(draft: draft)
        // The approval is written only while this sheet is still open and holds the draft that was
        // read, so a Cancel, or a change of kind or file during the read, records nothing.
        scripts.approve(
            type: read.type, path: read.path,
            isStillWanted: { [weak self] in self?.holds(read, on: sheet) ?? false }
        ) { [weak self] approval in
            guard let self else { return }
            self.awaitingApproval = false
            // A sheet closed during the read applies nothing.
            guard self.sheetWindow === sheet else { return }
            // A draft changed during the read is not the one read, so the sheet redraws it.
            guard read.isHeld(by: self.draft) else {
                self.refresh()
                return
            }
            // A file that cannot be approved redraws with its state.
            guard approval != nil else {
                self.refusal = ButtonSheetState.approvalFailureNote(scriptState: self.scriptState)
                self.refresh()
                return
            }
            self.finishConfirm()
        }
    }

    /// True while `sheet` is still the open sheet and holds the draft `read` was taken for.
    /// The approval is written and the draft handed over only while this holds.
    private func holds(_ read: ScriptReadDraft, on sheet: NSWindow) -> Bool {
        sheetWindow === sheet && read.isHeld(by: draft)
    }

    /// Hands the draft to the tab: the sheet closes when the tab takes it, and stays open with the tab's note when not.
    private func finishConfirm() {
        switch onConfirm(draft, makeWidth(for: previewItem)) {
        case .applied:
            dismiss()
        case .refused(let note):
            refusal = note
            refresh()
        }
    }

    /// Opens the open panel for a script file, which the sheet takes as the script of the Run Script button.
    @objc private func chooseScriptPressed() {
        guard let sheet = sheetWindow else { return }
        let panel = NSOpenPanel()
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        panel.beginSheetModal(for: sheet) { [weak self] response in
            guard response == .OK, let url = panel.url else { return }
            self?.chooseScript(url)
        }
    }

    /// Takes the file as the draft's script. The title follows the file name, as the draft fills it in.
    private func chooseScript(_ url: URL) {
        draft.setScriptPath(url.path)
        changed()
    }

    /// The Turn On… link of the off warning: the confirmation alert asks first, and only Turn On turns the
    /// switch on.
    @objc private func turnOnPressed() {
        ScriptSwitchPrompt.ask(over: sheetWindow) { [weak self] answer in
            guard let self else { return }
            self.scripts.setSwitch(ScriptSwitchAlert.switchAfter(answer, current: self.scripts.isSwitchOn))
            self.changed()
        }
    }

    /// A change of the draft: the refusal note goes, and the sheet redraws from the draft.
    private func changed() {
        refusal = nil
        refresh()
    }
}

extension ButtonSheetController: NSTextFieldDelegate {
    /// A field changed as the user types: the address is checked as it is typed and the title is cut at its
    /// limit as it is typed.
    func controlTextDidChange(_ notification: Notification) {
        guard let field = notification.object as? NSTextField else { return }
        if field === controls.addressField {
            draft.setWebsite(field.stringValue)
        } else if field === controls.titleField {
            draft.setTitle(field.stringValue)
        }
        changed()
    }
}
