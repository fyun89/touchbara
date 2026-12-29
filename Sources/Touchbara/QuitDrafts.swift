import Foundation
import TouchbaraSystem

/// The Edit Bar as the holder of a bar draft a quit asks about. `EditModeController` holds the draft, a drag
/// in progress and the save, so every member here only passes the question through to it and adds nothing of
/// its own. Main thread only.
final class EditBarQuitDraft: QuitBarDraft {
    /// The edit bar whose changes the quit asks about.
    private let edit: EditModeController

    /// An adapter over the edit bar `edit`, which answers every question of the quit.
    init(edit: EditModeController) {
        self.edit = edit
    }

    /// The bar is the one over the config file, so a question and a refusal name it that way.
    var source: QuitBarSource { .editBar }

    /// Whether the bar holds changes that are not in the config file. Read once per quit, after `settle()`.
    var hasUnsavedChanges: Bool { edit.hasUnsavedChanges }

    /// Ends an open name edit and cancels a drag or a resize, so the changes read next are what a drag made.
    func settle() {
        edit.settleForQuit()
    }

    /// Writes the changes to the config file and says what came of it: a save that left the file holding the
    /// draft is finished, and any other save refuses with the reason the quit shows.
    func save() -> QuitSaveResult {
        edit.saveForQuit()
    }

    /// Throws the changes away, so the bar goes back to the layout the file held when the edit started.
    func discard() {
        edit.discardForQuit()
    }
}

/// The Settings Functions tab as the holder of a bar draft, so a quit asks the same question of it as it asks
/// of the Edit Bar. `FunctionsSessionController` answers: it holds the draft, its open name edit and the save
/// the tab's own buttons use. The one thing this adapter adds is the reason a save that did not finish
/// refuses with, read from the line the tab shows once that save has run. Main thread only.
final class FunctionsQuitDraft: QuitBarDraft {
    /// What a save that did not finish refuses with when the tab has no line to show.
    private static let unfinishedSave = "The changes could not be saved."

    /// The Functions tab session whose changes the quit asks about.
    private let session: FunctionsSessionController

    /// An adapter over the Functions tab session `session`, which answers every question of the quit.
    init(session: FunctionsSessionController) {
        self.session = session
    }

    /// The bar is the one of the Functions tab, so a question and a refusal name it that way.
    var source: QuitBarSource { .functions }

    /// Whether the tab holds changes that are not in the config file. Read once per quit, after `settle()`.
    /// A read-only tab holds nothing of its own to write, so the controller answers false while it is one.
    var hasUnsavedChanges: Bool { session.hasUnsavedChanges }

    /// Ends an open name edit of the tab, so the changes read next hold a name still being typed, as the
    /// tab's own Save and Revert see it.
    func settle() {
        session.settlePendingEdit()
    }

    /// Writes the changes to the config file and says what came of it: true from the controller is a save
    /// that left nothing to answer, so the quit goes on, and anything else refuses with the reason the tab
    /// shows now.
    func save() -> QuitSaveResult {
        guard session.save() else {
            return .refused(reason: refusalReason)
        }
        return .finished
    }

    /// Throws the changes away: the draft is the config file again, and the red line of a failed save goes
    /// with it. A read-only tab keeps its draft, and that draft holds nothing a quit has to save.
    func discard() {
        session.revert()
    }

    /// The reason a save that did not finish refuses with: the line the tab shows after that save, read here
    /// and not before it ran, or the fallback when the tab has nothing to say. A blank line says nothing, so
    /// it falls back too.
    private var refusalReason: String {
        let shown = session.draft.message
        if let shown, !shown.isEmpty {
            return shown
        }
        return Self.unfinishedSave
    }
}

/// The Settings Appearance tab as the holder of an unapplied look: whatever `SettingsDraftHolding` the window
/// shows answers the question, which today is the Appearance tab. The draft is applied before any bar saves,
/// so the file a bar writes holds both changes. This adapter passes the calls through, and gives the
/// reason an apply that did not finish refuses with: the line the tab showed after that apply, then why the
/// config file cannot be used, then a plain line of its own. Main thread only.
final class AppearanceQuitDraft: QuitAppearanceDraft {
    /// What an apply that did not finish refuses with when neither the tab nor the config file has a line.
    private static let unfinishedApply = "The appearance changes could not be applied."

    /// The tab whose unapplied look the quit asks about.
    private let holder: SettingsDraftHolding
    /// Why the config file cannot be used at this moment, or nil. Read after the apply ran, so a look the
    /// file refused carries the reason the file gives when the tab has no line of its own.
    private let fileProblem: () -> String?

    /// An adapter over the draft holder `holder`, with `fileProblem` giving the problem of the config file at
    /// the moment it is read.
    init(holder: SettingsDraftHolding, fileProblem: @escaping () -> String?) {
        self.holder = holder
        self.fileProblem = fileProblem
    }

    /// Whether the tab holds a look the user changed and the app has not applied. Read once per quit.
    var hasUnappliedDraft: Bool { holder.hasUnappliedDraft }

    /// Puts the draft in place and says what came of it: true from the holder is a draft that is clean after
    /// the apply, so the quit goes on, and anything else refuses with the first reason that has words to say.
    func apply() -> QuitSaveResult {
        guard holder.applyDraft() else {
            return .refused(reason: refusalReason)
        }
        return .finished
    }

    /// Throws the draft away: the look of the bar is back and the draft is clean again, which cannot refuse.
    func discard() {
        holder.discardDraft()
    }

    /// The reason an apply that did not finish refuses with, in the order the holder is asked: the line the
    /// tab showed after that apply, then why the config file cannot be used, then the plain fallback. Each is
    /// read after the apply ran, so it names what that apply just met. A blank line says nothing and passes
    /// over, so a refusal always has words to show.
    private var refusalReason: String {
        if let line = holder.lastApplyLine, !line.isEmpty {
            return line
        }
        if let line = fileProblem(), !line.isEmpty {
            return line
        }
        return Self.unfinishedApply
    }
}

/// The General tab's apps list as the holder of its held changes, so a quit asks the same question of it as of the
/// other holders. `GeneralSettingsViewController` answers, since it holds the list and its Save and Cancel; this
/// adapter passes the calls through and gives the reason a save that did not finish refuses with. Main thread only.
final class AppChoicesQuitDraft: QuitAppChoicesDraft {
    /// What a save that did not finish refuses with when the list has no line to show.
    private static let unfinishedSave = "The apps list changes could not be saved."

    /// The tab whose apps list holds the changes the quit asks about.
    private let holder: SettingsDraftHolding

    /// An adapter over the draft holder `holder`, which is the General tab.
    init(holder: SettingsDraftHolding) {
        self.holder = holder
    }

    /// Whether the apps list holds a change that Save has not written. Read once per quit.
    var hasUnsavedChanges: Bool { holder.hasUnappliedDraft }

    /// Writes the held changes: true from the holder is a save after which no stop stands, so the quit goes on, and
    /// anything else refuses with the reason the list shows now.
    func save() -> QuitSaveResult {
        guard holder.applyDraft() else {
            return .refused(reason: refusalReason)
        }
        return .finished
    }

    /// Throws the held changes away, so the list shows the file again. This cannot refuse.
    func discard() {
        holder.discardDraft()
    }

    /// The reason a save that did not finish refuses with: the line the list shows after that save, or the plain line
    /// of its own when the list has nothing to say. A blank line says nothing, so it falls back too.
    private var refusalReason: String {
        if let line = holder.lastApplyLine, !line.isEmpty {
            return line
        }
        return Self.unfinishedSave
    }
}
