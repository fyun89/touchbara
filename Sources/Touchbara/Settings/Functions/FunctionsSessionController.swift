import CoreGraphics
import Foundation
import TouchbaraCore
import TouchbaraSystem

/// The state of the Settings > Functions tab, and nothing but that: it holds no view. It joins the four parts
/// the tab is built of: `FunctionsDraft`, the session both lists read; `SessionLock`, the rule that keeps
/// the tab and Edit Bar from editing config.json at once; `ConfigNotifier`, which posts what a save could not
/// reach; and `ConfigIssue`, the notice a save raises. Every change of the lock goes through `apply(_:)`, so
/// the lock and what the tab shows can never drift apart. Main thread only.
final class FunctionsSessionController {
    /// The draft the tab edits, which is the only state the two lists of the tab read.
    let draft: FunctionsDraft
    /// Who holds the editing now, by the pure rule `SessionLock`.
    private(set) var lock: SessionLock
    /// True when the last save failed, which is when the tab draws its message line red. Cleared by the next
    /// edit, load, revert or save.
    private(set) var lastSaveFailed: Bool
    /// The kind of the button this run added last, which the next New Button... sheet starts on, or nil
    /// before any.
    private(set) var lastAddedButtonType: ButtonType?
    /// Called after anything the tab shows may have changed: the draft, the lock, or a save.
    var onChange: (() -> Void)?
    /// Called before the draft is saved or reverted, by every caller alike (the tab's buttons, the leave question and a
    /// quit), so an open name edit ends first and its name is part of what the save or the revert answers. The tab sets
    /// it, since the tab owns the list the name is typed in.
    var willSettle: (() -> Void)?

    /// Raises the notices of a save that did not reach config.json.
    private let notifier: ConfigNotifier
    /// The group the bar shows now, which the tab starts on when it has no draft of its own yet.
    private let shownGroup: () -> GroupID?
    /// The width the bar is drawn at now, which decides which items the bar drops.
    private let barWidth: () -> CGFloat
    /// Called when a save wrote the file: the app adopts it and rebuilds the bar.
    private let onSaved: () -> Void
    /// Ends Edit Bar, which is the same action as the menu's Save.
    private let finishEditBar: () -> Void
    /// The apps the Hidden list lists from the Applications folders, and the state of the reading that finds them.
    private let installed: FunctionsInstalledApps
    /// What Herdr's keys file says the key of each app button does, by the button's id. Only `readHerdrKeys` sets
    /// it, so the Hidden list takes its answers without reading the file each time it is built.
    private var herdrKeyAnswers: [String: HerdrKeyAnswer] = [:]
    /// True while the Functions tab is on screen, so a reload after Edit Bar ended knows whether to load.
    private var isTabShown = false
    /// True while `save()` runs, so that a change the save itself makes in the draft is not taken as news
    /// that clears the failure the save is about to answer with.
    private var isSaving = false

    /// Builds the controller over the draft `draft`, which raises its notices through `notifier`. The tab
    /// starts on the group `shownGroup()` names, at the width `barWidth()` gives, and the app is told when a
    /// save wrote the file (`onSaved`) and when Edit Bar is to end (`finishEditBar`). The draft is asked to
    /// tell every change of its own here, so the lock hears whether the draft has changes and the tab hears
    /// of everything through this controller alone.
    init(
        draft: FunctionsDraft, notifier: ConfigNotifier, shownGroup: @escaping () -> GroupID?,
        barWidth: @escaping () -> CGFloat, onSaved: @escaping () -> Void, finishEditBar: @escaping () -> Void,
        installed: FunctionsInstalledApps = FunctionsInstalledApps.standard()
    ) {
        self.draft = draft
        self.notifier = notifier
        self.shownGroup = shownGroup
        self.barWidth = barWidth
        self.onSaved = onSaved
        self.finishEditBar = finishEditBar
        self.installed = installed
        lock = .free
        lastSaveFailed = false
        // A reading that ends or waits draws the tab again, as a change of the draft does.
        installed.onChange = { [weak self] in
            self?.onChange?()
        }
        // The draft keeps the handler for the life of the run, so self is captured weakly and a controller
        // the app left is not told of a draft it no longer has a say in.
        draft.onChange = { [weak self] in
            self?.draftChanged()
        }
        // A file the draft cannot use is raised as Edit Bar raises it, through the same notifier.
        draft.onIssue = { [weak self] issue in
            self?.notifier.raise(issue)
        }
    }

    /// True while the lists are drawn unusable: Edit Bar holds the file, or the config file cannot be used.
    var isReadOnly: Bool {
        lock.tabIsReadOnly || draft.problem != nil
    }

    /// True while the draft differs from the config it started from, which is what Save and Revert follow. A read-only
    /// tab has nothing of its own to save or revert, so this is false while the tab is read-only.
    var hasUnsavedChanges: Bool {
        !isReadOnly && draft.isDirty
    }

    /// The line the read-only tab shows, or nil when the tab is not read-only.
    var readOnlyLine: String? {
        lock.tabReadOnlyLine
    }

    /// Why the config file cannot be used, which the tab shows and which disables both lists, or nil when the
    /// file was read.
    var problem: String? {
        draft.problem
    }

    /// True when Edit Bar may take the file over, which is what the status menu reads to enable its item.
    var allowsEditBar: Bool {
        lock.allowsEditBar
    }

    /// Why Edit Bar is refused, or nil. The status menu adds its own "Edit: " prefix, so this carries none.
    var editBarNotice: String? {
        lock.editBarNotice
    }

    /// The tab came on screen: the lock takes the tab's session and the tab loads the file, or takes no
    /// session at all while Edit Bar holds the file.
    func tabShown() {
        isTabShown = true
        // The keys are read before the draft loads, so the first list drawn already has them.
        readHerdrKeys()
        apply(.tabShown)
        installed.startReading()
    }

    /// The window came to the front while the Functions tab is shown. The Applications folders and Herdr's keys file
    /// are read again, since an app may have been installed or removed, or a key remapped, while the window was away.
    func windowBecameKey() {
        guard isTabShown else { return }
        readHerdrKeys()
        installed.startReading()
    }

    /// The Hidden list of the shown group for `query`, with the apps and the Herdr keys the last readings found, or nil
    /// while no draft is loaded.
    func hiddenList(query: String) -> HiddenList? {
        guard let edit = draft.session else { return nil }
        let keyAnswers = herdrKeyAnswers
        return HiddenList(
            session: edit, installed: installed.apps, ownBundleID: Bundle.main.bundleIdentifier,
            missingPaths: Self.missingAppPaths(in: edit), bundleIDOfApp: installed.bundleID(ofApp:),
            pathKey: FunctionsInstalledApps.key(for:), appCommandTable: AppCommandTable.rows,
            appCommandKeyAnswer: { keyAnswers[$0.buttonID] ?? .shippedDefault }, query: query)
    }

    /// The rows the Hidden list draws for `query`: its headings, entries and messages, with the state of the Apps
    /// reading now. Nil while no draft is loaded.
    func hiddenDisplayRows(query: String) -> [HiddenDisplayRow]? {
        hiddenList(query: query).map {
            HiddenDisplay.rows(of: $0, apps: installed.status, readingRunning: installed.isReading)
        }
    }

    /// The paths of the apps the shown group and its offers open that are not on the disk. The Hidden list gives
    /// these the "App not found" detail.
    private static func missingAppPaths(in edit: EditSession) -> Set<String> {
        let paths = (edit.inventory + edit.items).compactMap { HiddenSection.appURL(of: $0)?.path }
        return Set(paths.filter { !FileManager.default.fileExists(atPath: $0) })
    }

    /// Reads Herdr's keys file once into the answers of the app buttons, one for each row of the command table.
    /// It is read when the tab is shown and when its window comes to the front, the points at which the Applications
    /// folders are read too. It is not read while the Hidden list is built, since the list is built at each search
    /// keystroke. A press on a bar button reads the file itself, so a remapped key never runs on a stale answer.
    private func readHerdrKeys() {
        let home = ScriptEnvironmentBuilder.current()?.home ?? NSHomeDirectory()
        let text = HerdrKeysFile(homeDirectory: URL(fileURLWithPath: home, isDirectory: true)).text()
        herdrKeyAnswers = Dictionary(
            uniqueKeysWithValues: AppCommandTable.rows.map { row in
                (row.buttonID, HerdrKeyMap.lookup(keyName: row.shippedKey, in: text))
            })
    }

    /// The tab went off screen: the lock lets the file go and, with it, the draft, since the window's sheet
    /// has already resolved any change. A dirty draft is kept, so the lock keeps the draft too and nothing is
    /// unloaded until that draft is clean.
    func tabHidden() {
        isTabShown = false
        apply(.tabHidden)
        if lock == .free {
            draft.unload()
        }
    }

    /// Ends an open name edit of the tab through `willSettle`, so the leave question reads a name still being typed
    /// as the draft will hold it. A save, a revert and a quit already call `willSettle` themselves.
    func settlePendingEdit() {
        willSettle?()
    }

    /// Writes the draft through the config owner by the one save rule Edit Bar's Save uses, raises the notice of a
    /// save that did not reach the file, and lets the app adopt the file when the save wrote it. A draft that went
    /// beside the file is ended the way Edit Bar ends its own: the draft reads the file again, with its
    /// message kept. Returns true when the save left nothing for the user to answer, and false when it went
    /// beside the file or failed. With no draft loaded, or while the tab is read-only, there is nothing to answer, so that returns true
    /// too, and nothing is written.
    @discardableResult
    func save() -> Bool {
        guard !isReadOnly else { return true }
        willSettle?()
        isSaving = true
        let outcome = draft.save()
        if case .draftWritten? = outcome {
            draft.reloadAfterDraftSave()
        }
        isSaving = false
        guard let outcome else { return true }
        lastSaveFailed = Self.isFailure(outcome)
        if let issue = EditSaveNotice.issue(for: outcome) {
            notifier.raise(issue)
        }
        if outcome == .written {
            onSaved()
        }
        // The draft redraws the tab while the save runs, but the red line of a failure is set after that, so the save
        // tells the tab once more at its end.
        onChange?()
        return Self.settles(outcome)
    }

    /// Remembers the kind of a button the builder added, so the next sheet of this run starts on that kind.
    func buttonAdded(_ type: ButtonType) {
        lastAddedButtonType = type
    }

    /// Puts the draft back to what the file holds on the group and the width the tab showed, and takes the
    /// red message line with it, since a reverted draft is the file again. A read-only tab keeps its draft as it is.
    func revert() {
        guard !isReadOnly else { return }
        willSettle?()
        lastSaveFailed = false
        draft.revert()
    }

    /// Ends Edit Bar, by the same action as the menu's Save, so the two places do one thing.
    func doneEditingBar() {
        finishEditBar()
    }

    /// Edit Bar started: the lists are read-only from now on. The draft the tab holds is kept, greyed, and the tab
    /// loads one when it holds none.
    func editBarStarted() {
        apply(.editBarStarted)
    }

    /// Edit Bar ended: the tab reloads the file when it is on screen, so it never shows the session it held before the
    /// bar wrote. A tab that is not on screen drops that session instead.
    func editBarEnded() {
        apply(.editBarEnded)
    }

    /// The bar is drawn at `width` now, so the items it drops and the rows the tab marks are measured again.
    func barWidthChanged(_ width: CGFloat) {
        draft.setBarWidth(width)
    }

    /// A signal (SIGINT, SIGTERM, SIGHUP) cannot wait for an answer, so a draft with changes is saved at once and a
    /// draft without changes is left alone, as is a read-only tab. A quit from the menu asks first (`QuitFlow`), and a
    /// full screen window or a closed lid leaves this draft as it is.
    func saveForSystem() {
        guard !isReadOnly else { return }
        willSettle?()
        guard draft.isDirty else { return }
        save()
    }

    /// The one way the lock changes: the rule answers `event` with the lock and what the draft must do about it, this
    /// performs that, and the tab is told afterwards to redraw.
    private func apply(_ event: SessionLock.Event) {
        let step = lock.draftStep(after: event, holdsSession: draft.session != nil, tabShown: isTabShown)
        lock = step.lock
        // The draft freezes or thaws, then does its one action, all inside `follow`, which the tests cover.
        draft.follow(step, fallbackGroup: shownGroup(), barWidth: barWidth())
        onChange?()
    }

    /// True when `outcome` leaves nothing for the user to answer: the file was written, or there was nothing to write.
    /// A save that went beside the file or failed keeps the window and the tab where they are, so the tab can say why.
    private static func settles(_ outcome: EditSaveOutcome) -> Bool {
        switch outcome {
        case .written, .unchanged:
            return true
        case .draftWritten, .failed:
            return false
        }
    }

    /// True when `outcome` says nothing was written, which is the one outcome the tab answers with the red
    /// message line. A pattern match is used because `.failed` carries a message and so cannot be compared
    /// with `==`, while `.written` and `.unchanged` can.
    private static func isFailure(_ outcome: EditSaveOutcome) -> Bool {
        if case .failed = outcome {
            return true
        }
        return false
    }

    /// A change of the draft the draft itself reported: the red line goes, unless the change came from a
    /// save, which answers with its own outcome. The lock then hears whether the draft still has changes, and
    /// `apply` tells the tab of all of it.
    private func draftChanged() {
        if !isSaving {
            lastSaveFailed = false
        }
        apply(.draftChanged(isDirty: draft.isDirty))
    }
}
