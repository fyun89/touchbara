import CoreGraphics

/// The view on screen and the app in front when Edit Bar starts. `AppEditOpen.open` resolves
/// the entry from these and the config the edit starts on, so the entry and the session come from one document.
public struct AppEditStart: Equatable, Sendable {
    /// The view the bar shows when Edit Bar starts: the app view, or any group.
    public let onScreen: GroupID
    /// The preset of the app in front, or nil: an app with no built-in view, or no app in front.
    public let preset: AppPreset?
    /// True when an app view is in front as the edit starts, so the session reserves the group switch and the pin.
    public let reservesAppSwitch: Bool

    /// - Parameters:
    ///   - onScreen: the view the bar shows when Edit Bar starts: the app view, or any group.
    ///   - preset: the preset of the app in front, or nil.
    ///   - reservesAppSwitch: true when an app view is in front as the edit starts.
    public init(onScreen: GroupID, preset: AppPreset?, reservesAppSwitch: Bool) {
        self.onScreen = onScreen
        self.preset = preset
        self.reservesAppSwitch = reservesAppSwitch
    }
}

/// What Edit Bar opened: the entry the view on screen resolved to, and the session opened for that entry. Both come
/// from one config document, so they never disagree.
public struct AppEditOpened {
    /// The entry Edit Bar opened.
    public let entry: AppEditEntry
    /// The session opened for `entry`.
    public let session: EditSession
}

/// The session Edit Bar opens for the entry it chose. An app tab opens its provisional copy, and
/// a group or a copy's tab opens the group the entry names. Pure: the tiles come from `offers`, which the App target
/// gives the command buttons of the app in front, so no app is asked here.
public enum AppEditOpen {
    /// The session for `entry`, or nil when the entry names a group the config does not hold. The pin is drawn at the
    /// width of `ItemDefaults.pinWidth`, as every Edit Bar session draws it.
    ///
    /// - Parameters:
    ///   - entry: the entry Edit Bar opened.
    ///   - config: the config Edit Bar starts from.
    ///   - barWidth: the width of the bar.
    ///   - reservesAppSwitch: true when an app view is in front as the edit starts.
    ///   - offers: the command tiles of the app in front, asked with the items the shown group holds, so a tile the
    ///     group already holds is not offered again.
    /// - Returns: the session, or nil.
    public static func session(
        for entry: AppEditEntry, config: ConfigDocument, barWidth: CGFloat, reservesAppSwitch: Bool,
        offers: ([BarItem]) -> [BarItem]
    ) -> EditSession? {
        let pinWidth = ItemDefaults.pinWidth
        switch entry {
        case .appTab(let preset):
            let copy = AppCopy.fittedItems(of: preset, width: barWidth)
            return EditSession(
                config: config, appPreset: preset, barWidth: barWidth, pinWidth: pinWidth,
                reservesAppSwitch: reservesAppSwitch, appCommandOffers: offers(copy))
        case .copyTab(let group), .group(let group):
            let shown = config.items(for: group) ?? []
            return EditSession(
                config: config, layer: group, barWidth: barWidth, pinWidth: pinWidth,
                reservesAppSwitch: reservesAppSwitch, appCommandOffers: offers(shown))
        }
    }

    /// The entry for the view on screen, resolved from `config`, and the session opened for that entry on the same
    /// document, or nil when the view names a group the config does not hold. Both are read from one document, so a
    /// hand edit of the file cannot make the entry and the session disagree.
    ///
    /// - Parameters:
    ///   - start: the view on screen and the app in front when Edit Bar starts.
    ///   - config: the config Edit Bar starts from.
    ///   - barWidth: the width of the bar.
    ///   - offers: the command tiles of the app in front, as `session(for:...)` asks for them.
    /// - Returns: the entry and the session, or nil.
    public static func open(
        _ start: AppEditStart, config: ConfigDocument, barWidth: CGFloat, offers: ([BarItem]) -> [BarItem]
    ) -> AppEditOpened? {
        let entry = AppEditEntry.resolve(onScreen: start.onScreen, preset: start.preset, in: config)
        guard
            let made = session(
                for: entry, config: config, barWidth: barWidth,
                reservesAppSwitch: start.reservesAppSwitch, offers: offers)
        else {
            return nil
        }
        return AppEditOpened(entry: entry, session: made)
    }
}
