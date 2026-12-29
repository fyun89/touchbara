/// A change the apps list holds for one app until Save: the view the app is to show, or its normal view,
/// which removes the app's own choice.
public enum HeldAppChoice: Equatable, Sendable {
    /// The app is to show this view, a group of the file or the app view, and the pick is saved as its choice.
    case view(GroupID)
    /// The app is to show its normal view, so its own choice is removed, as the list's minus does.
    case normal

    /// The view the change writes: the picked view, or nil for the normal view, which is a removal.
    var choiceView: GroupID? {
        switch self {
        case .view(let view):
            return view
        case .normal:
            return nil
        }
    }
}

/// One row of the apps list with the change held for its app: the row as the list shows it, and the change
/// held for it, if any.
public struct AppChoicesDraftRow: Equatable, Sendable {
    /// The row: the saved row of the app, or the row it last showed when the file no longer holds its choice.
    public let row: AppChoiceRow
    /// The change held for the app, or nil when the row shows its saved choice.
    public let held: HeldAppChoice?

    /// True when the held change removes the app's own choice. The row then stays, dimmed, with a restore
    /// button until Save.
    public var isRemoved: Bool {
        held == .normal
    }

    /// The view the row's pop-up selects: the held view, the normal view for a removal, or the saved choice.
    public var shownChoice: GroupID {
        guard let held else {
            return row.choice
        }
        return held.choiceView ?? row.normalView
    }
}

/// The apps list as it is being edited: the saved rows of `AppChoicesModel` with the picks and removals held
/// since the last save. Nothing is written here. The list shows `rows`, Save writes `changes` through
/// `AppChoiceWriter.apply`, and after a save the caller rebases the draft on the model of the running config.
///
/// The rules: a pick of the saved choice clears the held change, a pick of the normal view holds a removal,
/// and a pick that the row does not offer (missing, or greyed for the app) holds nothing. A rebase keeps every
/// held change, so a row changed from outside keeps its held value and Save writes it. The exceptions are a
/// pick the new model refuses or no longer lists (dropped, and the row shows its saved choice) and a pick that
/// now equals the saved choice (cleared). A held change whose app left the file stays on the row it last
/// showed, unless it picks a group the file no longer has, which is dropped.
public struct AppChoicesDraft: Equatable, Sendable {
    /// The model the draft is rebased on: the saved rows of the file as they are now.
    private var model: AppChoicesModel
    /// The rows that left `model` while a change was held for them, in the order they were shown.
    private var departed: [AppChoiceRow]
    /// The change held for each app, by bundle id.
    private var held: [String: HeldAppChoice]

    /// A draft of `model` with nothing held.
    ///
    /// - Parameter model: the saved rows of the file.
    public init(model: AppChoicesModel) {
        self.model = model
        departed = []
        held = [:]
    }

    /// The rows the list shows: the rows of the model, then the departed rows that still hold a change, each
    /// with the change held for it.
    public var rows: [AppChoicesDraftRow] {
        let shown = model.rows + departed.filter { held[$0.bundleID] != nil }
        return shown.map { AppChoicesDraftRow(row: $0, held: held[$0.bundleID]) }
    }

    /// The number of changes held.
    public var changeCount: Int {
        held.count
    }

    /// The line the list shows while changes are held: "1 change not saved" or "2 changes not saved", or nil
    /// when none is held.
    public var notSavedWords: String? {
        switch changeCount {
        case 0:
            return nil
        case 1:
            return "1 change not saved"
        default:
            return "\(changeCount) changes not saved"
        }
    }

    /// The changes Save writes, one for each app that holds one, in the order of the rows.
    public var changes: [AppChoiceChange] {
        rows.compactMap { shown in
            shown.held.map { AppChoiceChange(bundleID: shown.row.bundleID, view: $0.choiceView) }
        }
    }

    /// Holds the pick of `view` for the app `bundleID`, as the list's pop-up does. A pick of the saved choice
    /// clears the held change, and a pick of the normal view holds a removal. A view the row does not offer, or
    /// greys, is ignored, and so is an app with no row.
    ///
    /// - Parameters:
    ///   - view: the view picked: a group of the file, or the app view.
    ///   - bundleID: the bundle id of the app.
    public mutating func pick(_ view: GroupID, for bundleID: String) {
        guard let row = shownRow(bundleID), Self.offers(view, on: row) else {
            return
        }
        held[bundleID] = Self.heldChange(picking: view, on: row)
    }

    /// Holds the removal of the app's own choice, as the list's minus does. An app with no row is ignored.
    ///
    /// - Parameter bundleID: the bundle id of the app.
    public mutating func remove(_ bundleID: String) {
        guard shownRow(bundleID) != nil else {
            return
        }
        held[bundleID] = .normal
    }

    /// Drops the change held for the app `bundleID`, so its row shows its saved choice again.
    ///
    /// - Parameter bundleID: the bundle id of the app.
    public mutating func restore(_ bundleID: String) {
        held[bundleID] = nil
    }

    /// Drops every change held, so every row shows its saved choice again. This is Cancel.
    public mutating func cancelAll() {
        held = [:]
        departed = []
    }

    /// Ends a save with `outcome`. A refused save keeps every change held, so the notice can be read and the
    /// save retried. Any other answer clears them, since the change is then in the file, in the run, or already
    /// there. The caller rebases on the model of the running config afterwards.
    ///
    /// - Parameter outcome: what the owner did with the save.
    public mutating func finish(_ outcome: ConfigUpdateOutcome) {
        if case .refused = outcome {
            return
        }
        cancelAll()
    }

    /// Rebases the draft on `latest`, the saved rows of the file as they are now, and keeps the held changes.
    /// A held pick that `latest` refuses or no longer lists is dropped, and a held pick that now equals the
    /// saved choice is cleared. A held removal stays. A held change for an app that `latest` no longer has
    /// stays on the row it last showed, unless it picks a group `latest` no longer holds, which is dropped.
    ///
    /// - Parameter latest: the model built from the config as it is now.
    public mutating func rebase(onto latest: AppChoicesModel) {
        let lastShown = model.rows + departed.filter { held[$0.bundleID] != nil }
        var kept: [String: HeldAppChoice] = [:]
        for (bundleID, change) in held {
            guard let row = latest.rows.first(where: { $0.bundleID == bundleID }) else {
                kept[bundleID] = Self.keptAfterDeparture(change, in: latest)
                continue
            }
            kept[bundleID] = Self.kept(change, on: row)
        }
        departed = lastShown.filter { row in
            kept[row.bundleID] != nil && !latest.rows.contains { $0.bundleID == row.bundleID }
        }
        model = latest
        held = kept
    }

    /// The row of `bundleID` that the list shows, or nil when the list shows none for it.
    private func shownRow(_ bundleID: String) -> AppChoiceRow? {
        rows.first { $0.row.bundleID == bundleID }?.row
    }

    /// Whether the row's pop-up offers `view` for a pick: the view is listed on the row and is not greyed.
    private static func offers(_ view: GroupID, on row: AppChoiceRow) -> Bool {
        row.items.contains { $0.view == view && !$0.isDisabled }
    }

    /// The change that picking `view` holds on `row`: nil when `view` is the saved choice, which clears a
    /// change, a removal when it is the normal view, and otherwise the pick itself.
    private static func heldChange(picking view: GroupID, on row: AppChoiceRow) -> HeldAppChoice? {
        if view == row.choice {
            return nil
        }
        if view == row.normalView {
            return .normal
        }
        return .view(view)
    }

    /// The held change that stays after a rebase onto `row`, or nil when it is dropped. A removal stays. A pick
    /// stays as the change it now is when the row still offers it, and is dropped when it does not.
    private static func kept(_ change: HeldAppChoice, on row: AppChoiceRow) -> HeldAppChoice? {
        guard let view = change.choiceView else {
            return change
        }
        guard offers(view, on: row) else {
            return nil
        }
        return heldChange(picking: view, on: row)
    }

    /// The held change that stays when `latest` no longer has its app, or nil when it is dropped.
    /// A removal stays. A pick stays while `latest` holds its group, and the app view always stays,
    /// since it is no group of the file.
    private static func keptAfterDeparture(
        _ change: HeldAppChoice, in latest: AppChoicesModel
    ) -> HeldAppChoice? {
        guard let view = change.choiceView else {
            return change
        }
        guard view == GroupID.appView || latest.groupIDs.contains(view) else {
            return nil
        }
        return change
    }
}
