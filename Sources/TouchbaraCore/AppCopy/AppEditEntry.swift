/// What Edit Bar opens when the user starts it, and which view the bar shows once it ends. Pure
/// rules and no state: every answer follows from the view on screen, the app in front, the groups the file
/// holds and how Edit Bar ended, so no session, no clock and no file is read here.
///
/// The view on screen decides. An app's built-in view on screen opens the app's copy when the file holds one
/// and a provisional app tab when it holds none, so a copy that exists is never made a second time, and with
/// no app in front there is no built-in view to open, so the group the bar's main view is opens. Every other
/// group on screen opens as a group, whatever the app in front is and whatever copies the file holds, which
/// is what a view pinned to another group and take-over off leave on screen.
public enum AppEditEntry: Equatable, Sendable {
    /// The app's built-in view is on screen and the file holds no copy of the app, so Edit Bar opens a
    /// provisional app tab, which is the tab that makes such a copy.
    case appTab(AppPreset)
    /// The app's built-in view is on screen and the file holds the app's copy, so Edit Bar opens that copy.
    case copyTab(GroupID)
    /// Any group is on screen, so Edit Bar opens that group, as it does today.
    case group(GroupID)

    /// The entry Edit Bar opens for `onScreen`: the copy of the app whose built-in view is on screen, or the
    /// provisional app tab of that app when the file holds no copy of it, and `onScreen` itself for every
    /// other view on screen.
    ///
    /// First match wins:
    /// 1. the app view on screen with `preset` not nil: `.copyTab` of the app's copy, which is the group the
    ///    app's saved view picked and the first carrier in file order otherwise, or `.appTab(preset)` when no
    ///    group of the file carries the app;
    /// 2. the app view on screen with `preset` nil: `.group` of `MainView.resolve(in: config)`, the group the
    ///    bar returns to, since with no app in front there is no built-in view to open;
    /// 3. any other `onScreen`: `.group(onScreen)`, whatever `preset` is and whatever copies the file holds.
    ///
    /// - Parameters:
    ///   - onScreen: the view the bar shows when Edit Bar starts: the app view, or any group.
    ///   - preset: the preset of the app in front, or nil: an app with no built-in view, or no app in front.
    ///   - config: the config Edit Bar starts from. Its groups and `appMainViews` are read.
    /// - Returns: the entry Edit Bar opens.
    public static func resolve(
        onScreen: GroupID, preset: AppPreset?, in config: ConfigDocument
    ) -> AppEditEntry {
        guard onScreen == GroupID.appView else { return .group(onScreen) }
        guard let preset else { return .group(MainView.resolve(in: config)) }
        return copyOrTab(of: preset, in: config)
    }

    /// The entry of the app whose built-in view `preset` is: `.copyTab` of the app's copy when the file holds
    /// one, found by the bundle id of the app with the app's saved view as the picked group and the first
    /// carrier in file order otherwise, and `.appTab` of `preset` when no group carries the app, since a copy
    /// that does not exist yet is one the provisional app tab makes.
    ///
    /// - Parameters:
    ///   - preset: the preset of the app in front, whose bundle id finds its copy.
    ///   - config: the config to look in. Its groups and `appMainViews` are read.
    /// - Returns: the copy of that app when the file holds one, else the app tab of `preset`.
    private static func copyOrTab(of preset: AppPreset, in config: ConfigDocument) -> AppEditEntry {
        let picked = config.appMainViews[preset.bundleID]
        guard let copy = AppCopy.find(for: preset.bundleID, in: config.groups, picked: picked) else {
            return .appTab(preset)
        }
        return .copyTab(copy.id)
    }
}

/// How Edit Bar ended: the edit is either kept or thrown away. Done, Return and Save at the "Save changes to
/// the bar?" question end it saved, and Cancel, Esc with nothing changed and Discard at that question end it
/// discarded.
public enum AppEditExit: Equatable, Sendable {
    /// The edit is kept: Done, Return, or Save at the "Save changes to the bar?" question.
    case saved
    /// The edit is thrown away: Cancel or Esc with nothing changed, or Discard at that question.
    case discarded
}

extension AppEditEntry {
    /// The view the bar shows once Edit Bar has ended: the tab that was open, or the app's built-in view when
    /// the edit was thrown away or when the open tab was a provisional app tab that never became a copy.
    ///
    /// First match wins:
    /// 1. `.group`: `openTab`, since a group on screen is edited and left as today, kept or discarded;
    /// 2. `exit` discarded: `GroupID.appView`, since Cancel, Esc and Discard leave the copy and the tab
    ///    behind and bring the bar back to the app's built-in view, whatever the session had open;
    /// 3. `exit` saved: `GroupID.appView` when the provisional app tab was the tab that was open and nothing
    ///    of it was written, which means no copy was made and the tab holds nothing, and `openTab` otherwise,
    ///    which is a written app tab, another tab, or the copy's tab.
    ///
    /// - Parameters:
    ///   - exit: how Edit Bar ended.
    ///   - openTab: the tab the session showed when it ended.
    ///   - appTabID: the id of the provisional app tab, nil when the session holds no app tab.
    ///   - appTabWritten: true when the app tab's copy reached the saved file, so the tab holds a copy.
    /// - Returns: the group the bar shows once Edit Bar has ended, `GroupID.appView` for the built-in view.
    public func viewAfterLeaving(
        _ exit: AppEditExit, openTab: GroupID, appTabID: GroupID?, appTabWritten: Bool
    ) -> GroupID {
        if case .group = self {
            return openTab
        }
        if exit == .discarded {
            return GroupID.appView
        }
        return tabAfterSaving(openTab: openTab, appTabID: appTabID, appTabWritten: appTabWritten)
    }

    /// The tab a saved edit shows: `GroupID.appView` when the provisional app tab was the tab that was open
    /// and nothing of it was written, since such a tab holds no copy and the bar shows the app's built-in
    /// view instead, and `openTab` otherwise.
    ///
    /// - Parameters:
    ///   - openTab: the tab the session showed when it ended.
    ///   - appTabID: the id of the provisional app tab, nil when the session holds no app tab.
    ///   - appTabWritten: true when the app tab's copy reached the saved file.
    /// - Returns: the group the bar shows once a saved edit has ended.
    private func tabAfterSaving(openTab: GroupID, appTabID: GroupID?, appTabWritten: Bool) -> GroupID {
        guard let appTabID, !appTabWritten, openTab == appTabID else { return openTab }
        return GroupID.appView
    }
}
