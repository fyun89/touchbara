/// What a press of the bar pin does: nothing, or a pin of the view on screen for the app in front. The writer
/// (`PinWriter`) decides what that pin saves, on the owner's document.
public enum PinPress: Equatable, Sendable {
    /// Nothing: the pin is filled, since the view on screen is already the main view, or no app is known, which
    /// disables the pin.
    case nothing
    /// Pins `view` for the app `bundleID`.
    case pin(GroupID, bundleID: String)
}

/// The name the pin's words give the view on screen: its text, and whether that text is plural. A plural text makes
/// the on words say "are" and not "is".
public struct PinViewName: Equatable, Sendable {
    /// The text as the pin's words show it, such as "Media Keys" or "Chrome buttons".
    public let text: String
    /// True when the text names more than one thing, such as the buttons of the app view.
    public let isPlural: Bool
}

/// The one rule of the bar pin for the app in front: what a press does, and the names the pin's words give the view
/// on screen and that app. The pin never writes the whole bar's main view, so it has no press that sets the Default
/// Group.
public enum PinRule: Sendable {
    /// What a press of the pin does. A filled pin does nothing, and so does a pin with no app known. Any other press
    /// pins the view on screen for the app in front.
    ///
    /// - Parameters:
    ///   - shown: the view on screen.
    ///   - main: the view the bar returns to for the app in front.
    ///   - bundleID: the bundle id of the app in front, or nil when no app is known.
    public static func press(shown: GroupID, main: GroupID, bundleID: String?) -> PinPress {
        guard shown != main, let bundleID else { return .nothing }
        return .pin(shown, bundleID: bundleID)
    }

    /// The words that say why the bar pin may not pin `shown` for the app `bundleID`, "Used only with <App>", or nil
    /// when the pin may be made. Only a group of `groups` that the app may not pin gives words: the app view, a missing
    /// group, no app in front, and a group the app may pin all give nil.
    ///
    /// - Parameters:
    ///   - shown: the view on screen.
    ///   - groups: the groups of the config.
    ///   - bundleID: the bundle id of the app in front, or nil when no app is known.
    public static func restriction(shown: GroupID, in groups: [BarGroup], bundleID: String?) -> String? {
        guard let bundleID, shown != GroupID.appView else { return nil }
        guard let group = groups.first(where: { $0.id == shown }) else { return nil }
        return AppGroupChoice.restriction(of: group, for: .pin(bundleID: bundleID))
    }

    /// What a press of the bar pin does once the app in front is taken into account: nothing when the pin is greyed
    /// for `shown` (see `restriction`), and otherwise what `press` does.
    ///
    /// - Parameters:
    ///   - shown: the view on screen.
    ///   - main: the view the bar returns to for the app in front.
    ///   - bundleID: the bundle id of the app in front, or nil when no app is known.
    ///   - groups: the groups of the config.
    public static func allowedPress(
        shown: GroupID, main: GroupID, bundleID: String?, groups: [BarGroup]
    ) -> PinPress {
        if restriction(shown: shown, in: groups, bundleID: bundleID) != nil {
            return .nothing
        }
        return press(shown: shown, main: main, bundleID: bundleID)
    }

    /// The name the pin's words give the app `bundleID`: the short name of its preset when it has one, else the name
    /// the running app reports, else the bundle id, since an app that reports no name is still the app the pin is for.
    /// Nil when no app is known.
    ///
    /// - Parameters:
    ///   - bundleID: the bundle id of the app in front, or nil when no app is known.
    ///   - preset: the preset of the app, or nil when the app has none.
    ///   - runningName: the name the running app reports for itself, or nil when it reports none.
    public static func appName(bundleID: String?, preset: AppPreset?, runningName: String?) -> String? {
        guard let bundleID else { return nil }
        if let preset {
            return preset.name
        }
        guard let runningName, !runningName.isEmpty else { return bundleID }
        return runningName
    }

    /// The name the pin's words give the view `id` on screen. The app view, when its app has a preset, is named by its
    /// buttons, "<Short name> buttons", which is plural. Any other view takes the name of its group in `groups`, which
    /// is singular, and a view that no group has takes its own text. The group switch still names the app view by its
    /// app alone; only the pin's words use the buttons.
    ///
    /// - Parameters:
    ///   - id: the view on screen.
    ///   - groups: the groups of the config.
    ///   - preset: the preset of the app in front, or nil when no preset belongs to it, or when a group of the file
    ///     already has the id of the app view, since that group hides the app view.
    public static func viewName(of id: GroupID, in groups: [BarGroup], preset: AppPreset?) -> PinViewName {
        if id == GroupID.appView, let preset {
            return PinViewName(text: "\(preset.name) buttons", isPlural: true)
        }
        return PinViewName(text: groups.first { $0.id == id }?.name ?? id.rawValue, isPlural: false)
    }
}
