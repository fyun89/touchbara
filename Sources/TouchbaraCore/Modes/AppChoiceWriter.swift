/// Removes an app's own choice of view through `ConfigOwner.update`, the Settings remove. The pin of
/// an app is `PinWriter`. Both decide with `AppChoiceRule` on the owner's document, so the owner is
/// asked the same way for each.
public enum AppChoiceWriter: Sendable {
    /// Removes the app's own choice: the rule for the app's normal view, which deletes the app's saved
    /// choice and otherwise changes nothing. An entry that equals the normal view is deleted as well,
    /// since a remove is not a pin.
    ///
    /// - Parameters:
    ///   - bundleID: the bundle id of the app whose choice is removed.
    ///   - owner: the owner of config.json, which holds the document and writes the file.
    public static func remove(bundleID: String, owner: ConfigOwner) -> ChoiceReport<AppChoiceOperation> {
        ChoiceReport.write(
            through: owner, nothing: .leave,
            decide: { document in
                let normal = AppChoiceRule.normalView(for: bundleID, in: document)
                return AppChoiceRule.operation(for: normal, bundleID: bundleID, in: document)
            },
            apply: { document, operation in operation.apply(to: &document, bundleID: bundleID) })
    }

    /// Applies several changes to the apps' choices in one `ConfigOwner.update`, so the batch makes at most one
    /// write of the file. A change that names a group the file lacks refuses the whole batch before the owner is
    /// asked, with the reason a single pin gives (`ChoiceRefusal.missingGroup`). Every other change is decided by
    /// `AppChoiceRule` on the owner's document, in order, so a change the group rule refuses is left alone while
    /// the rest of the batch is written.
    ///
    /// - Parameters:
    ///   - changes: the changes to make, at most one for each app.
    ///   - owner: the owner of config.json, which holds the document and writes the file.
    public static func apply(changes: [AppChoiceChange], owner: ConfigOwner) -> ChoiceBatchReport {
        if let reason = changes.compactMap({ missingGroupReason(for: $0, in: owner.document) }).first {
            return ChoiceBatchReport(outcome: .refused(message: reason), operations: [:])
        }
        var decided: [String: AppChoiceOperation] = [:]
        let outcome = owner.update { document in
            for change in changes {
                let view = change.view ?? AppChoiceRule.normalView(for: change.bundleID, in: document)
                let operation = AppChoiceRule.operation(for: view, bundleID: change.bundleID, in: document)
                operation.apply(to: &document, bundleID: change.bundleID)
                decided[change.bundleID] = operation
            }
        }
        return ChoiceBatchReport(outcome: outcome, operations: decided)
    }

    /// The reason a change names a group the document lacks, or nil when it names none: a removal, the app view,
    /// or a group the document holds.
    private static func missingGroupReason(
        for change: AppChoiceChange, in document: ConfigDocument
    ) -> String? {
        guard let view = change.view, view != GroupID.appView else {
            return nil
        }
        return ChoiceRefusal.missingGroup(view, in: document)
    }
}

/// One change to an app's choice of view: the view the app is to show, or nil for the app's normal view, which
/// removes the app's own choice. A pick of the normal view is the same change as nil.
public struct AppChoiceChange: Equatable, Sendable {
    /// The bundle id of the app whose choice changes.
    public let bundleID: String
    /// The view the app is to show, or nil for its normal view.
    public let view: GroupID?

    /// Creates the change of `bundleID` to `view`, or to its normal view when `view` is nil.
    public init(bundleID: String, view: GroupID?) {
        self.bundleID = bundleID
        self.view = view
    }
}

/// What a batch of app choice changes did: the owner's outcome for the one update the batch made, and the
/// operation the writer decided for each app on the owner's document, by bundle id. A batch refused before the
/// owner is asked decides nothing, so `operations` is empty.
public struct ChoiceBatchReport: Equatable, Sendable {
    /// What the owner did with the batch.
    public let outcome: ConfigUpdateOutcome
    /// The operation decided for each app of the batch, by bundle id. The running config applies these only
    /// when the owner took the batch (`PinAdoption.running`).
    public let operations: [String: AppChoiceOperation]
}
