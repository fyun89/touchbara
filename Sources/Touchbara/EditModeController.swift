import Foundation
import TouchbaraCore
import TouchbaraSystem

/// Edit mode: the draft of the group being edited, the save on each way out, and the question about
/// unsaved changes. The bar and the popup draw the draft and call this object for each change. The save is
/// `ConfigOwner.saveEdit`, which calls Core's `EditSave` rule unchanged, the file is read by
/// `EditConfigEntry`, and the drop, drag-end, hand-over and Esc rules are in TouchbaraSystem. This type
/// decides when they run. Main thread only.
final class EditModeController {
    private let fileURL: URL
    private let access: any ConfigFileAccess
    /// The one writer of config.json after launch. Edit mode reads the file through the launch gate and
    /// saves it through the owner, which tells it of every write that reached the file.
    private let owner: ConfigOwner
    /// The file this session reads and saves: the file a symbolic link points at, resolved once when edit mode starts.
    private var editedURL: URL
    /// The draft, or nil while edit mode is off. The resize extension (EditModeController+Resize.swift) writes it too,
    /// for the preview of a resize.
    var session: EditSession?
    /// The file's bytes when edit mode started, which a save checks. Nil when there was no file.
    private var entryData: Data?
    /// The entry Edit Bar opened, which decides the pin a save makes and the view the bar shows after the edit. Nil
    /// while edit mode is off. The extension EditModeController+AppTab.swift reads it.
    private(set) var openedEntry: AppEditEntry?
    /// The drag in progress, if any: an item drag, or a resize, whose start is the draft as the press began. The resize
    /// extension (EditModeController+Resize.swift) writes it too.
    var drag: EditDrag?
    /// A line for the popup: a drop or a move that the bar refused, or a save that failed.
    private(set) var message: String?
    /// True while the question about unsaved changes is open.
    private(set) var isAskingToSave = false
    /// Where the last draft went, why a save failed, or why Edit Bar did not start. It also holds the text of a save
    /// that failed and stayed in edit mode, so the menu shows that reason while the popup is hidden with the bar.
    /// The menu shows it until the next edit starts, which is the one place that clears it.
    private(set) var notice: String?
    /// Called after a change that the bar and the popup show. Not called when edit mode ends.
    var onChange: (() -> Void)?
    /// Called when edit mode ends: the group the bar shows next, the config the bar takes over, and whether the
    /// config file was written.
    var onLeave: ((GroupID, ConfigDocument, Bool) -> Void)?

    /// Raises the notice when Edit Bar finds the file unusable, or a save is refused.
    private let notifier: ConfigNotifier
    /// The app command buttons, which `start` reads for the tiles of the app in front.
    private let appCommands: AppCommandButtons

    init(
        fileURL: URL = AppSupportPaths.configFile, access: any ConfigFileAccess = DiskConfigFiles(),
        owner: ConfigOwner, notifier: ConfigNotifier, appCommands: AppCommandButtons
    ) {
        self.fileURL = fileURL
        self.access = access
        self.owner = owner
        self.notifier = notifier
        self.appCommands = appCommands
        editedURL = ConfigLocation.editedFile(for: fileURL)
        owner.subscribe { [weak self] event in self?.configWritten(event) }
    }

    var isEditing: Bool {
        session != nil
    }

    /// True while the draft differs from the config the session started with. False while edit mode is off.
    /// quit reads it once, after `settleForQuit`, to know whether this bar holds anything.
    var hasUnsavedChanges: Bool {
        session?.isDirty ?? false
    }

    /// Whether the open session draws the group switch and the pin after its last item. False while edit mode is off.
    var drawsGroupSwitch: Bool {
        session?.drawsGroupSwitch ?? false
    }

    /// What the popup shows, or nil while edit mode is off. The reset title is the one the Functions tab shows for the
    /// same group. The Edit Bar's reset is never read-only, and the title does not depend on that. The look is the one
    /// the bar draws, the owner's applied appearance, so the selected tab keeps the bar's ground after a look change.
    var popupModel: EditPopupModel? {
        guard let session else { return nil }
        let state = popupState(of: session)
        return EditPopupModel(
            resetTitle: GroupControls(session: session, isReadOnly: false).resetTitle,
            layer: session.layer, groups: session.resultingConfig.groups,
            appearance: owner.document.appearance, inventory: session.inventory,
            message: message, asksToSave: isAskingToSave, line: state.line, isLocked: state.isLocked,
            tabNames: state.tabNames, appIconBundleIDs: state.appIconBundleIDs)
    }

    /// The reason the config file cannot be used at this moment, or nil. The file is read each time it is asked.
    var fileProblem: String? {
        let file = ConfigLocation.editedFile(for: fileURL)
        if case .invalid(let text) = EditConfigEntry.read(fileURL: file, access: access) {
            return text
        }
        return nil
    }

    /// Starts edit mode on the view in `situation`: the view on screen, or, when it is the app's built-in
    /// view, the app's copy or its provisional app tab. The entry is read from the config the edit starts on, which is
    /// the file's config when the file can be used and `inMemory` when there is no file, and the session opens on that
    /// same config. Returns false, and does not start, when the file cannot be used or the view names no group. The
    /// notice gives the reason when the file cannot be used; a view that names no group sets no notice.
    /// `situation.reservesAppSwitch` is true when an app view is in front as the edit starts, so the session reserves
    /// the group switch and the pin for the whole edit.
    ///
    /// `frontBundleID` is the app in front, whose command tiles the popup offers for this edit, none when it is nil.
    /// The tiles are the ones the shown items do not already hold, read against the config the edit starts on.
    func start(
        from situation: AppEditStart, inMemory: ConfigDocument, barWidth: CGFloat, frontBundleID: String?
    ) -> Bool {
        guard session == nil else { return true }
        editedURL = ConfigLocation.editedFile(for: fileURL)
        let config: ConfigDocument
        // The read is the one the Functions tab uses too (EditStartRead), so the two start from the file alike.
        switch EditStartRead.read(fileURL: editedURL, access: access, inMemory: inMemory) {
        case .refused(let note, let issue):
            notice = note
            if let issue {
                // Found while the app runs, so the notice says that Edit Bar stays off.
                notifier.raise(issue)
            }
            return false
        case .started(let loaded, let data):
            config = loaded
            entryData = data
        }
        guard
            let opened = AppEditOpen.open(
                situation, config: config, barWidth: barWidth,
                offers: { [appCommands] shown in
                    appCommands.editTiles(frontBundleID: frontBundleID, shown: shown)
                })
        else {
            return false
        }
        session = opened.session
        openedEntry = opened.entry
        notice = nil
        message = nil
        isAskingToSave = false
        return true
    }

    /// The owner wrote config.json while edit mode was open, so the open session moves onto the file that
    /// is there now: it takes the new document as its baseline and the new bytes as the ones a save checks
    /// against, and keeps the edits the user made. A Save then writes over the new file and keeps the
    /// draft, instead of landing beside it or putting the old value back. A change by another hand stays a
    /// change: `rebase` moves the session only when the write replaced the bytes the session started from.
    private func configWritten(_ event: ConfigWriteEvent) {
        let previous = entryData
        // A resize in progress is cancelled before the draft moves onto the file, so its preview is not kept: the file
        // the owner wrote holds the widths it holds.
        if resizingItemID != nil {
            cancelDrag()
            onChange?()
        }
        if var current = session {
            entryData = current.rebase(onto: event, entryData: previous)
            session = current
        }
        // The drag in progress is rebased from the same bytes, so a drop after this write lands on the new
        // draft rather than on the one the file was before it.
        if let current = drag {
            var start = current.start
            start.rebase(onto: event, entryData: previous)
            drag = EditDrag(
                payload: current.payload, start: start, insertion: current.insertion,
                swapTarget: current.swapTarget)
        }
    }

    /// Edit Bar was chosen but cannot start. When the config file is the reason, the notice gives it, since the file can
    /// become invalid after the menu opened. The other reasons (edit mode already on, a full screen window) disable the
    /// menu item, so no click reaches them.
    func refuseStart(fileProblem: String?) {
        guard let fileProblem else { return }
        notice = fileProblem
    }

    /// Only the app shutting down calls this. It saves the draft and ends edit mode. Nothing can wait for the user
    /// there, so a failed save ends edit mode too, and its reason stays in the menu.
    /// A quit that answered Save or Discard has ended the draft, so this finds nothing to save. Only a signal
    /// quit still leaves the draft open for this to save.
    func exitForSystem() {
        guard session != nil else { return }
        saveAndLeave(stayOnFailure: false, isSignal: true)
    }

    /// Ends a drag or a resize before a quit reads the draft, so the read sees what the drag changed and
    /// the draft goes back to where the press began. The bar and the popup are told, so they draw what
    /// the quit asks about. It never saves.
    func settleForQuit() {
        let draftBefore = session
        cancelDrag()
        if session != draftBefore {
            onChange?()
        }
    }

    /// Saves the draft for a quit and says what came of it. A save that left the file holding the draft
    /// is finished, and any other save refuses with the reason a quit shows. A failed save stays open with
    /// its reason in the popup and the menu notice. With no session there was nothing to save.
    func saveForQuit() -> QuitSaveResult {
        cancelDrag()
        if let current = session, let refusal = refusalOfAskedSave(current) {
            // A refused save keeps edit mode open, as Done does, and the quit refuses with the same words.
            let text = GroupRefusalNote.text(for: refusal)
            stay(with: text)
            return .refused(reason: text)
        }
        guard let outcome = saveAndLeave(stayOnFailure: true) else { return .finished }
        return QuitSaveResult.after(outcome, fileURL: fileURL)
    }

    /// Throws the open draft away for a quit, by the path the popup's Discard answer takes: nothing is
    /// written and the bar takes the layout the file held when edit mode started.
    func discardForQuit() {
        answer(.discard)
    }

    /// The bar's width changed. A drag in progress is cancelled, since its place was measured at the old width.
    func barWidthChanged(_ width: CGFloat) {
        cancelDrag()
        session?.setBarWidth(width)
    }

    /// Ends a drag in progress without a drop, so the draft goes back to where it was before the drag. A preview is
    /// never saved.
    func cancelDrag() {
        guard let current = drag else { return }
        if case .resize = current.payload {
            endResize(.cancelled)
            return
        }
        session = EditDragEnd.draft(start: current.start, landing: nil)
        drag = nil
    }

    /// Saves the draft by the save rule, then ends edit mode. A signal save writes what fits and pins nothing. A user
    /// save writes the draft with the app's pin (`AppEditSave`). A failed save keeps edit mode open when
    /// `stayOnFailure` is set, with the reason in the popup. It returns what the save came to, or nil when edit mode
    /// is off.
    @discardableResult
    private func saveAndLeave(stayOnFailure: Bool, isSignal: Bool = false) -> EditSaveOutcome? {
        cancelDrag()
        guard let current = session else { return nil }
        let document = AppEditSave.document(of: current, isSignal: isSignal)
        let pin = AppEditSave.pin(
            for: entry(for: current), in: current, document: document, isSignal: isSignal)
        // The carry is computed before the save, since a save that wrote the file ends it: the hand-over
        // layout must keep what the owner holds in memory even then.
        let draft = owner.carryingHeld(document)
        let original = owner.carryingHeld(current.original)
        let outcome = owner.saveEdit(
            draft: document, loaded: current.original, entryData: entryData, fileURL: editedURL, pin: pin)
        raiseSaveNotice(for: outcome)
        switch EditSaveReport.after(outcome, fileURL: fileURL, stayOnFailure: stayOnFailure) {
        case .stay(let text):
            stay(with: text)
        case .leave(let note):
            notice = note
            if let note {
                Log.app.notice("\(note, privacy: .public)")
            }
            // A written file holds the document the owner now holds, with the pin, so the bar takes that document.
            let layout = EditHandOver.layout(
                after: outcome, draft: outcome == .written ? owner.document : draft, entry: original)
            let reachedFile = outcome == .written || outcome == .unchanged
            let appTabWritten = reachedFile && AppEditSave.writesAppTab(of: current, document: document)
            let layer = viewAfterLeaving(.saved, of: current, appTabWritten: appTabWritten)
            leave(layer: layer, layout: layout, fileWritten: outcome == .written)
        }
        return outcome
    }

    /// A save the user asked for: Done, and the question's Save. A save the save rule refuses keeps edit mode open
    /// with the refusal's note, as a failed save does.
    private func saveAsked() {
        cancelDrag()
        if let current = session, let refusal = refusalOfAskedSave(current) {
            stay(with: GroupRefusalNote.text(for: refusal))
            return
        }
        saveAndLeave(stayOnFailure: true)
    }

    /// Keeps edit mode open after a save that did not leave: `text` shows in the popup and in the menu notice, and the
    /// question about unsaved changes closes.
    private func stay(with text: String) {
        message = text
        notice = text
        isAskingToSave = false
        onChange?()
    }

    /// The notice for a save that did not reach config.json: a failed write, or a draft written in its
    /// place. A save that wrote the file or had nothing to write raises nothing.
    private func raiseSaveNotice(for outcome: EditSaveOutcome) {
        if let issue = EditSaveNotice.issue(for: outcome) {
            notifier.raise(issue)
        }
    }

    /// Ends edit mode. `layout` is the config the bar takes over. `fileWritten` is true only when the save wrote
    /// the config file.
    private func leave(layer: GroupID, layout: ConfigDocument, fileWritten: Bool) {
        session = nil
        openedEntry = nil
        entryData = nil
        drag = nil
        message = nil
        isAskingToSave = false
        onLeave?(layer, layout, fileWritten)
    }
}

extension EditModeController: EditCommands {
    /// Shows the draft of `group`: a tab press or a Command number. A drag in progress ends first, so its preview goes
    /// back to the draft it began from. The bar and the popup are told of a change even when the group is refused.
    func showGroup(_ group: GroupID) {
        let draftBefore = session
        cancelDrag()
        guard var current = session, current.show(group) == .applied else {
            if session != draftBefore {
                onChange?()
            }
            return
        }
        session = current
        message = nil
        onChange?()
    }

    /// Resets a prebuilt group to its default items, or empties a user group (`EditSession.resetOrClear`).
    func resetGroup() {
        // A resize in progress goes back first: its preview is measured from the draft as the press began.
        cancelDrag()
        guard var current = session else { return }
        _ = current.resetOrClear()
        session = current
        message = nil
        onChange?()
    }

    /// Save. The popup's Save button and the menu's Save item both call this. A failed save keeps edit mode open
    /// with the reason in the popup and in the notice the menu shows.
    func done() {
        saveAsked()
    }

    /// Esc and Cancel leave at once when nothing changed. Otherwise they open the question, or close it when it is open.
    func escape() {
        guard let current = session else { return }
        // Esc during a resize cancels the preview and nothing else, so the next Esc acts on the draft as usual.
        if resizingItemID != nil {
            cancelDrag()
            onChange?()
            return
        }
        switch EditEscapeRule.action(isDirty: current.isDirty, isAskingToSave: isAskingToSave) {
        case .leave:
            leaveWithoutSaving(current)
        case .askToSave:
            isAskingToSave = true
            onChange?()
        case .closeQuestion:
            isAskingToSave = false
            onChange?()
        }
    }

    func answer(_ answer: EditAnswer) {
        switch answer {
        case .save:
            saveAsked()
        case .discard:
            guard let current = session else { return }
            leaveWithoutSaving(current)
        case .keepEditing:
            isAskingToSave = false
            onChange?()
        }
    }

    /// Leaves without writing anything. The bar takes the layout the file held when edit mode started, with
    /// the changes the owner holds in memory on it, since nothing is written and they stay held.
    private func leaveWithoutSaving(_ current: EditSession) {
        // A failed save is the only thing that sets `notice` during an edit, and this ends that edit.
        notice = nil
        let layout = owner.carryingHeld(
            EditHandOver.layout(after: nil, draft: current.resultingConfig, entry: current.original))
        let layer = viewAfterLeaving(.discarded, of: current, appTabWritten: false)
        leave(layer: layer, layout: layout, fileWritten: false)
    }
}

extension EditModeController: EditBarDelegate {
    var items: [BarItem] {
        session?.items ?? []
    }

    var insertionIndex: Int? {
        drag?.insertion
    }

    var isLocked: Bool {
        session?.isShownGroupLocked ?? false
    }

    func showsResizeGrip(_ id: String) -> Bool {
        session?.showsResizeGrip(barItemID: id) ?? false
    }

    var swapTargetID: String? {
        drag?.swapTarget
    }

    func removeItem(_ id: String) {
        guard var current = session else { return }
        _ = current.remove(id)
        session = current
        message = nil
        onChange?()
    }

    func dragBegan(_ payload: EditPayload) {
        // A drag that never reported its end is put back first, so a new drag starts from the saved draft. Its hover note
        // ends with it, and the bar is told, since the draft it shows went back.
        if drag != nil {
            cancelDrag()
            message = EditDragEnd.note(afterLanding: nil)
            onChange?()
        }
        guard let current = session else { return }
        drag = EditDrag(payload: payload, start: current, insertion: nil)
    }

    func dragMoved(toX x: CGFloat) -> Bool {
        guard let current = drag else { return false }
        switch current.payload {
        case .barItem(let id):
            return barItemMoved(id, in: current, toX: x)
        case .inventory(let entry):
            return inventoryHovered(entry, in: current, toX: x)
        case .resize:
            // A resize never starts an AppKit drag, so no hover over the bar takes one.
            return false
        }
    }

    /// The moved item shows its new place at once. A place the bar refuses keeps the last place shown, and the reason
    /// shows in the popup.
    private func barItemMoved(_ id: String, in current: EditDrag, toX x: CGFloat) -> Bool {
        switch EditDropRule.move(id, in: current.start, toX: x) {
        case .placed(let preview):
            if preview != session {
                session = preview
                onChange?()
            }
            setMessage(nil)
            return true
        case .swapped:
            // A move never swaps: the move rule places the item it moves and never takes a place from a drawn button.
            return false
        case .refused(let reason):
            setMessage(EditRefusalNote.text(for: reason))
            return false
        }
    }

    /// A popup item only shows a marker on the bar, and the draft changes when it is dropped. AppKit does not drop where
    /// the hover was refused, so the refusal's note is shown here, while the item is over the bar.
    private func inventoryHovered(_ entry: Int, in current: EditDrag, toX x: CGFloat) -> Bool {
        switch EditDropRule.tile(inventoryEntry: entry, in: current.start, toX: x) {
        case .result(.placed):
            setInsertion(current.start.dropIndex(atX: x))
            setSwapTarget(nil)
            setMessage(nil)
            return true
        case .result(.swapped(_, let target)):
            // A tile over a drawn button of a full bar takes its place when it is dropped. The button wears the swap
            // outline, and the line names it by the draft the drag started from, since the swap removes it.
            setInsertion(nil)
            setSwapTarget(target)
            setMessage(EditSwapNote.line(for: current.start.buttonName(ofItem: target)))
            return true
        case .result(.refused(let reason)):
            setInsertion(nil)
            setSwapTarget(nil)
            setMessage(EditRefusalNote.text(for: reason))
            return false
        case .frontOnly(let refusal):
            // The button works only with its app in front, and this group is one the bar shows with no app in front.
            setInsertion(nil)
            setSwapTarget(nil)
            setMessage(refusal.note)
            return false
        }
    }

    func dragLeftBar() {
        guard let current = drag else { return }
        let changed =
            session != current.start || current.insertion != nil || current.swapTarget != nil
            || message != nil
        session = EditDragEnd.draft(start: current.start, landing: nil)
        drag?.insertion = nil
        drag?.swapTarget = nil
        message = EditDragEnd.note(afterLanding: nil)
        if changed {
            onChange?()
        }
    }

    func drop(atX x: CGFloat) -> Bool {
        guard let current = drag else { return false }
        drag = nil
        switch landing(of: current, atX: x) {
        case .frontOnly(let refusal):
            // The draft goes back to where the drag began, and the refusal's note says why the button was not placed.
            session = EditDragEnd.draft(start: current.start, landing: nil)
            message = refusal.note
            onChange?()
            return false
        case .result(let result):
            session = EditDragEnd.draft(start: current.start, landing: result)
            message = EditDragEnd.note(afterLanding: result)
            onChange?()
            return landed(result)
        }
    }

    /// True when a drop placed the item or swapped it in, and false when the drop was refused.
    private func landed(_ result: EditDropResult) -> Bool {
        switch result {
        case .placed, .swapped:
            return true
        case .refused:
            return false
        }
    }

    /// Where a drop at `x` would land, by the rule for what was dragged. A popup tile may be refused as front-only.
    private func landing(of drag: EditDrag, atX x: CGFloat) -> EditTileDrop {
        switch drag.payload {
        case .barItem(let id):
            return .result(EditDropRule.move(id, in: drag.start, toX: x))
        case .inventory(let entry):
            return EditDropRule.tile(inventoryEntry: entry, in: drag.start, toX: x)
        case .resize:
            // A resize never starts an AppKit drag, so no drop lands on one. A refusal ends it as a cancel.
            return .result(.refused(.unknownItem))
        }
    }

    /// The end of a drag that was not dropped. A drop has already ended the drag, so its refusal note is kept.
    func dragEnded() {
        guard let current = drag else { return }
        drag = nil
        session = EditDragEnd.draft(start: current.start, landing: nil)
        message = EditDragEnd.note(afterLanding: nil)
        onChange?()
    }

    private func setInsertion(_ index: Int?) {
        guard drag?.insertion != index else { return }
        drag?.insertion = index
        onChange?()
    }

    /// Shows the swap outline on the bar item `id`, or on none. The bar is told only when the outline changes.
    private func setSwapTarget(_ id: String?) {
        guard drag?.swapTarget != id else { return }
        drag?.swapTarget = id
        onChange?()
    }

    /// Shows `text` in the popup, or clears it. The popup is told only when the text changes.
    func setMessage(_ text: String?) {
        guard message != text else { return }
        message = text
        onChange?()
    }
}
