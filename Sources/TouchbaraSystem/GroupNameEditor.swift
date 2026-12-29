import AppKit
import TouchbaraCore

/// The in-place rename of one group's name in the group list. It opens the name field of a row for
/// editing and decides, with `GroupRename`, whether a commit may go. Return commits: a name the group may
/// take ends the edit and is reported, and a refused name keeps the field open with its note.
/// Escape puts the old name back. A refused name also keeps the field open against a click or Tab away, so such an
/// edit ends only by a name the group may take, by Escape, or by a command of the list, which discards the name.
/// The editor changes no group: a committed name goes out through `onCommit`. Main thread only.
public final class GroupNameEditor: NSObject, NSTextFieldDelegate {
    /// Called with the group and its cleaned name when a name the group may take is committed.
    public var onCommit: ((GroupID, String) -> Void)?

    /// Called with the note a refused name shows, and with nil when the note goes away.
    public var onNote: ((String?) -> Void)?

    /// Called once the edit has ended, however it ended.
    public var onEnd: (() -> Void)?

    /// The edit that is open: the group, its name field, the name the group had, the groups a commit is checked
    /// against, and the view that takes the focus when the edit ends.
    private struct Session {
        let id: GroupID
        let field: NSTextField
        let original: String
        var groups: [BarGroup]
        let focusAfter: NSView
    }

    /// The Return and keypad Enter key codes (HIToolbox Events.h).
    private static let returnKeyCodes: Set<UInt16> = [36, 76]

    /// The open edit, or nil when no name is being edited.
    private var session: Session?

    /// The key monitor that takes Return while a name is edited. The window's default button, Save, would
    /// otherwise take the key before the field does.
    private var returnMonitor: Any?

    /// The refusal note on show, or nil when none is. It follows the text while it is shown.
    private var shownNote: String?

    /// True while a name field is open for editing.
    public var isEditing: Bool {
        session != nil
    }

    /// Makes an editor with no edit open.
    public override init() {
        super.init()
    }

    /// Removes the key monitor, so a monitor never outlives its editor.
    deinit {
        removeReturnMonitor()
    }

    /// Opens `field`, the name of the group `id` now called `name`, for editing, with its text selected.
    /// `groups` are the groups the list shows, which a commit is checked against, and `focusAfter` takes the
    /// focus when the edit ends. An edit already open ends first, with its name put back.
    public func begin(id: GroupID, field: NSTextField, name: String, groups: [BarGroup], focusAfter: NSView) {
        cancel()
        session = Session(id: id, field: field, original: name, groups: groups, focusAfter: focusAfter)
        field.delegate = self
        field.isEditable = true
        field.isSelectable = true
        field.isBezeled = true
        field.drawsBackground = true
        installReturnMonitor()
        guard field.window?.makeFirstResponder(field) == true else {
            // The field cannot take the focus, so no edit can run: the name goes back and no monitor stays behind.
            cancel()
            return
        }
    }

    /// Takes the groups the list now shows, so a commit is checked against the latest of them. An open edit keeps
    /// its field and its name; with no edit open, nothing is kept.
    public func refreshGroups(_ groups: [BarGroup]) {
        guard var current = session else { return }
        current.groups = groups
        session = current
    }

    /// Ends the open edit as Escape does: the old name goes back, and nothing is reported.
    public func cancel() {
        guard let current = session else { return }
        finish(current, resignFocus: true)
    }

    /// Keeps the text within the limit. While a refusal is shown, its note follows the text: it stays while the name
    /// is still refused and goes once the name may be taken. The limit is set on the field editor, which holds the
    /// text while the field is edited.
    public func controlTextDidChange(_ notification: Notification) {
        guard let current = session else { return }
        let text = shownText(of: current.field)
        if !GroupRename.fits(text) {
            current.field.currentEditor()?.string = GroupRename.clipped(text)
        }
        if shownNote != nil {
            setNote(refusalNote(for: current), for: current.field)
        }
    }

    /// Focus left the field, by a click elsewhere or by Tab, and the focus change was allowed. A name the group may
    /// take is committed during the focus change, so a Save clicked next already holds it, and any other name goes
    /// back.
    public func controlTextDidEndEditing(_ notification: Notification) {
        guard let current = session else { return }
        let outcome = answer(for: current)
        finish(current, resignFocus: false)
        if case .commit(let name) = outcome {
            onCommit?(current.id, name)
        }
    }

    /// Asks whether the edit may end. A refused name keeps the field open, with its note shown, so a click or Tab away
    /// does not end the edit; a name the group may take lets the focus go.
    public func control(_ control: NSControl, textShouldEndEditing fieldEditor: NSText) -> Bool {
        guard let current = session, let note = refusalNote(for: current) else { return true }
        setNote(note, for: current.field)
        return false
    }

    /// Ends the open edit before the list runs a command of its own (Add, Remove, Restore, Change Icon or a drop),
    /// since such a command does not wait for the name: a name the group may take is committed, and any other name
    /// goes back.
    public func endForCommand() {
        guard let current = session else { return }
        if case .commit = answer(for: current) {
            commitEdit()
        } else {
            cancel()
        }
    }

    /// Return commits the open name and Escape puts the old name back. Every other command is left to the field.
    public func control(
        _ control: NSControl, textView: NSTextView, doCommandBy commandSelector: Selector
    ) -> Bool {
        guard session != nil else { return false }
        if commandSelector == #selector(NSResponder.insertNewline(_:)) {
            commitEdit()
            return true
        }
        if commandSelector == #selector(NSResponder.cancelOperation(_:)) {
            cancel()
            return true
        }
        return false
    }

    /// Commits the open name as Return does: a name the group may take ends the edit and is reported, and a
    /// refused name keeps the field open and shows its note to VoiceOver and to the footer.
    private func commitEdit() {
        guard let current = session else { return }
        switch answer(for: current) {
        case .commit(let name):
            finish(current, resignFocus: true)
            onCommit?(current.id, name)
        case .refuse(let note):
            setNote(note, for: current.field)
        }
    }

    /// The answer to the open name of `current`, which the field editor holds while the field is edited.
    private func answer(for current: Session) -> GroupRenameAnswer {
        GroupRename.answer(for: shownText(of: current.field), in: current.groups, renaming: current.id)
    }

    /// The note of the open name of `current` while it is refused, or nil when the name may be taken.
    private func refusalNote(for current: Session) -> String? {
        if case .refuse(let note) = answer(for: current) {
            return note
        }
        return nil
    }

    /// Shows `note` on `field` and to the footer, with the field's VoiceOver help, or takes it away when it is nil.
    private func setNote(_ note: String?, for field: NSTextField) {
        shownNote = note
        field.setAccessibilityHelp(note)
        onNote?(note)
    }

    /// Ends `current`: the field goes back to a label showing the group's own name, the note goes, and the list
    /// hears of the end. `resignFocus` gives the focus to the view after the field, which cannot be done from
    /// inside the field's own end of editing.
    private func finish(_ current: Session, resignFocus: Bool) {
        session = nil
        removeReturnMonitor()
        if resignFocus {
            current.field.window?.makeFirstResponder(current.focusAfter)
        }
        current.field.stringValue = current.original
        current.field.isEditable = false
        current.field.isSelectable = false
        current.field.isBezeled = false
        current.field.drawsBackground = false
        setNote(nil, for: current.field)
        onEnd?()
    }

    /// Starts taking Return from the keyboard while a name is edited, before the window can give it to the
    /// default button.
    private func installReturnMonitor() {
        let handle: (NSEvent) -> NSEvent? = { [weak self] event in
            guard let self else { return event }
            return self.handleKeyDown(event)
        }
        returnMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown, handler: handle)
    }

    /// The key monitor's rule for one key-down event: a Return press that the open field takes commits the open
    /// name and is swallowed (nil), so the window's default button never gets it. Any other event is handed on as
    /// it came. Not private, so the tests can drive the rule with the key events they make.
    func handleKeyDown(_ event: NSEvent) -> NSEvent? {
        guard takesReturn(event) else { return event }
        commitEdit()
        return nil
    }

    /// True when `event` is a Return press that the open field takes: it comes from the window of the field while
    /// the field is being edited, and it does not confirm text the input method still composes. Not private, so the
    /// tests can check this rule with a key event they make.
    func takesReturn(_ event: NSEvent) -> Bool {
        guard let current = session, Self.returnKeyCodes.contains(event.keyCode) else { return false }
        guard event.window === current.field.window, let editor = current.field.currentEditor() else {
            return false
        }
        return !((editor as? NSTextView)?.hasMarkedText() ?? false)
    }

    /// The text the field shows as it is typed: the field editor's text while the field is edited, since the field's
    /// own value may still hold the text from before the edit, and the field's value otherwise.
    private func shownText(of field: NSTextField) -> String {
        field.currentEditor()?.string ?? field.stringValue
    }

    /// Stops the key monitor, if one is installed.
    private func removeReturnMonitor() {
        guard let monitor = returnMonitor else { return }
        NSEvent.removeMonitor(monitor)
        returnMonitor = nil
    }
}
