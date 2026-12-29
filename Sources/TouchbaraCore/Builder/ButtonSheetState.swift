/// How the button sheet was opened: for a new button, or for an edit of a button that is on `groups` groups.
public enum ButtonSheetMode: Equatable, Sendable {
    /// A new button: New Button... opened the sheet.
    case new
    /// An edit of a button that is on `groups` groups of the config, which the copies caption counts.
    case edit(groups: Int)
}

/// The target row of the sheet: the one row that names what a button does.
public enum ButtonSheetTarget: Equatable, Sendable {
    /// The App row, for Open App.
    case app
    /// The Address row, for Open Website.
    case address
    /// The Shortcut row, for Send Shortcut.
    case shortcut
    /// The Script row, for Run Script: the chosen file, its Choose button and the caption under it.
    case script
}

/// What the button sheet shows and allows for one draft. Pure: the sheet asks here for each answer and sets
/// its controls from it, so no rule lives in a view.
public struct ButtonSheetState: Equatable, Sendable {
    /// The kinds the Type pop-up lists in this build, in order. Run Script came last.
    public static let kinds: [ButtonType] = [.openApp, .openWebsite, .sendShortcut, .runScript]

    /// The words a refused approval shows when the state of the chosen script gives no note of its own: the file was
    /// read, but no approval was recorded. Add or OK never fails silently.
    public static let notApprovedNote = "This file could not be read, so it was not approved."

    /// The note of a Run Script draft's Add or OK when its approval could not be written: `notApprovedNote` unless the
    /// state of the file already gives its own note, and nil when no state is known. The state is the file's own state
    /// (`ScriptRule.fileState`), which is never `off`, so the note names the file's fault whatever the switch says.
    public static func approvalFailureNote(scriptState: ScriptState?) -> String? {
        guard let scriptState, scriptState.note == nil else { return nil }
        return notApprovedNote
    }

    /// True when Add (new) or OK (edit) is allowed: the target is complete, the title is not blank, and a chosen app is
    /// still where it was.
    public let canConfirm: Bool
    /// The one note line the sheet shows, or nil. The note of the target comes first, then the title's note, since the
    /// target is the field above the title, and the note of a missing picture comes last, since the icon is below both.
    public let note: String?
    /// The copies caption of an edit on two or more groups, or nil.
    public let copiesCaption: String?
    /// True when Delete Button... shows: edit mode only.
    public let showsDelete: Bool
    /// True when the sheet opens with focus on Title, which is edit mode.
    /// A new button opens on the Type pop-up.
    public let startsOnTitle: Bool
    /// True when the sheet must close unchanged, because Edit Bar holds the file or the config cannot be used.
    public let closes: Bool
    /// True when the warning that Accessibility is missing shows under the shortcut captions. Send
    /// Shortcut only, while Accessibility is missing. Add stays allowed, since the button works once the
    /// permission is given.
    public let showsAccessibilityWarning: Bool
    /// True when the warning that script buttons are off shows under the Script row: a Run Script draft while the
    /// switch is off.
    public let showsScriptOffWarning: Bool
    /// The one target row that shows for the draft's kind: the App row, the Address row, the Shortcut row or
    /// the Script row.
    public let target: ButtonSheetTarget?

    /// The kind a new sheet starts on, which is the kind last added in this run, or Open App before any was added
    /// A kind the type menu does not list falls back to Open App, so the sheet never opens on a type it cannot
    /// show.
    public static func startingType(lastAdded: ButtonType?) -> ButtonType {
        guard let lastAdded, ButtonTypeMenu.types.contains(lastAdded) else { return .openApp }
        return lastAdded
    }

    /// The answer for `draft` shown in `mode`. `appIsMissing` says the chosen app's file is no longer where it was.
    /// The sheet reports that and refuses OK until the app is chosen again or the kind changes. `isReadOnly`
    /// says the tab is read-only, so the sheet must close unchanged. `accessibilityIsMissing` says the
    /// permission is not given, which the warning under the shortcut captions reports. `pictureIsMissing`
    /// says the picture the draft names cannot be read, which the note of a picture icon reports; Add or OK
    /// stays allowed for it. `scriptState` is the state of the chosen script's file, read by the System
    /// layer, for a Run Script draft: the file's own state with the switch ignored, which is never `off`.
    /// `scriptButtonsAreOff` says the switch is off, which the off warning under the Script row reports, and
    /// which leaves Add or OK as the file allows.
    public static func answer(
        draft: ButtonDraft, mode: ButtonSheetMode, appIsMissing: Bool, isReadOnly: Bool,
        accessibilityIsMissing: Bool = false, pictureIsMissing: Bool = false, scriptState: ScriptState? = nil,
        scriptButtonsAreOff: Bool = false
    ) -> ButtonSheetState {
        let movedApp = appIsMissing && draft.type == .openApp && draft.appURL != nil
        return ButtonSheetState(
            canConfirm: draft.canAdd && !movedApp && scriptAllows(draft, state: scriptState),
            note: movedApp
                ? ButtonSheetWords.appMovedNote
                : note(of: draft, mode: mode, pictureIsMissing: pictureIsMissing, scriptState: scriptState),
            copiesCaption: copiesCaption(for: mode),
            showsDelete: isEdit(mode),
            startsOnTitle: isEdit(mode),
            closes: isReadOnly,
            showsAccessibilityWarning: accessibilityIsMissing && draft.type == .sendShortcut,
            showsScriptOffWarning: draft.type == .runScript && scriptButtonsAreOff,
            target: target(of: draft.type))
    }

    /// The one note of `draft`: the note of its script state, of its target or of its title first, then the
    /// note of a picture icon the sheet cannot read. That note belongs to an edit of a saved button, so a new
    /// button never shows it, and a symbol never shows it either.
    private static func note(
        of draft: ButtonDraft, mode: ButtonSheetMode, pictureIsMissing: Bool, scriptState: ScriptState?
    ) -> String? {
        if let scriptNote = scriptNote(of: draft, state: scriptState) {
            return scriptNote
        }
        if let targetNote = draft.note {
            return targetNote
        }
        guard pictureIsMissing, isEdit(mode), case .picture = draft.icon else { return nil }
        return ButtonSheetWords.pictureMissingNote
    }

    /// True when the state of the chosen script lets Add or OK act. The five states the file itself cannot
    /// fix disable it: an invalid path, AppleScript, a missing or not executable file, and a file too large
    /// to check. A draft that is not a script, one with no script chosen, and a draft given no state are not
    /// limited here.
    private static func scriptAllows(_ draft: ButtonDraft, state: ScriptState?) -> Bool {
        guard let state, draft.type == .runScript, !draft.scriptPath.isEmpty else { return true }
        switch state {
        case .invalidPath, .appleScript, .missing, .notExecutable, .tooLarge:
            return false
        case .off, .notApproved, .changed, .runnable:
            return true
        }
    }

    /// The note the state of the chosen script gives on the note line, or nil when no script is chosen or the
    /// state gives none.
    private static func scriptNote(of draft: ButtonDraft, state: ScriptState?) -> String? {
        guard let state, draft.type == .runScript, !draft.scriptPath.isEmpty else { return nil }
        return state.note
    }

    /// The target row of `type`: the App row for Open App, the Address row for Open Website, the Shortcut row for
    /// Send Shortcut and the Script row for Run Script. Type Text and Run Steps have no target row, since their words
    /// and steps are their own rows, so they give nil.
    private static func target(of type: ButtonType) -> ButtonSheetTarget? {
        switch type {
        case .openApp:
            return .app
        case .openWebsite:
            return .address
        case .sendShortcut:
            return .shortcut
        case .runScript:
            return .script
        case .typeText, .runSteps:
            return nil
        }
    }

    /// The copies caption of `mode`: only an edit can have copies, and only on two or more groups.
    private static func copiesCaption(for mode: ButtonSheetMode) -> String? {
        switch mode {
        case .new:
            return nil
        case .edit(let groups):
            return ButtonSheetWords.copiesCaption(groups: groups)
        }
    }

    /// True for an edit, which shows Delete Button..., opens on Title and names its copies.
    private static func isEdit(_ mode: ButtonSheetMode) -> Bool {
        switch mode {
        case .new:
            return false
        case .edit:
            return true
        }
    }
}
