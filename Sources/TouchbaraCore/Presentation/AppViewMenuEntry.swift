/// The app row of the status menu, as data: the app in front, shown after the group rows while that app has a
/// preset. The app turns it into an `NSMenuItem`: the title, the app's icon (drawn from `bundleID`), the key
/// equivalent, the check mark and whether the row can be chosen at all.
public struct AppViewMenuEntry: Equatable, Sendable {
    /// The short name of the app, as its preset names it. The row's title.
    public let title: String
    /// The bundle id of the app the row is for, which the app uses to draw the app's icon.
    public let bundleID: String
    /// "0", which is Command-0. No group row uses it: the groups take "1" to "9", and Settings takes Command-comma.
    public let keyEquivalent: String
    /// True when the app view is the view the menu marks as chosen.
    public let isChecked: Bool
    /// False while editing, when the app view is not on the bar and a choice of the row would do nothing.
    public let isEnabled: Bool

    /// The app row for `app`, or nil when no app with a preset is in front, which leaves the row out of the menu.
    /// The row is checked when `selected` is the app view, and disabled while `editing`.
    public static func make(app: AppPreset?, selected: GroupID, editing: Bool) -> AppViewMenuEntry? {
        guard let app else {
            return nil
        }
        return AppViewMenuEntry(
            title: app.name, bundleID: app.bundleID, keyEquivalent: "0",
            isChecked: selected == GroupID.appView,
            isEnabled: !editing)
    }
}
