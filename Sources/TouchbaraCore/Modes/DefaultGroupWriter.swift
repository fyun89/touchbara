/// The Default Group that every app with no choice of its own shows: App Group, or one group. The
/// Default Group pop-up of Settings makes either choice.
public enum DefaultGroupChoice: Equatable, Sendable {
    /// App Group: the app view for each app with a preset, and the Secondary Group for every other app.
    case appGroup
    /// One group for every app with no choice of its own. It turns App Group off.
    case group(GroupID)

    /// The Default Group that the saved take-over setting stands for: App Group while take-over is on, and otherwise
    /// the group `document` shows now, which is the saved main view or the first group when that one is gone. The
    /// group is read from `document`, so the choice never names a group that document lacks.
    static func saved(takeOver: Bool, in document: ConfigDocument) -> DefaultGroupChoice {
        takeOver ? .appGroup : .group(MainView.resolve(in: document))
    }
}

/// The change a Default Group writer decided on the owner's document. The running config applies it
/// when the owner took the change, and applies nothing else.
public enum DefaultGroupOperation: Equatable, Sendable {
    /// Sets the whole bar's main view and nothing else. Under App Group that main view is the
    /// Secondary Group.
    case setMainView(GroupID)
    /// Makes `view` the Default Group and turns App Group off. `secondary` is kept as the Secondary
    /// Group, which App Group shows again when it comes back.
    case chooseGroup(GroupID, secondary: GroupID)
    /// Turns App Group on and shows `secondary` as the Secondary Group. The stored Secondary Group is
    /// removed.
    case chooseAppGroup(secondary: GroupID)
    /// Changes nothing: the choice was refused.
    case leave

    /// Applies the change to `document`, and no field the change does not name.
    func apply(to document: inout ConfigDocument) {
        switch self {
        case .setMainView(let view):
            document.mainView = view
        case .chooseGroup(let view, let secondary):
            document.mainView = view
            document.secondaryGroup = secondary
            document.appViewsTakeOver = false
        case .chooseAppGroup(let secondary):
            document.mainView = secondary
            document.secondaryGroup = nil
            document.appViewsTakeOver = true
        case .leave:
            break
        }
    }

    /// The change `choice` makes to `document`. With App Group on, the group shown now is the
    /// Secondary Group, so a group chosen then keeps it. With App Group off, a group only moves the
    /// main view, and App Group chosen brings back the Secondary Group that was kept.
    static func choosing(_ choice: DefaultGroupChoice, in document: ConfigDocument) -> DefaultGroupOperation {
        let shown = MainView.resolve(in: document)
        switch choice {
        case .group(let view):
            return document.appViewsTakeOver ? .chooseGroup(view, secondary: shown) : .setMainView(view)
        case .appGroup:
            let secondary = document.appViewsTakeOver ? shown : restoredSecondary(in: document)
            return .chooseAppGroup(secondary: secondary)
        }
    }

    /// The Secondary Group that App Group shows when it comes back: the one the user kept while it was
    /// off, when `document` has that group and it may be the Secondary Group. Otherwise Function Keys when
    /// it may be, and otherwise the first group that may be, or the first group when none may.
    private static func restoredSecondary(in document: ConfigDocument) -> GroupID {
        let groups = document.groups
        if let kept = document.secondaryGroup,
            AppGroupChoice.mayChoose(kept, for: .secondaryGroup, in: groups)
        {
            return kept
        }
        let functionKeys = PrebuiltGroups.functionKeys.id
        if AppGroupChoice.mayChoose(functionKeys, for: .secondaryGroup, in: groups) {
            return functionKeys
        }
        return AppGroupChoice.fallback(for: .secondaryGroup, in: groups) ?? functionKeys
    }
}

/// Writes the Default Group through `ConfigOwner.update`: the Default Group pop-up of Settings. The writer
/// decides from the owner's document, and reports the operation it decided with the owner's outcome. A group
/// the owner's document lacks is refused before the owner is asked.
public enum DefaultGroupWriter: Sendable {
    /// Sets the whole bar's main view to `view`, and nothing else. A group the document lacks, or one that may not
    /// be the Default Group, is refused, and the app view has no whole-bar meaning, so it is refused too.
    ///
    /// - Parameters:
    ///   - view: the group to set as the whole bar's main view.
    ///   - owner: the owner of config.json, which holds the document and writes the file.
    public static func setMainView(
        _ view: GroupID, owner: ConfigOwner
    ) -> ChoiceReport<DefaultGroupOperation> {
        if let reason = refusalReason(for: view, in: owner.document) {
            return ChoiceReport(outcome: .refused(message: reason), operation: .leave)
        }
        return ChoiceReport.write(
            through: owner, nothing: .leave,
            decide: { _ in .setMainView(view) },
            apply: { document, operation in operation.apply(to: &document) })
    }

    /// Chooses the Default Group: App Group, or one group. A group the document lacks, or one that may not be the
    /// Default Group, is refused.
    ///
    /// - Parameters:
    ///   - choice: App Group, or the group that becomes the Default Group.
    ///   - owner: the owner of config.json, which holds the document and writes the file.
    public static func choose(
        _ choice: DefaultGroupChoice, owner: ConfigOwner
    ) -> ChoiceReport<DefaultGroupOperation> {
        if case .group(let view) = choice, let reason = refusalReason(for: view, in: owner.document) {
            return ChoiceReport(outcome: .refused(message: reason), operation: .leave)
        }
        return ChoiceReport.write(
            through: owner, nothing: .leave,
            decide: { DefaultGroupOperation.choosing(choice, in: $0) },
            apply: { document, operation in operation.apply(to: &document) })
    }

    /// The reason `view` cannot be the whole bar's main view, or nil when it can: the app view, a group the document
    /// lacks, and a group the bar may not show for every app are refused.
    private static func refusalReason(for view: GroupID, in document: ConfigDocument) -> String? {
        if view == GroupID.appView {
            return "The app view can only be pinned for one app, not for the whole bar."
        }
        return ChoiceRefusal.missingGroup(view, in: document)
            ?? ChoiceRefusal.restriction(view, for: .defaultGroup, in: document)
    }
}
