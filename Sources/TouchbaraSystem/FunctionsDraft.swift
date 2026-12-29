import CoreGraphics
import Foundation
import TouchbaraCore

/// The draft behind the Settings > Functions tab: the same `EditSession` the Edit Bar shows, read from the
/// config file the way Edit Bar starts, with the tab's hide, show, move, reset, group switch, revert and
/// bar width applied to it. The tab holds nothing of its own, so the two lists it draws follow this draft
/// and every rule of the bar stays in Core's `EditSession`. The save goes through the config owner by the
/// one save rule Edit Bar's Save uses, and every write the owner makes while the draft is open becomes the
/// baseline of that open draft, which keeps the edits of the tab. While Edit Bar holds the file the draft is
/// frozen (`setFrozen`): it keeps the view it had and takes no edit, save, revert or owner write. Main thread
/// only, and not Sendable, like the rest of the app state.
public final class FunctionsDraft {
    /// The draft of the tab, or nil while nothing is loaded or the config file cannot be used. The tab draws
    /// no row of either list without it, so the lists are empty and disabled then.
    public internal(set) var session: EditSession?
    /// The text of the tab's message line: the note of the edit the bar last refused, or the note of the last
    /// save that did not reach config.json. Nil while nothing stands, so a message the tab no longer needs is
    /// not shown for nothing.
    public internal(set) var message: String?
    /// Why the config file cannot be used, which the tab shows and which disables both lists, or nil when the
    /// file was read. It is set again by every load, since the file may have been fixed since.
    public private(set) var problem: String?
    /// Called after every change of the draft, of the message or of the problem, so the tab redraws. It is
    /// not called for an edit with nothing loaded, nor for a width or a refusal the tab already shows.
    public var onChange: (() -> Void)?
    /// Called with the notice of a file the draft cannot use, found while the app runs, so the app raises it as
    /// Edit Bar raises its own. It is not called for a file that can be used, nor when there is no file.
    public var onIssue: ((ConfigIssue) -> Void)?
    /// True while Edit Bar holds config.json and the tab shows this draft greyed. A frozen draft is never dirty, takes
    /// no edit, save, revert or owner write, and keeps its session, so the lists show what they showed when the bar
    /// started (`setFrozen`).
    public private(set) var isFrozen = false

    /// The file the draft reads: config.json, which may be a symbolic link. It is resolved at each load, as
    /// Edit Bar resolves it at each start.
    private let fileURL: URL
    /// The gated access to config.json, which the one reader in `EditConfigEntry` reads through.
    private let access: any ConfigFileAccess
    /// The owner of config.json, which holds the config in memory while there is no file to read.
    private let owner: ConfigOwner
    /// Moves the pictures a save sweeps away to the Trash: the system Trash in the app, a fake one in a test.
    let trasher: any FileTrashing
    /// The config the draft starts on while there is no file: the config in memory the app holds, which Edit Bar
    /// starts from too, or the owner's document when the app gives none.
    private let inMemory: () -> ConfigDocument
    /// The bytes of the file the draft was loaded from, which a save checks against and which a write of the
    /// owner moves on to the bytes that write left. Nil when there was no file.
    private var entryData: Data?
    /// The file the last load read: the config path resolved of its symbolic link, as Edit Bar resolves it
    /// when it starts a session. It is the file the save writes and the file the message of a save names.
    /// Nil before the first load.
    private var editedFile: URL?
    /// True while `save()` runs, so the write the owner announces inside the save does not redraw the tab:
    /// the save tells the tab once itself at the end.
    private var isSaving = false
    /// The pictures the draft holds in memory, keyed by the name each is saved under. A save writes the ones
    /// the draft names before it writes config.json, and a save that reaches the file or a draft file ends them. A
    /// load, which Revert uses too, drops them with the rest of the draft.
    var pendingPictures: [String: PendingPicture] = [:]

    /// Builds the draft for the tab over `fileURL`, read through `access`, with the config owner `owner`
    /// holding the config the tab starts from while the file is missing. `inMemory` gives that config instead,
    /// which the app passes as the config in memory Edit Bar starts from; without it the owner's document is used.
    public init(
        fileURL: URL, access: any ConfigFileAccess, owner: ConfigOwner,
        inMemory: (() -> ConfigDocument)? = nil, trasher: any FileTrashing = SystemFileTrashing()
    ) {
        self.fileURL = fileURL
        self.access = access
        self.owner = owner
        self.trasher = trasher
        let ownersDocument: () -> ConfigDocument = { owner.document }
        self.inMemory = inMemory ?? ownersDocument
        // The owner keeps every handler for the life of the run, so self is captured weakly and a draft that
        // the tab left is not told of a write it no longer has a say in.
        owner.subscribe { [weak self] event in self?.configWritten(event) }
    }

    /// True while the draft differs from the config it started from, which is what the Save and the Revert
    /// row of the tab follow. A frozen draft is never dirty, since it has no change it may save or revert.
    public var isDirty: Bool {
        !isFrozen && (session?.isDirty ?? false)
    }

    /// Freezes the draft while Edit Bar holds the file, or thaws it when Edit Bar ends. Freezing changes what the draft
    /// answers, never its session. Only `follow(_:fallbackGroup:barWidth:)` calls it, from the lock step.
    public func setFrozen(_ frozen: Bool) {
        isFrozen = frozen
    }

    /// Does the one action that a lock step asks of the draft, which is how the draft follows the lock. The freeze
    /// is set first, so the action already sees the new state. Then the draft does nothing, or loads the file on the
    /// group it shows or else on `fallbackGroup` (the group the bar shows), or drops its session, or drops its session
    /// and loads the file again. The reload takes `fallbackGroup` and not the group the draft showed before Edit Bar,
    /// since the session goes first.
    public func follow(_ step: SessionLock.DraftStep, fallbackGroup: GroupID?, barWidth: CGFloat) {
        setFrozen(step.frozen)
        switch step.action {
        case .nothing:
            break
        case .load:
            load(layer: shownGroup ?? fallbackGroup, barWidth: barWidth)
        case .unload:
            // Edit Bar ended while the tab is off screen. It has nothing to draw, so it drops its session and loads the
            // file again when it is shown.
            unload()
        case .unloadThenLoad:
            // Edit Bar ended while the tab is on screen. The session goes first: a draft that still holds one keeps the
            // group it showed before Edit Bar, so the load would show that group. The load then reads the file on the
            // group Edit Bar shows, and the tab holds it as a clean session.
            unload()
            load(layer: fallbackGroup, barWidth: barWidth)
        }
    }

    /// The two lists of the tab, read from the draft, or nil while there is no draft. Both lists follow the
    /// shown group and its width, so the model is read again for every redraw.
    public var listModel: FunctionsListModel? {
        session.map { FunctionsListModel(session: $0) }
    }

    /// The group both lists show, or nil while there is no draft. The tab draws the switch of the group it
    /// reads from this, so a group switch changes the lists through the draft alone.
    public var shownGroup: GroupID? {
        session?.layer
    }

    /// Reads the config file and starts a draft on `layer` at `barWidth`, the way Edit Bar starts: the file's
    /// config when the file can be used, and the config in memory when there is no file. The draft counts the pin
    /// button as Edit Bar does, so its fit checks match the bar's. `layer` is the first group of the document when it
    /// is nil or is not a group of it, since a group the file does not have would leave both lists empty. Returns
    /// false, with `problem` saying why, when the file cannot be used.
    @discardableResult
    public func load(layer: GroupID?, barWidth: CGFloat) -> Bool {
        let file = ConfigLocation.editedFile(for: fileURL)
        editedFile = file
        pendingPictures = [:]
        guard let found = usableConfig(file: file) else { return false }
        entryData = found.entryData
        guard let group = Self.group(of: layer, in: found.config) else { return refuseLoad() }
        guard
            let started = EditSession(
                config: found.config, layer: group, barWidth: barWidth, pinWidth: ItemDefaults.pinWidth)
        else {
            return refuseLoad()
        }
        session = started
        problem = nil
        message = nil
        onChange?()
        return true
    }

    /// Saves the draft through the config owner, by the Edit Bar save rule: the file is replaced after a byte
    /// check with config.json.bak made first, a draft file goes beside it when the file changed, and nothing
    /// is written when the draft equals what was loaded. Returns nil when nothing is loaded, and while the draft is
    /// frozen, since then nothing is written.
    ///
    /// The pictures the draft holds are written beside the file before config.json, so a saved config never names a
    /// picture that is not on disk. A picture that cannot be written ends the save with its message, and config.json
    /// keeps its bytes. After a save that replaced config.json, the pictures no saved item names
    /// go to the Trash.
    ///
    /// The owner announces the write while it saves, so the open draft is moved onto the file the save wrote
    /// and a written save leaves the draft clean. The session is kept on every outcome, since a draft that
    /// did not reach the file is still the user's work and stays dirty so the tab can show what was not
    /// applied.
    @discardableResult
    public func save() -> EditSaveOutcome? {
        guard !isFrozen, let current = session, let file = editedFile else { return nil }
        let pictures = PictureStore(imagesFolder: Self.imagesFolder(beside: file), trasher: trasher)
        let outcome: EditSaveOutcome
        if let failure = savePictures(of: current.resultingConfig, file: file, to: pictures) {
            outcome = failure
        } else {
            outcome = saveConfig(current, file: file)
        }
        setMessage(after: outcome)
        finishPictures(after: outcome, saving: current, to: pictures)
        onChange?()
        return outcome
    }

    /// The `images` folder beside the file the draft writes, or nil while no load has found that file.
    var picturesFolder: URL? {
        editedFile.map(Self.imagesFolder(beside:))
    }

    /// The `images` folder beside the config file `file`, where a save writes its pictures.
    static func imagesFolder(beside file: URL) -> URL {
        file.deletingLastPathComponent().appending(path: "images", directoryHint: .isDirectory)
    }

    /// Saves `current` through the owner. The owner's announcement of its own write is held back until the save
    /// ends, so the tab is told once, at the end of `save()`.
    private func saveConfig(_ current: EditSession, file: URL) -> EditSaveOutcome {
        isSaving = true
        defer { isSaving = false }
        return owner.saveEdit(
            draft: current.resultingConfig, loaded: current.original, entryData: entryData, fileURL: file)
    }

    /// Ends the draft that a save left beside config.json. The draft is read again from the file, which
    /// the save left as it was, so the tab holds no changes. Edit Bar does the same after a draft save:
    /// it ends its edit and takes the layout the file held before the edit. The message stays, since it
    /// says where the changes went. Nothing happens while no draft is loaded. The tab calls this after
    /// `save()` answers `.draftWritten`, so a later Save writes nothing and does not write a second draft.
    public func reloadAfterDraftSave() {
        guard let current = session else { return }
        let note = message
        load(layer: current.layer, barWidth: current.barWidth)
        message = note
        onChange?()
    }

    /// Ends the draft without writing anything: the tab was left with no changes, so the session, the message
    /// and the problem of the file all go, and the bytes a save would check against go with them.
    public func unload() {
        session = nil
        entryData = nil
        pendingPictures = [:]
        message = nil
        problem = nil
        onChange?()
    }

    /// Puts the draft back to what the file holds, on the group and the width the tab showed, which is what
    /// the Revert button promises. Nothing happens while no draft is loaded, or while the draft is frozen.
    public func revert() {
        guard !isFrozen, let current = session else { return }
        load(layer: current.layer, barWidth: current.barWidth)
    }

    /// Takes the item `id` out of the shown group, so the Hidden list offers it again when it is a built-in or
    /// a spacer, and the owner keeps it for a custom item. Returns false when the bar refused it or when no
    /// draft is loaded.
    @discardableResult
    public func hide(_ id: String) -> Bool {
        apply { $0.remove(id) }
    }

    /// Shows the inventory entry `inventoryIndex` of the shown group at place `index` among the items. An entry
    /// the inventory does not offer is refused with the unknown item note, since it would land nowhere.
    @discardableResult
    public func show(inventoryIndex: Int, at index: Int) -> Bool {
        guard let current = session else { return false }
        guard current.inventory.indices.contains(inventoryIndex) else { return refuse(.unknownItem) }
        let entry = current.inventory[inventoryIndex]
        return apply { $0.insert(entry, at: index) }
    }

    /// Shows the inventory entry `inventoryIndex` after the Displayed item `id`, or at the end of the items,
    /// before the pinned group switch row, when `id` is nil or is not an item of the shown group. The pinned
    /// row has no item id, so it can never be the item an entry is shown after.
    @discardableResult
    public func show(inventoryIndex: Int, after id: String?) -> Bool {
        guard let current = session else { return false }
        guard current.inventory.indices.contains(inventoryIndex) else { return refuse(.unknownItem) }
        let entry = current.inventory[inventoryIndex]
        let place = Self.place(after: id, among: current.items)
        return apply { $0.insert(entry, at: place) }
    }

    /// Moves the item `id` so that it ends up at place `index` among the items, which is what a drag to a place
    /// asks for. Returns false, with the note for the reason, when the bar refused the place.
    @discardableResult
    public func move(_ id: String, to index: Int) -> Bool {
        apply { $0.move(id, to: index) }
    }

    /// Moves the item `id` one place up (`offset` is -1) or down (`offset` is +1) among the items. An offset that
    /// lands below the first item or past the last one is refused with the note for the invalid place, since the
    /// pinned group switch row is not an item and has no place of its own.
    @discardableResult
    public func move(_ id: String, by offset: Int) -> Bool {
        guard let current = session else { return false }
        guard let from = current.items.firstIndex(where: { $0.id == id }) else { return refuse(.unknownItem) }
        let target = from + offset
        guard target >= 0, target <= current.items.count - 1 else { return refuse(.invalidIndex) }
        return apply { $0.move(id, to: target) }
    }

    /// Resets the shown group: a prebuilt group goes back to its default items, and a user group is cleared, so its
    /// custom items wait in Hidden (`EditSession.resetOrClear`). The other groups of the draft keep their edits. The
    /// shown group is the one Reset acts on, so the tab needs no other input.
    @discardableResult
    public func resetGroup() -> Bool {
        apply { $0.resetOrClear() }
    }

    /// Shows another group, so both lists read that group while the draft of the others stays. A group the
    /// config does not have is refused with the unknown group note, since it would leave both lists empty.
    @discardableResult
    public func showGroup(_ group: GroupID) -> Bool {
        apply { $0.show(group) }
    }

    /// Sets the width of the bar the tab draws at, which decides which items the bar drops and so which rows
    /// are marked. Nothing happens when no draft is loaded, and the tab is not redrawn for the same width.
    public func setBarWidth(_ width: CGFloat) {
        guard var current = session, current.barWidth != width else { return }
        current.setBarWidth(width)
        session = current
        onChange?()
    }

    /// The config owner wrote config.json while the draft was open, so the open draft moves onto the file
    /// that is there now: it takes the document of the write as its baseline and the bytes of that write as
    /// the ones the next save checks against, and keeps the edits of the tab, so a later save goes over the
    /// new file instead of landing beside it. With no draft there is nothing to move and nothing to say. A frozen draft
    /// does not move: Edit Bar holds the file until it ends, and the tab then reads the file again.
    /// The tab is not redrawn while a save runs, since the save tells it once itself at the end.
    private func configWritten(_ event: ConfigWriteEvent) {
        guard !isFrozen, var current = session else { return }
        entryData = current.rebase(onto: event, entryData: entryData)
        session = current
        guard !isSaving else { return }
        onChange?()
    }

    /// The message the tab shows after `outcome`, by the report Edit Bar's Save uses with the save staying
    /// open on a failure: a save that could not be written says why, a draft that went beside the file says
    /// where the changes are, and a save that wrote the file or had nothing to write leaves nothing to say.
    private func setMessage(after outcome: EditSaveOutcome) {
        switch EditSaveReport.after(outcome, fileURL: fileURL, stayOnFailure: true) {
        case .stay(let text):
            message = text
        case .leave(let note):
            message = note
        }
    }

    /// The config a load takes and the bytes of the file it took, or nil when the file cannot be used, which
    /// then sets `problem`, drops the draft and tells the tab.
    private func usableConfig(file: URL) -> LoadedConfig? {
        switch EditStartRead.read(fileURL: file, access: access, inMemory: inMemory()) {
        case .refused(let note, let issue):
            session = nil
            entryData = nil
            message = nil
            problem = note
            if let issue {
                onIssue?(issue)
            }
            onChange?()
            return nil
        case .started(let config, let data):
            // A file with warnings is usable, so the tab reads it with each bad value at its default, exactly as
            // Edit Bar does, and the same read serves both.
            return LoadedConfig(config: config, entryData: data)
        }
    }

    /// The group a load shows: `layer` when it is a group of the config, and otherwise the first group of the
    /// document, which is always there for a config with a group. Nil only for a document with no group at all.
    private static func group(of layer: GroupID?, in config: ConfigDocument) -> GroupID? {
        if let layer, config.items(for: layer) != nil {
            return layer
        }
        return config.groups.first?.id
    }

    /// Ends a load that started no session, with the reason the tab shows: the group the tab asked for is not in
    /// the config, so both lists would be empty.
    private func refuseLoad() -> Bool {
        session = nil
        entryData = nil
        message = nil
        problem = "The group is not in the config."
        onChange?()
        return false
    }

    /// The place to put an item shown after `id`: after that item, or at the end of the items when `id` is nil
    /// or is not one of them. The pinned group switch row is not an item, so the end of the items is the place
    /// before it.
    private static func place(after id: String?, among items: [BarItem]) -> Int {
        guard let id, let at = items.firstIndex(where: { $0.id == id }) else { return items.count }
        return at + 1
    }

    /// Runs one edit on a copy of the session and keeps it when the bar applied it. A refused edit leaves the
    /// draft as it was and shows the note for the reason, and the tab is told of an applied edit and of a
    /// refusal whose message is new, so a repeat shows nothing for nothing. A frozen draft refuses every edit, with no
    /// note.
    func apply(_ edit: (inout EditSession) -> EditOutcome) -> Bool {
        guard !isFrozen, var current = session else { return false }
        switch edit(&current) {
        case .applied:
            store(current)
            return true
        case .refused(let reason):
            return refuse(reason)
        }
    }

    /// Keeps an edited copy as the draft: the message the last refusal left goes, and the tab is told once of the
    /// change. Every applied edit of the draft, of the bar and of the groups alike, is stored this way, and a frozen
    /// draft stores none.
    func store(_ edited: EditSession) {
        guard !isFrozen else { return }
        session = edited
        message = nil
        onChange?()
    }

    /// Refuses an edit with `reason`: the draft stays as it was, the note for the reason becomes the tab's
    /// message, and the tab is redrawn only when that note differs from the one it already shows.
    func refuse(_ reason: EditRefusal) -> Bool {
        refuse(note: EditRefusalNote.text(for: reason))
    }

    /// Refuses an edit with the note `text`: the draft stays as it was, the note becomes the tab's message, and the
    /// tab is redrawn only when `text` differs from the note it already shows. A frozen draft shows no note. Always
    /// returns false.
    @discardableResult
    func refuse(note text: String) -> Bool {
        guard !isFrozen, message != text else { return false }
        message = text
        onChange?()
        return false
    }
}

/// What a load took from the config file: the config the draft starts on and the bytes of the file it read,
/// nil when there was no file.
private struct LoadedConfig {
    /// The config of the file, or the config the owner holds when there is no file.
    let config: ConfigDocument
    /// The bytes of the file the draft read, which a save checks against, or nil when there was no file.
    let entryData: Data?
}
