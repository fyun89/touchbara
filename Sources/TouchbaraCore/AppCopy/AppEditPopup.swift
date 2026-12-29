/// What the Edit Bar popup shows about the app's copy: the line under the
/// tabs, whether the app tab on screen is locked, and the accessible names of the tabs that the strip names by their
/// app. Pure: the answer follows from the open session and the entry, so no window, no file and no clock is read here.
public struct AppEditPopupState: Equatable, Sendable {
    /// The line under the tabs, or nil when the tab on screen shows none.
    public let line: String?
    /// True when the app tab on screen is locked: its tiles are dimmed and Reset Group is off.
    public let isLocked: Bool
    /// The accessible name of each tab the strip names by its app, keyed by the tab's group id.
    public let tabNames: [GroupID: String]
    /// The bundle id of the app whose icon each tab draws, keyed by the tab's group id. Only the app tab is listed: a
    /// copy's tab keeps its own symbol, and a group has no app.
    public let appIconBundleIDs: [GroupID: String]

    /// - Parameters:
    ///   - line: the line under the tabs, or nil.
    ///   - isLocked: true when the app tab on screen is locked.
    ///   - tabNames: the accessible names of the tabs, keyed by group id.
    ///   - appIconBundleIDs: the bundle ids of the apps whose icons the tabs draw, keyed by group id.
    public init(
        line: String?, isLocked: Bool, tabNames: [GroupID: String], appIconBundleIDs: [GroupID: String]
    ) {
        self.line = line
        self.isLocked = isLocked
        self.tabNames = tabNames
        self.appIconBundleIDs = appIconBundleIDs
    }
}

/// The popup's view of the app's copy: which tab is on screen for the entry Edit Bar opened, and what that tab says.
public enum AppEditPopup {
    /// The entry of the tab on screen. The app tab and a copy's tab are on screen only while the session shows their
    /// group; any other tab on screen is a group, whose id is the layer.
    ///
    /// - Parameters:
    ///   - entry: the entry Edit Bar opened.
    ///   - layer: the group the session shows.
    ///   - appTabID: the id of the session's app tab, or nil when it has none.
    /// - Returns: the entry of the tab on screen.
    public static func shownEntry(
        for entry: AppEditEntry, layer: GroupID, appTabID: GroupID?
    ) -> AppEditEntry {
        switch entry {
        case .appTab(let preset) where layer == appTabID:
            return .appTab(preset)
        case .copyTab(let copy) where layer == copy:
            return .copyTab(copy)
        case .appTab, .copyTab, .group:
            return .group(layer)
        }
    }

    /// What the popup shows for `entry` in `session`: the line of the tab on screen, the lock of that tab, the
    /// accessible name of the app tab, which the strip keeps while the session shows another tab, and the icon the
    /// app tab draws.
    ///
    /// - Parameters:
    ///   - entry: the entry Edit Bar opened.
    ///   - session: the open Edit Bar session.
    /// - Returns: the state the popup shows.
    public static func state(for entry: AppEditEntry, in session: EditSession) -> AppEditPopupState {
        let shown = shownEntry(for: entry, layer: session.layer, appTabID: session.appTabID)
        let isLocked = isLockedAppTab(shown, in: session)
        return AppEditPopupState(
            line: line(for: shown, entry: entry, in: session, isLocked: isLocked),
            isLocked: isLocked,
            tabNames: tabNames(for: entry, in: session),
            appIconBundleIDs: appIconBundleIDs(for: entry, in: session))
    }

    /// True when `shown` is the app tab and the session has locked it.
    private static func isLockedAppTab(_ shown: AppEditEntry, in session: EditSession) -> Bool {
        guard case .appTab = shown else { return false }
        return session.isAppTabLocked
    }

    /// The line of the tab on screen, read from the app of `entry` and the copy it names, or nil when `entry` has no
    /// app to name.
    private static func line(
        for shown: AppEditEntry, entry: AppEditEntry, in session: EditSession, isLocked: Bool
    ) -> String? {
        guard let preset = preset(of: entry, in: session) else { return nil }
        let copy = copyGroup(of: entry, in: session)
        return AppEditWords.line(
            for: shown, appName: preset.name, copyName: copy?.name ?? preset.name,
            leftoverCount: AppCopy.leftovers(of: preset, placed: copy?.items ?? []).count, isLocked: isLocked)
    }

    /// The app tab of `entry` with its id, or nil when `entry` is not an app tab or the session holds none.
    private static func appTab(
        of entry: AppEditEntry, in session: EditSession
    ) -> (id: GroupID, preset: AppPreset)? {
        guard case .appTab(let preset) = entry, let id = session.appTabID else { return nil }
        return (id, preset)
    }

    /// The accessible name of the app tab, keyed by its id. Only an app tab is named this way: a copy's tab and a group
    /// take their own names.
    private static func tabNames(for entry: AppEditEntry, in session: EditSession) -> [GroupID: String] {
        guard let tab = appTab(of: entry, in: session) else { return [:] }
        return [tab.id: ViewMenuItem.appButtons(of: tab.preset, isNormal: false).title]
    }

    /// The bundle id of the app whose icon the app tab draws, keyed by its id. Only the app tab draws its app's icon: a
    /// copy's tab keeps its own symbol, and a group has no app.
    private static func appIconBundleIDs(
        for entry: AppEditEntry, in session: EditSession
    ) -> [GroupID: String] {
        guard let tab = appTab(of: entry, in: session) else { return [:] }
        return [tab.id: tab.preset.bundleID]
    }

    /// The app preset of `entry`: the entry's own for an app tab, the copy's for a copy's tab, and nil for a group.
    private static func preset(of entry: AppEditEntry, in session: EditSession) -> AppPreset? {
        switch entry {
        case .appTab(let preset):
            return preset
        case .copyTab(let copy):
            return group(copy, in: session).flatMap(AppCopy.preset(of:))
        case .group:
            return nil
        }
    }

    /// The group that holds the copy of `entry`: the app tab's copy for an app tab, the copy for a copy's tab, and nil
    /// for a group.
    private static func copyGroup(of entry: AppEditEntry, in session: EditSession) -> BarGroup? {
        switch entry {
        case .appTab:
            return session.appTabGroup
        case .copyTab(let copy):
            return group(copy, in: session)
        case .group:
            return nil
        }
    }

    /// The group of the draft with `id`, or nil when the draft holds no such group.
    private static func group(_ id: GroupID, in session: EditSession) -> BarGroup? {
        session.resultingConfig.groups.first { $0.id == id }
    }
}
