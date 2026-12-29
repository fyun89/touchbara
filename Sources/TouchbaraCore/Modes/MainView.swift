/// Which view the bar returns to after a temporary view. The file holds it in `bar.mainView` for the
/// whole bar, and in `bar.appMainViews`, which maps a bundle id to a view id as text, for each app: an app
/// with a preset and an app with none alike.
///
/// Pure and a reader only: it takes a document and answers with one view of that document, a group of it or
/// the app view, and it never changes a saved value, so reading the main view never writes the file.
public enum MainView: Sendable {
    /// The group the bar returns to for the whole bar: `document.mainView` when it names a group `document` has that
    /// may be the Default Group, else the first group of `document` that may be, else the first group when none may,
    /// and `PrebuiltGroups.functionKeys.id` when it has no group at all.
    ///
    /// A saved id that names a missing group, or a group that may not be the Default Group (a copy of an app holding
    /// a button that works only with that app in front), is skipped, so the answer falls to the next match. It is
    /// never an error and it is never rewritten: reading leaves the saved value as it was.
    ///
    /// - Parameter document: the config the bar runs on. Its groups and `mainView` are read.
    public static func resolve(in document: ConfigDocument) -> GroupID {
        let groups = document.groups
        if let saved = document.mainView, AppGroupChoice.mayChoose(saved, for: .defaultGroup, in: groups) {
            return saved
        }
        return AppGroupChoice.fallback(for: .defaultGroup, in: groups) ?? PrebuiltGroups.functionKeys.id
    }

    /// The view the bar returns to while the app in front has the bundle id `frontBundleID`, first match wins:
    /// 1. the app's saved choice, `savedChoice(in:bundleID:app:)`, when it has one;
    /// 2. otherwise the app's normal view, `normalView(in:for:)`.
    /// With no app in front (`frontBundleID` nil, and `app` nil) no saved choice is read, so the answer is the whole
    /// bar's main view.
    ///
    /// - Parameters:
    ///   - document: the config the bar runs on. Its groups, `mainView`, `appMainViews` and take-over are read.
    ///   - frontBundleID: the bundle id of the app in front, for any app, or nil when no app is in front.
    ///   - app: the preset of the app in front when the bar can show its app view, or nil: an app with no preset,
    ///     a group that hides the app view, and no app in front.
    public static func resolve(
        in document: ConfigDocument, frontBundleID: String?, app: AppPreset?
    ) -> GroupID {
        if let frontBundleID, let saved = savedChoice(in: document, bundleID: frontBundleID, app: app) {
            return saved
        }
        return normalView(in: document, for: app)
    }

    /// The view an app shows with no saved choice of its own: the app view when `app` is not nil and take-over is
    /// on, and otherwise the whole bar's main view. An app with no app view, a nil `app`, never shows one.
    ///
    /// - Parameters:
    ///   - document: the config the bar runs on. Its take-over and groups are read.
    ///   - app: the preset of the app, or nil when the app has no app view to show.
    public static func normalView(in document: ConfigDocument, for app: AppPreset?) -> GroupID {
        guard app != nil, document.appViewsTakeOver else { return resolve(in: document) }
        return .appView
    }

    /// The one reader of the saved choice for the app `bundleID`: the view its `appMainViews` entry names, or nil
    /// when it has no entry or the entry is skipped. An entry that names the app view is a choice only when `app` is
    /// not nil, since the app view is one only for an app that has it. An entry that names a group is a choice when
    /// `document` has that group and the app may pin it. Text that is no id, and a removed or refused group, is
    /// skipped and never rewritten.
    ///
    /// - Parameters:
    ///   - document: the config the bar runs on. Its `appMainViews` and groups are read.
    ///   - bundleID: the bundle id of the app whose choice is read.
    ///   - app: the preset of the app when its app view can show, or nil.
    public static func savedChoice(
        in document: ConfigDocument, bundleID: String, app: AppPreset?
    ) -> GroupID? {
        let text = document.appMainViews[bundleID]
        if text == GroupID.appView.rawValue {
            return app == nil ? nil : .appView
        }
        return group(in: document, named: text, bundleID: bundleID)
    }

    /// The group `document` has for the saved text `text` that the app `bundleID` may pin, or nil when the text names
    /// no id, names an id of no group `document` has, or names a group the app may not pin. An app pin is text in the
    /// file, so it is read as one.
    private static func group(
        in document: ConfigDocument, named text: String?, bundleID: String
    ) -> GroupID? {
        guard let text, let id = GroupID(text) else { return nil }
        return AppGroupChoice.mayChoose(id, for: .pin(bundleID: bundleID), in: document.groups) ? id : nil
    }
}
