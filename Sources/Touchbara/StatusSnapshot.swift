import TouchbaraCore

/// What the status menu shows. It is gathered each time the menu opens, so the menu is never stale.
struct StatusSnapshot {
    /// The groups of the config in order: one radio item each.
    let groups: [BarGroup]
    /// The group the menu marks as chosen.
    let selectedGroup: GroupID
    /// The preset of the app in front for the app row, or nil when no app with a preset is in front. It is nil too
    /// while a group of the file holds the app view id, since that group hides the app view.
    let appViewPreset: AppPreset?
    let nudgerOn: Bool
    /// True while the mini screen is on.
    let miniScreenOn: Bool
    let accessibilityGranted: Bool
    let screenRecordingGranted: Bool
    /// Why the config file could not be used, or nil.
    let configProblem: String?
    /// The messages for the go-to-group buttons of the shown group whose group does not exist.
    let missingSwitchTargets: [String]
    /// The one-time note that the old settings file was set aside, or nil.
    let configNote: String?
    /// The warnings of a usable file, one line each: a value that takes its default for this run, or a kept
    /// key.
    let configWarnings: [String]
    /// How many items of the visible group do not fit the bar.
    let droppedItems: Int
    /// Every other problem, one line each.
    let problems: [String]
    /// True while edit mode is on.
    let editing: Bool
    /// True when Edit Bar can start: the config file loads and the bar is not hidden by a full screen window.
    let canEdit: Bool
    /// Where the last edit went, or why a save failed. Nil when there is nothing to say.
    let editNotice: String?
    /// True while the updater holds a found update, which the status menu offers until its session finishes.
    let updateFound: Bool
}
