/// The key of one view of the bar: a group of the file by its id, or the app view of one app by its
/// bundle id. Two views with one key are one view on the bar, so Chrome's app view never equals Safari's.
public enum ViewKey: Equatable, Sendable {
    /// A group of the file, keyed by its id.
    case group(GroupID)
    /// The app view of the app with this bundle id.
    case app(String)
}

/// The view list of the bar for the app in front: the groups of the file in config order, then the app view
/// when an app with a preset is in front. It also holds the view the bar returns to and the group the edit
/// sessions work on.
///
/// The list is a value built from one document and one bundle id, so the same input always gives the same
/// list. The app view is a view of the switch and never a group: the edit sessions work on `editGroup`, which
/// is never the app view.
public struct BarViews: Equatable, Sendable {
    /// The preset of the app in front. Nil when no preset belongs to that app, and also when a group of the
    /// file already has the id of the app view, since that group hides the app view.
    public let app: AppPreset?
    /// The bundle id of the app in front, for any app with or without a preset, or nil when no app is in front.
    /// An app with no preset has no app view, but it keeps its own saved choice, so it is keyed too. Equality
    /// leaves the key out, see `==`.
    public let appKey: String?
    /// The ids of the groups of the file, in config order.
    public let groupIDs: [GroupID]
    /// The choice that holding fn shows: the file's choice as `FnHoldChoice.effectiveChoice` reads it against the
    /// groups of the file, so an app view id that the file names by hand, or a group the bar may not show while fn is
    /// held, falls back like a missing group. Equality leaves it out, see `==`.
    public let fnHold: FnHoldChoice
    /// The view the bar returns to, from `MainView.resolve(in:frontBundleID:app:)`: the app view, or a group id.
    public let main: GroupID
    /// The group the edit sessions work on: the whole bar's main view, which is never the app view.
    public let editGroup: GroupID

    /// Every view of the switch, in order: the groups, then the app view when `app` is not nil.
    public var ids: [GroupID] {
        app == nil ? groupIDs : groupIDs + [GroupID.appView]
    }

    /// Whether the switch lists the view `id`: the answer `ids` gives for one id. The bar's switch and the status
    /// menu both ask this, so the app view is on the list by one rule in both places.
    public func lists(_ id: GroupID) -> Bool {
        ids.contains(id)
    }

    /// The key of the view the bar returns to, which is `key(of: main)`.
    public var mainKey: ViewKey {
        key(of: main)
    }

    /// The preset the bar shows the app view of for the app `bundleID`: the app's preset, or nil when no app
    /// or no preset belongs to that bundle id, and also when a group of `document` already has the id of the
    /// app view, since that group hides the app view for every app.
    public static func appPreset(for bundleID: String?, in document: ConfigDocument) -> AppPreset? {
        let groupHidesAppView = document.groups.contains { $0.id == GroupID.appView }
        return groupHidesAppView ? nil : AppPresets.preset(for: bundleID)
    }

    /// The view list of `document` with the app `frontBundleID` in front, or no app when it is nil.
    public init(document: ConfigDocument, frontBundleID: String?) {
        let frontApp = BarViews.appPreset(for: frontBundleID, in: document)
        let fileGroupIDs = document.groups.map(\.id)
        app = frontApp
        appKey = frontBundleID
        groupIDs = fileGroupIDs
        main = MainView.resolve(in: document, frontBundleID: frontBundleID, app: frontApp)
        editGroup = MainView.resolve(in: document)
        fnHold = FnHoldChoice.effectiveChoice(document.fnHold, in: document.groups)
    }

    /// Two lists are equal when they show the same views: the same app view, groups, main view and edit group.
    /// `appKey` is left out on purpose. Two apps with no preset and no saved choice show the same list, and a
    /// change between them must not let a held slider go, since the bar only reacts to a list that differs.
    /// `fnHold` is left out for the same reason: a change of that setting moves no view state.
    public static func == (lhs: BarViews, rhs: BarViews) -> Bool {
        lhs.app == rhs.app && lhs.groupIDs == rhs.groupIDs
            && lhs.main == rhs.main && lhs.editGroup == rhs.editGroup
    }

    /// The key of `id` in this list. The app view is keyed by the app in front while there is one. Every
    /// other id, and the app view with no app in front, is keyed as a group.
    public func key(of id: GroupID) -> ViewKey {
        if id == GroupID.appView, let app {
            return .app(app.bundleID)
        }
        return .group(id)
    }
}
