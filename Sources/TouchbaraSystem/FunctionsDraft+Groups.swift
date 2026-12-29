import TouchbaraCore

/// The group edits of the Settings > Functions tab draft: adding, renaming, giving an icon to, moving, removing and
/// restoring a group. Each one runs on a copy of the draft through the rules in Core (`EditSession+Groups`,
/// `EditSession+GroupRemoval`). A refused edit leaves the draft as it was and shows the note of its reason, and an
/// applied one is kept, clears the message and redraws the tab once. With no draft loaded, nothing happens.
extension FunctionsDraft {
    /// Adds an empty group at the end of the list and shows it, and returns its id. A full list is refused with its
    /// note, and nil is returned, which is also the answer when no draft is loaded or the draft is frozen.
    @discardableResult
    public func addGroup() -> GroupID? {
        guard !isFrozen, var current = session else { return nil }
        switch current.addGroup() {
        case .added(let id):
            store(current)
            return id
        case .refused(let reason):
            refuse(note: GroupRefusalNote.text(for: reason))
            return nil
        }
    }

    /// Stores the name `raw`, cleaned as `GroupNaming` cleans it, on the group `id`, which keeps its id, icon and
    /// items. A refused name shows the note of its problem.
    @discardableResult
    public func renameGroup(_ id: GroupID, to raw: String) -> Bool {
        applyGroupEdit { $0.renameGroup(id, to: raw) }
    }

    /// Gives the group `id` the icon `symbol`, and changes nothing else of it.
    @discardableResult
    public func setSymbol(_ symbol: String, of id: GroupID) -> Bool {
        applyGroupEdit { $0.setSymbol(symbol, of: id) }
    }

    /// Moves the group `id` so that it ends up at the place `index` of the list. The shown group is left alone.
    @discardableResult
    public func moveGroup(_ id: GroupID, to index: Int) -> Bool {
        applyGroupEdit { $0.moveGroup(id, to: index) }
    }

    /// Takes the group `id` away. The tab shows the group that takes its place, and the group's custom items wait in
    /// Hidden. The last group of the list is refused.
    @discardableResult
    public func removeGroup(_ id: GroupID) -> Bool {
        applyGroupEdit { $0.removeGroup(id) }
    }

    /// Puts the prebuilt group `id` back at the end of the list, whole, and shows it. A refused restore shows the
    /// restore's own note for its reason (`GroupRefusalNote.restoreText`).
    @discardableResult
    public func restoreGroup(_ id: GroupID) -> Bool {
        applyGroupEdit(
            { $0.restoreGroup(id) }, note: { GroupRefusalNote.restoreText(for: $0, restoring: id) })
    }

    /// Runs one group edit on a copy of the draft: an applied edit is stored, and a refused one leaves the draft as it
    /// was and shows the note `note` gives its reason. Nothing happens, and false is returned, with no draft loaded or
    /// while the draft is frozen.
    private func applyGroupEdit(
        _ edit: (inout EditSession) -> GroupOutcome,
        note: (GroupRefusal) -> String = GroupRefusalNote.text(for:)
    ) -> Bool {
        guard !isFrozen, var current = session else { return false }
        switch edit(&current) {
        case .applied:
            store(current)
            return true
        case .refused(let reason):
            return refuse(note: note(reason))
        }
    }
}
