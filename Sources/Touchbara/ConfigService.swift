import TouchbaraCore
import TouchbaraSystem

/// The state the launch flow left for this run: the config the bar and the menu use, the reason a file could
/// not be used, the warnings of a usable file, the one-time note about an old-format file, and the gate every
/// read and write of config.json goes through. A file that cannot be used leaves the defaults in place, is
/// never overwritten, and its reason is kept for the menu. A warning never disables a control. Main
/// thread only.
final class ConfigService {
    /// The config the bar and the menu run with. Each change of it is told to the observers once it is made
    /// (`observeChanges`), whichever route made it: a pin, a save, a setting or a write from another hand.
    private(set) var config: ConfigDocument {
        didSet {
            for handler in changeHandlers {
                handler()
            }
        }
    }
    /// The observers of the running config, in the order they subscribed. They live as long as the service.
    private var changeHandlers: [() -> Void] = []
    /// Why the file could not be used, or nil when it loaded (or was just created with the defaults).
    private(set) var message: String?
    /// The warnings of a usable file: each bad value that takes its default for this run. Empty when there
    /// are none.
    private(set) var warnings: [ConfigWarning]
    /// The one-time note that the old settings file was set aside, or nil. It stays until the file is written.
    private(set) var note: String?
    /// Every read and write of config.json in this run goes through this gate. It blocks the file after a failed
    /// set-aside that the user continued past, so the file is not touched again.
    let access: any ConfigFileAccess
    /// The one writer of config.json after launch. An implicit update it cannot write yet is kept in memory
    /// for the reason: the file is blocked, could not be used, holds bad values, or changed since the last
    /// read. Nothing uses an implicit update yet. Edit Bar's save goes through it, and every write that
    /// reached the file comes back as an event the running config adopts.
    let owner: ConfigOwner

    /// The start the launch flow decided before the app built anything else. Nothing is loaded here and no flow runs:
    /// the caller ran it, and its answers set the file's state for the rest of the run. The gate keeps every later read
    /// and write of config.json to that state.
    init(startup: ConfigStartup) {
        config = startup.config
        message = startup.message
        warnings = startup.warnings
        note = startup.note
        access = GatedConfigFiles(base: DiskConfigFiles(), state: startup.access)
        owner = ConfigOwner(
            startup: startup, configURL: AppSupportPaths.configFile, locate: ConfigLocation.editedFile(for:),
            access: access)
        // Every write that reached the file is taken into the running config, which keeps the bar height the
        // launch sized (`ConfigDocument.adopting`).
        owner.subscribe { [weak self] event in
            guard let self else { return }
            self.config = self.config.adopting(event.document)
        }
        if let text = startup.message {
            Log.app.error("\(text)")
        }
    }

    /// Pins `view` for `appKey`, the app in front, through the owner, the one writer of config.json. A pin
    /// the owner cannot write (the file is blocked, holds bad values or changed) is kept in the owner's
    /// document, so it is taken into the running config here either way, and the outcome says why it was
    /// not written.
    ///
    /// Only that app's entry of the running config changes (`PinAdoption.running`): the groups and the items
    /// of the run stay theirs, as do the height, the appearance and the return settings, whether or not the
    /// owner's document holds them. A refused or an unchanged pin leaves the running config alone. The
    /// subscriber above still adopts every write that reached the file, so this call carries the one entry.
    @discardableResult
    func pin(_ view: GroupID, appKey: String) -> ConfigUpdateOutcome {
        let report = PinWriter.pin(view, appKey: appKey, owner: owner)
        config = PinAdoption.running(
            config, appKey: appKey, operation: report.operation, outcome: report.outcome)
        return report.outcome
    }

    /// Sets the whole bar's main view: the Secondary Group pop-up of Settings, which is the main view of the bar under
    /// App Group. The bar pin never calls it, since it pins for the app in front (`pin`). The owner writes it through
    /// `DefaultGroupWriter`, and the running config takes it only when the owner took the change
    /// (`DefaultGroupAdoption.running`). Nothing else of the run moves.
    @discardableResult
    func setMainView(_ view: GroupID) -> ConfigUpdateOutcome {
        let report = DefaultGroupWriter.setMainView(view, owner: owner)
        config = DefaultGroupAdoption.running(config, operation: report.operation, outcome: report.outcome)
        return report.outcome
    }

    /// Chooses the Default Group, App Group or one group: the Default Group pop-up of Settings calls it. The owner
    /// writes it through `DefaultGroupWriter.choose`, which reads the group from the owner's document, and the running
    /// config takes the change only when the owner took it (`DefaultGroupAdoption.running`).
    @discardableResult
    func chooseDefaultGroup(_ choice: DefaultGroupChoice) -> ConfigUpdateOutcome {
        let report = DefaultGroupWriter.choose(choice, owner: owner)
        config = DefaultGroupAdoption.running(config, operation: report.operation, outcome: report.outcome)
        return report.outcome
    }

    /// Chooses what holding fn shows: one group of the file, or the next group. The holding-fn
    /// pop-up of Settings calls it. The owner writes it through `FnHoldWriter.choose`, which reads
    /// the group from the owner's document. The running config takes the change only when the owner
    /// took it (`FnHoldAdoption.running`). Nothing else of the run moves.
    @discardableResult
    func setFnHold(_ choice: FnHoldChoice) -> ConfigUpdateOutcome {
        let report = FnHoldWriter.choose(choice, owner: owner)
        config = FnHoldAdoption.running(config, operation: report.operation, outcome: report.outcome)
        return report.outcome
    }

    /// Removes the app's own choice of view for `bundleID`: the remove button of the list. The owner writes it through
    /// `AppChoiceWriter.remove`, and the running config takes the change only when the owner took it, as a pin does
    /// (`PinAdoption.running`).
    @discardableResult
    func removeAppChoice(bundleID: String) -> ConfigUpdateOutcome {
        let report = AppChoiceWriter.remove(bundleID: bundleID, owner: owner)
        config = PinAdoption.running(
            config, appKey: bundleID, operation: report.operation, outcome: report.outcome)
        return report.outcome
    }

    /// Saves the held changes of the apps list in one write: `AppChoiceWriter.apply` makes one owner update for
    /// all of `changes`, and the running config takes them only when the owner took the batch
    /// (`PinAdoption.running`). Nothing else of the run moves. The caller keeps its held changes when the outcome
    /// is refused.
    @discardableResult
    func saveAppChoices(_ changes: [AppChoiceChange]) -> ConfigUpdateOutcome {
        let report = AppChoiceWriter.apply(changes: changes, owner: owner)
        config = PinAdoption.running(config, operations: report.operations, outcome: report.outcome)
        return report.outcome
    }

    /// Sets the return settings of the bar: the seconds and the clicks of `policy`. The owner writes the two settings
    /// through `owner.update`, and the running config takes them only when the owner took the change
    /// (`ReturnAdoption.running`), as the take-over setting is taken. Nothing else of the run moves, and the caller
    /// hears the answer.
    @discardableResult
    func setReturn(_ policy: ReturnPolicy) -> ConfigUpdateOutcome {
        let outcome = owner.update {
            $0.returnSeconds = policy.seconds
            $0.returnClicks = policy.clicks
        }
        config = ReturnAdoption.running(config, policy: policy, outcome: outcome)
        return outcome
    }

    /// Keeps `handler` for the life of the service and calls it after every change of the running config. The Bar block
    /// of the General tab reads the bar again through it, so it shows a pin or a save that happened while it was open.
    func observeChanges(_ handler: @escaping () -> Void) {
        changeHandlers.append(handler)
    }

    /// Logs what a settings change did when the owner did not write it to the file: a change kept in memory says why,
    /// and a refused one says its reason. A written or unchanged change is silent, as a pin is
    /// (`BarContentController.logPin`).
    ///
    /// - Parameters:
    ///   - outcome: what the owner did with the change.
    ///   - change: the setting in words, which the log line starts with.
    static func logSettingsChange(_ outcome: ConfigUpdateOutcome, _ change: String) {
        switch outcome {
        case .written, .unchanged:
            break
        case .heldInMemory(let reason):
            Log.app.notice(
                "The \(change, privacy: .public) lasts for this run only: \(holdWords(reason), privacy: .public)"
            )
        case .refused(let message):
            Log.app.error("\(message)")
        }
    }

    /// Why a change is kept in memory, in words: the plain reason a case carries, and one line for each case that
    /// carries none of its own.
    private static func holdWords(_ reason: ConfigHoldReason) -> String {
        switch reason {
        case .blocked(let message), .fileUnusable(let message), .unreadable(let message),
            .writeFailed(let message):
            return message
        case .fileHasWarnings:
            return "the file holds a value a write would drop"
        case .fileChanged:
            return "the file is not what it was when the app started"
        }
    }

    /// Takes every field of a config that edit mode left, except the bar height, which stays as the app
    /// launched with: the bar panel and the screen reservation were sized with it, and edit mode does not
    /// change it. Edit mode starts its session from the config file as it is now, hand edits after launch
    /// included, and writes that file, so `saved` is what the file holds and every other field of it is
    /// taken, the six bar fields beside the height and any field added later alike
    /// (`ConfigDocument.adopting`). The config problem is cleared, because the file now holds a config that
    /// loads. When edit mode wrote the file, the warnings and the set-aside note are cleared too: the file
    /// now holds valid values, and the note lasts until the next save.
    func adopt(_ saved: ConfigDocument, fileWritten: Bool) {
        config = config.adopting(saved)
        message = nil
        if fileWritten {
            note = nil
            warnings = []
        }
    }
}
