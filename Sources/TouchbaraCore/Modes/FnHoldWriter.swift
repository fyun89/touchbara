/// The change a holding-fn writer decided on the owner's document. The running config applies it when the
/// owner took the change, and applies nothing else.
public enum FnHoldOperation: Equatable, Sendable {
    /// Stores `choice` as the choice that holding fn shows, and nothing else.
    case set(FnHoldChoice)
    /// Changes nothing: the choice was refused.
    case leave

    /// Applies the change to `document`, and no field the change does not name.
    func apply(to document: inout ConfigDocument) {
        switch self {
        case .set(let choice):
            document.fnHold = choice
        case .leave:
            break
        }
    }
}

/// Writes the choice that holding fn shows through `ConfigOwner.update`: the holding-fn pop-up of Settings.
/// The writer decides from the owner's document, and reports the operation it decided with the owner's
/// outcome. A group the owner's document lacks is refused before the owner is asked.
public enum FnHoldWriter: Sendable {
    /// Chooses what holding fn shows: one group of the file, or the next group.
    ///
    /// - Parameters:
    ///   - choice: the group that holding fn shows while the bar has it, or the next group.
    ///   - owner: the owner of config.json, which holds the document and writes the file.
    public static func choose(_ choice: FnHoldChoice, owner: ConfigOwner) -> ChoiceReport<FnHoldOperation> {
        if case .group(let view) = choice, let reason = refusalReason(for: view, in: owner.document) {
            return ChoiceReport(outcome: .refused(message: reason), operation: .leave)
        }
        return ChoiceReport.write(
            through: owner, nothing: .leave,
            decide: { _ in .set(choice) },
            apply: { document, operation in operation.apply(to: &document) })
    }

    /// The reason `view` cannot be chosen for holding fn, or nil when it can: a group the document lacks, or a group
    /// the bar may not show while fn is held, such as a copy of an app that holds a button working only with that app.
    private static func refusalReason(for view: GroupID, in document: ConfigDocument) -> String? {
        guard document.items(for: view) != nil else {
            let echoed = ConfigDocument.echoed(view.rawValue)
            return "The config has no group '\(echoed)' to show while fn is held."
        }
        return ChoiceRefusal.restriction(view, for: .holdingFn, in: document)
    }
}

/// What a holding-fn change does to the running config: the change the owner took is put on it, and
/// nothing else moves. It is pure, and it reads no file.
public enum FnHoldAdoption: Sendable {
    /// The running config after a holding-fn change: `running` with the operation applied when the owner
    /// took the change.
    ///
    /// `.written` and `.heldInMemory` are the changes the run takes. `.refused` and `.unchanged` leave the
    /// run as it was.
    ///
    /// - Parameters:
    ///   - running: the config the bar runs with.
    ///   - operation: the change the writer decided on the owner's document.
    ///   - outcome: what the owner did with the change.
    public static func running(
        _ running: ConfigDocument, operation: FnHoldOperation, outcome: ConfigUpdateOutcome
    ) -> ConfigDocument {
        guard outcome.reachedRun else { return running }
        var adopted = running
        operation.apply(to: &adopted)
        return adopted
    }
}
