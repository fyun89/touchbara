/// A use a group may be chosen for: the Default Group, the Secondary Group, the group that holding fn shows, or the
/// pin of one app. `AppGroupChoice` answers each use the same way for every caller.
public enum GroupUse: Equatable, Sendable {
    /// The Default Group, which the whole bar shows for every app with no choice of its own.
    case defaultGroup
    /// The Secondary Group, which App Group shows for every app that has no app view.
    case secondaryGroup
    /// The group that holding fn shows while the bar has it.
    case holdingFn
    /// The pin of the app with the bundle id `bundleID`, which saves the group as that app's choice.
    case pin(bundleID: String)
}

/// Where a group may be chosen. A group no app carries is open to every use. A group marked for an app may be pinned
/// only for that app. For a bar-wide use (the Default Group, the Secondary Group, holding fn) a marked group is
/// refused when it holds a button that presses only while its app is in front, since the bar would show that button
/// to every app. A marked group with no such button restricts nothing bar-wide.
public enum AppGroupChoice: Sendable {
    /// Whether `group` may be chosen for `use`.
    ///
    /// - Parameters:
    ///   - group: the group of the config.
    ///   - use: the use the choice is for.
    public static func allows(_ group: BarGroup, for use: GroupUse) -> Bool {
        restriction(of: group, for: use) == nil
    }

    /// The words that say why `group` may not be chosen for `use`, "Used only with <App>", or nil when it may be
    /// chosen. The app is named by the short name of its preset, or by its bundle id when no preset belongs to it.
    /// An empty mark is no mark.
    ///
    /// - Parameters:
    ///   - group: the group of the config.
    ///   - use: the use the choice is for.
    public static func restriction(of group: BarGroup, for use: GroupUse) -> String? {
        guard let app = group.app, !app.isEmpty else { return nil }
        switch use {
        case .pin(let bundleID):
            return app == bundleID ? nil : usedOnly(with: app)
        case .defaultGroup, .secondaryGroup, .holdingFn:
            let worksOnlyInApp = group.items.contains { AppCopy.pressTarget(for: $0) != nil }
            return worksOnlyInApp ? usedOnly(with: app) : nil
        }
    }

    /// Whether the group with the id `id` in `groups` exists and may be chosen for `use`.
    static func mayChoose(_ id: GroupID, for use: GroupUse, in groups: [BarGroup]) -> Bool {
        groups.contains { $0.id == id && allows($0, for: use) }
    }

    /// The group that stands in for a choice `use` may not take: the first group that may be chosen for `use`, or,
    /// when no group may, the first group of `groups`, which is the last step. Nil when `groups` is empty.
    static func fallback(for use: GroupUse, in groups: [BarGroup]) -> GroupID? {
        if let usable = groups.first(where: { allows($0, for: use) }) {
            return usable.id
        }
        return groups.first?.id
    }

    /// The name of the app a group is marked for, as a menu shows it beside the group, or nil when no app marks `group`
    /// or the mark is empty.
    ///
    /// - Parameter group: the group of the config.
    static func markName(of group: BarGroup) -> String? {
        guard let app = group.app, !app.isEmpty else { return nil }
        return appName(app)
    }

    /// The name that says which app `bundleID` is: the short name of its preset, or the bundle id when no preset
    /// belongs to it.
    static func appName(_ bundleID: String) -> String {
        AppPresets.preset(for: bundleID)?.name ?? bundleID
    }

    /// The words that name `app` as the app a group is used with.
    private static func usedOnly(with app: String) -> String {
        "Used only with \(appName(app))"
    }
}
