import Testing

@testable import TouchbaraCore

/// The Run Script rows of the button sheet: whether OK and Add may act for the chosen file, and
/// the one note the sheet shows for the file's state. The state is read by the System layer and passed in.
@Suite("Button sheet: the Run Script rows")
struct ButtonSheetScriptStateTests {
    /// A Run Script draft that has chosen `path`, or none when `path` is empty.
    private static func scriptDraft(_ path: String) -> ButtonDraft {
        var draft = ButtonDraft(type: .runScript)
        draft.setScriptPath(path)
        return draft
    }

    /// The answer of the sheet for `draft` as a new button, with the state `state` of its file and the switch given as
    /// `scriptButtonsAreOff`.
    private static func answer(
        _ draft: ButtonDraft, state: ScriptState?, scriptButtonsAreOff: Bool = false
    ) -> ButtonSheetState {
        ButtonSheetState.answer(
            draft: draft, mode: .new, appIsMissing: false, isReadOnly: false, scriptState: state,
            scriptButtonsAreOff: scriptButtonsAreOff)
    }

    /// Input: a chosen script in the runnable state. Expected: OK allowed and no note. Why: a script that may run
    /// needs nothing more from the user.
    @Test("a runnable script can be added and shows no note")
    func runnableScriptIsAllowed() {
        let sheet = Self.answer(Self.scriptDraft("/scripts/deploy.sh"), state: .runnable)
        #expect(sheet.canConfirm)
        #expect(sheet.note == nil)
    }

    /// Input: a chosen script in each state that the file itself cannot fix (invalid path, AppleScript, missing, not
    /// executable, too large). Expected: OK disabled and the note of that state. Why: the file cannot run,
    /// so OK is disabled for each of these, a file too large to check included.
    @Test("a file that cannot run disables OK and shows the note of its state")
    func unusableFilesDisableOK() {
        let states: [ScriptState] = [.invalidPath, .appleScript, .missing, .notExecutable, .tooLarge]
        for state in states {
            let sheet = Self.answer(Self.scriptDraft("/scripts/deploy.sh"), state: state)
            #expect(!sheet.canConfirm, "\(state) must disable OK")
            #expect(sheet.note == state.note, "\(state) must show its own note")
        }
    }

    /// Input: a script not yet approved, and one that changed since it was approved. Expected: OK allowed in both,
    /// with no note for the first and the changed note for the second. Why: Add or OK approves the file as it is
    /// now, so these two are what OK is for.
    @Test("a script not yet approved or changed keeps OK enabled")
    func approvableScriptsKeepOK() {
        let notApproved = Self.answer(Self.scriptDraft("/scripts/deploy.sh"), state: .notApproved)
        #expect(notApproved.canConfirm)
        #expect(notApproved.note == nil)
        let changed = Self.answer(Self.scriptDraft("/scripts/deploy.sh"), state: .changed)
        #expect(changed.canConfirm)
        #expect(changed.note == ScriptState.changed.note)
    }

    /// Input: a script that can be approved, while script buttons are switched off. Expected: Add stays allowed, the
    /// off warning shows, and the note line stays empty, since the warning says the same words. Why: a button
    /// saved while the switch is off waits dimmed until the switch turns on, and the message must not show twice.
    @Test("with script buttons off, Add stays enabled, the off warning shows, and the note line stays empty")
    func offKeepsAddAndShowsTheWarningOnly() {
        let sheet = Self.answer(
            Self.scriptDraft("/scripts/deploy.sh"), state: .notApproved, scriptButtonsAreOff: true)
        #expect(sheet.canConfirm)
        #expect(sheet.showsScriptOffWarning)
        #expect(sheet.note == nil)
    }

    /// Input: no script chosen yet, so the path is empty and the state reads as an invalid path. Expected: OK disabled
    /// and no note, because the field itself says "No script chosen". Why: an empty path is not a bad path, so it must
    /// not show the invalid path note.
    @Test("no script chosen disables OK and shows no note")
    func noScriptChosenShowsNoNote() {
        let sheet = Self.answer(Self.scriptDraft(""), state: .invalidPath)
        #expect(!sheet.canConfirm)
        #expect(sheet.note == nil)
    }

    /// Input: a Send Shortcut draft given a script state. Expected: the same answer as with no script state. Why: the
    /// script rows belong to Run Script only, so the other kinds keep their answer.
    @Test("a draft that is not a script ignores the script state")
    func otherKindsIgnoreTheScriptState() {
        let draft = ButtonDraft(type: .sendShortcut)
        #expect(Self.answer(draft, state: .missing) == Self.answer(draft, state: nil))
    }

    /// Input: a Run Script draft whose file is runnable, while script buttons are off, and the same draft once they are
    /// on. Expected: the off warning shows only while they are off, whatever the state of the file. Why: the warning
    /// under the Script row says why a saved button waits, and it goes once the switch is on.
    @Test("the off warning shows only while script buttons are off")
    func offWarningFollowsTheSwitch() {
        let draft = Self.scriptDraft("/scripts/deploy.sh")
        #expect(Self.answer(draft, state: .runnable, scriptButtonsAreOff: true).showsScriptOffWarning)
        #expect(!Self.answer(draft, state: .runnable, scriptButtonsAreOff: false).showsScriptOffWarning)
    }

    /// Input: an Add or OK whose approval could not be written, with the state of the file. Expected: the words that
    /// say the file was not approved for a state with no note of its own (a file that could be approved but was not
    /// approved), and nothing for a state that already gives its own note, or when no state is known. Why: OK must
    /// never fail silently, and a state that says why keeps its own note.
    @Test("a refused approval says the file was not approved, unless the state gives its own note")
    func refusedApprovalSaysSoUnlessTheStateHasANote() {
        let words = ButtonSheetState.notApprovedNote
        #expect(ButtonSheetState.approvalFailureNote(scriptState: .notApproved) == words)
        #expect(ButtonSheetState.approvalFailureNote(scriptState: .changed) == nil)
        #expect(ButtonSheetState.approvalFailureNote(scriptState: .notExecutable) == nil)
        #expect(ButtonSheetState.approvalFailureNote(scriptState: nil) == nil)
    }

    /// Input: a chosen script in each state that the file itself cannot fix (invalid path, AppleScript, missing, not
    /// executable, too large), with script buttons on and then off. Expected: OK disabled, the note of that state, and
    /// the off warning exactly while the switch is off. Why: the state of the file decides OK and its note, so a switch
    /// that is off must not hide why the file cannot run.
    @Test("a file that cannot run disables OK and shows its note, with script buttons on or off")
    func unusableFilesDisableOKWhileTheSwitchIsOff() {
        let states: [ScriptState] = [.invalidPath, .appleScript, .missing, .notExecutable, .tooLarge]
        for switchIsOff in [false, true] {
            for state in states {
                let sheet = Self.answer(
                    Self.scriptDraft("/scripts/deploy.sh"), state: state, scriptButtonsAreOff: switchIsOff)
                #expect(!sheet.canConfirm, "\(state) must disable OK, switch off: \(switchIsOff)")
                #expect(
                    sheet.note == state.note, "\(state) must show its own note, switch off: \(switchIsOff)")
                #expect(sheet.showsScriptOffWarning == switchIsOff, "the off warning follows the switch")
            }
        }
    }

    /// Input: a script not yet approved, and one that changed since it was approved, while script buttons are off.
    /// Expected: OK allowed in both, the changed note for the second and no note for the first, and the off warning
    /// shown. Why: Add or OK approves the file as it is now, and the switch does not stop that.
    @Test("with script buttons off, a script that can be approved keeps OK enabled")
    func approvableScriptsKeepOKWhileTheSwitchIsOff() {
        let draft = Self.scriptDraft("/scripts/deploy.sh")
        let notApproved = Self.answer(draft, state: .notApproved, scriptButtonsAreOff: true)
        #expect(notApproved.canConfirm)
        #expect(notApproved.note == nil)
        #expect(notApproved.showsScriptOffWarning)
        let changed = Self.answer(draft, state: .changed, scriptButtonsAreOff: true)
        #expect(changed.canConfirm)
        #expect(changed.note == ScriptState.changed.note)
        #expect(changed.showsScriptOffWarning)
    }

    /// Input: a refused approval for each state that the file itself refuses. Expected: none of them gives the words
    /// that say the file could not be read, since each gives its own note. Why: a file that the read judged refused
    /// must never be reported as one that could not be read, whatever the switch says.
    @Test("a file that cannot run never gets the could-not-be-read words")
    func refusedFilesNeverGetTheCouldNotBeReadWords() {
        let states: [ScriptState] = [.invalidPath, .appleScript, .missing, .notExecutable, .tooLarge]
        for state in states {
            #expect(
                ButtonSheetState.approvalFailureNote(scriptState: state) == nil, "\(state) has its own note")
        }
    }

    /// Input: every kind of button except Run Script, each with script buttons off. Expected:
    /// none of them shows the off warning. Why: the warning belongs to the Run Script row, and the
    /// sheet reads the switch for every kind, so the kind check alone keeps the warning out of the
    /// Open App, Open Website and Send Shortcut sheets.
    @Test("a draft that is not a script never shows the off warning, whatever the switch says")
    func otherKindsNeverShowTheOffWarning() {
        for type in ButtonSheetState.kinds where type != .runScript {
            let sheet = Self.answer(ButtonDraft(type: type), state: nil, scriptButtonsAreOff: true)
            #expect(!sheet.showsScriptOffWarning, "\(type) must not show the off warning")
        }
    }
}
