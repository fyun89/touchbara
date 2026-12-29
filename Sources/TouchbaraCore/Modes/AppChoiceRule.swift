/// What a choice of view does to one app's entry in `bar.appMainViews`: save the view, delete the
/// entry, or leave the document alone. The writers name an operation of this type in their report,
/// and the running config applies that same operation, so the file and the bar never decide one
/// choice twice.
public enum AppChoiceOperation: Equatable, Sendable {
    /// Saves `view` as the app's entry, replacing the entry that is there.
    case save(GroupID)
    /// Deletes the app's entry, so the app shows its normal view again.
    case delete
    /// Changes nothing: the app has no entry to delete, or nothing was decided.
    case leave

    /// Applies the operation to `document` for the app `bundleID`: a save writes the view's id text,
    /// a delete removes the entry and a leave changes nothing. No other field of `document` changes.
    func apply(to document: inout ConfigDocument, bundleID: String) {
        switch self {
        case .save(let view):
            document.appMainViews[bundleID] = view.rawValue
        case .delete:
            document.appMainViews[bundleID] = nil
        case .leave:
            break
        }
    }
}

/// The one rule that decides save, delete or leave for an app's choice of view, from the view, the
/// app and the document. A view other than the app's normal view is saved for the app, unless the app
/// may not pin it (a copy of another app), which saves nothing. The normal view deletes the app's
/// saved choice when there is one, and otherwise leaves the document alone. The normal view is the app
/// view for an app with a preset while take-over is on, and the bar's main view for every other app.
public enum AppChoiceRule: Sendable {
    /// The view the app `bundleID` shows with no choice of its own in `document`.
    ///
    /// - Parameters:
    ///   - bundleID: the bundle id of the app.
    ///   - document: the config the bar runs on. Its groups, `mainView` and take-over are read.
    public static func normalView(for bundleID: String, in document: ConfigDocument) -> GroupID {
        MainView.normalView(in: document, for: BarViews.appPreset(for: bundleID, in: document))
    }

    /// The operation for `view` chosen for the app `bundleID` in `document`. A view the app may not pin, such as a
    /// copy of another app, saves nothing and is left alone.
    ///
    /// - Parameters:
    ///   - view: the view that was picked: a group of the file, or the app view.
    ///   - bundleID: the bundle id of the app the choice is for.
    ///   - document: the config the choice is made on, which is the owner's document when a writer
    ///     asks.
    public static func operation(
        for view: GroupID, bundleID: String, in document: ConfigDocument
    ) -> AppChoiceOperation {
        guard view == normalView(for: bundleID, in: document) else {
            let refused = ChoiceRefusal.restriction(view, for: .pin(bundleID: bundleID), in: document) != nil
            return refused ? .leave : .save(view)
        }
        let app = BarViews.appPreset(for: bundleID, in: document)
        let saved = MainView.savedChoice(in: document, bundleID: bundleID, app: app)
        return saved == nil ? .leave : .delete
    }
}
