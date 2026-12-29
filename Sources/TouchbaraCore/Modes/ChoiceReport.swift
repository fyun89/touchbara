/// What a choice writer did: the owner's outcome for the one change it made, and the operation it
/// decided on the owner's document. The running config applies `operation` (`PinAdoption`,
/// `DefaultGroupAdoption`) only when the owner took the change (`outcome.reachedRun`), so the
/// running config never decides a choice again on its own document.
public struct ChoiceReport<Operation: Equatable & Sendable>: Equatable, Sendable {
    /// What the owner did with the change.
    public let outcome: ConfigUpdateOutcome
    /// The operation the writer decided on the owner's document. A choice the writer refuses before the
    /// owner is asked decides nothing, so it reports the operation that changes nothing.
    public let operation: Operation

    /// Decides the operation on the owner's document with `decide`, applies it to that document with
    /// `apply` inside one `ConfigOwner.update`, and reports the owner's outcome with the operation. An
    /// operation that changes nothing is `.unchanged` from the owner, which reads and writes nothing.
    ///
    /// - Parameters:
    ///   - owner: the owner of config.json, which holds the document and writes the file.
    ///   - nothing: the operation that changes nothing, reported when the choice decides none.
    ///   - decide: picks the operation from the owner's document.
    ///   - apply: applies the operation to the document the owner holds.
    static func write(
        through owner: ConfigOwner, nothing: Operation,
        decide: (ConfigDocument) -> Operation,
        apply: (inout ConfigDocument, Operation) -> Void
    ) -> ChoiceReport<Operation> {
        var chosen = nothing
        let outcome = owner.update { document in
            chosen = decide(document)
            apply(&document, chosen)
        }
        return ChoiceReport(outcome: outcome, operation: chosen)
    }
}

/// The refusals that the pin, the Default Group and holding fn share: a group the owner's document does not have, or
/// a group the choice may not take. Each is answered before the owner is asked, so the owner reads and writes nothing.
enum ChoiceRefusal {
    /// The reason `view` cannot be chosen because no group of `document` has it, or nil when a group
    /// has it. The message names the id that no group has.
    static func missingGroup(_ view: GroupID, in document: ConfigDocument) -> String? {
        guard document.items(for: view) == nil else { return nil }
        let echoed = ConfigDocument.echoed(view.rawValue)
        return "The config has no group '\(echoed)' to pin as the main view."
    }

    /// The reason `view` may not be chosen for `use` because of the app its group is marked for, such as
    /// "Used only with Chrome", or nil when the group may be chosen or no group of `document` has `view`. A writer
    /// checks `missingGroup` first, so a missing group never reaches this reason.
    ///
    /// - Parameters:
    ///   - view: the group to choose.
    ///   - use: the use the choice is for.
    ///   - document: the config the choice is made on.
    static func restriction(_ view: GroupID, for use: GroupUse, in document: ConfigDocument) -> String? {
        guard let group = document.groups.first(where: { $0.id == view }) else { return nil }
        return AppGroupChoice.restriction(of: group, for: use)
    }
}
