/// The choices of the "or after" pop-up in the Bar block of the General tab: how many counted presses send a temporary
/// view back to the main view, or none, so that only the timer does. Each choice writes one `bar.returnClicks` setting.
public enum ReturnClickChoice: CaseIterable, Sendable {
    /// One counted press sends the view back.
    case one
    /// Two counted presses send the view back.
    case two
    /// Only the timer sends the view back.
    case timerOnly

    /// The `bar.returnClicks` setting this choice writes.
    public var clicks: ReturnClicks {
        switch self {
        case .one:
            return .one
        case .two:
            return .two
        case .timerOnly:
            return .timer
        }
    }

    /// The words of the pop-up item, as the Bar block shows them.
    public var title: String {
        switch self {
        case .one:
            return "or after 1 click"
        case .two:
            return "or after 2 clicks"
        case .timerOnly:
            return "on the timer only"
        }
    }
}

/// What the Bar block of the General tab shows of the bar's main view, its Default Group, Secondary Group and
/// holding-fn pop-ups and its return settings, read from the config. It is a plain value built from a
/// document: the pop-ups read it, and nothing here reads or writes the file.
public struct BarSettingsModel: Equatable, Sendable {
    /// The groups in config order. App views are not listed, since each belongs to its app and not to the whole bar.
    public let groups: [BarGroup]
    /// The main view of the whole bar, which `MainView.resolve(in:)` gives: the saved group, or the first group when
    /// the saved one is gone.
    public let mainView: GroupID
    /// The Default Group pop-up: the groups, then App Group, with the choice that is the Default Group selected.
    public let defaultGroup: DefaultGroupPopUp
    /// The Secondary Group pop-up, or nil while it is hidden, which is while the Default Group is a group.
    public let secondary: SecondaryGroupPopUp?
    /// The seconds a temporary view waits before the bar returns it, or nil for "never", which the file stores as
    /// `bar.returnClicks` off.
    public let seconds: Int?
    /// The click choice the clicks pop-up shows. While the timer is "never" it is the choice the app kept for this run,
    /// shown dimmed.
    public let clickChoice: ReturnClickChoice
    /// Whether the clicks pop-up is enabled: false while the timer is "never".
    public let clicksEnabled: Bool
    /// The holding-fn pop-up: the groups in config order, then Next group, with the choice that holding fn
    /// shows selected.
    public let fnHold: FnHoldPopUp

    /// Reads the Bar block's values from `document`.
    ///
    /// - Parameters:
    ///   - document: the config the bar runs with. Its groups, main view, take-over and return settings are read.
    ///   - keptChoice: the click choice the app kept for this run while the timer is "never". The file does not hold
    ///     it, since "never" is stored as clicks off, so a relaunch passes the default.
    public init(document: ConfigDocument, keptChoice: ReturnClickChoice) {
        let shown = MainView.resolve(in: document)
        let defaultChoice = DefaultGroupChoice.saved(takeOver: document.appViewsTakeOver, in: document)
        groups = document.groups
        mainView = shown
        let defaultItems = ViewMenuItem.groups(document.groups, use: .defaultGroup)
        defaultGroup = DefaultGroupPopUp(groups: defaultItems, selected: defaultChoice)
        let secondaryItems = ViewMenuItem.groups(document.groups, use: .secondaryGroup)
        secondary =
            document.appViewsTakeOver
            ? SecondaryGroupPopUp(groups: secondaryItems, selected: shown) : nil
        seconds = document.returnClicks == .off ? nil : document.returnSeconds
        clickChoice = Self.choice(for: document.returnClicks, kept: keptChoice)
        clicksEnabled = document.returnClicks != .off
        let holdChoice = FnHoldChoice.effectiveChoice(document.fnHold, in: document.groups)
        let holdItems = ViewMenuItem.groups(document.groups, use: .holdingFn)
        fnHold = FnHoldPopUp(groups: holdItems, selected: holdChoice)
    }

    /// The words of the timer pop-up item for `seconds`: "after 5 seconds" and so on, and "never" for nil.
    public static func title(forSeconds seconds: Int?) -> String {
        guard let seconds else { return "never" }
        return "after \(seconds) seconds"
    }

    /// The return policy that a pop-up press writes, from the timer and the click choice that are shown.
    ///
    /// "Never" keeps `current` as the seconds, since the file keeps them, and turns the clicks off. A timer sets its
    /// own seconds, with the clicks that its choice gives.
    ///
    /// - Parameters:
    ///   - seconds: the timer that was chosen, or nil for "never".
    ///   - choice: the click choice that is shown.
    ///   - current: the seconds the config holds now, which "never" keeps.
    public static func policy(seconds: Int?, choice: ReturnClickChoice, current: Int) -> ReturnPolicy {
        guard let seconds else {
            return ReturnPolicy(seconds: current, clicks: .off)
        }
        return ReturnPolicy(seconds: seconds, clicks: choice.clicks)
    }

    /// The click choice that a saved click setting shows: the choice of one, two or timer, and `kept` for off.
    private static func choice(for clicks: ReturnClicks, kept: ReturnClickChoice) -> ReturnClickChoice {
        switch clicks {
        case .one:
            return .one
        case .two:
            return .two
        case .timer:
            return .timerOnly
        case .off:
            return kept
        }
    }
}

/// One item of a view pop-up in the Settings General tab: a group of the file, or the app view of one app. The pop-ups
/// that list groups title each item with the group's name, and with the name of the app the group is marked for. The
/// list of apps adds the normal-view mark and the app's own buttons.
public struct ViewMenuItem: Equatable, Sendable {
    /// The view the item stands for: a group of the file, or `GroupID.appView` for the app's own buttons.
    public let view: GroupID
    /// The words the item shows: the group's name, or "<Short name> buttons", with " (normal)" after the normal view.
    public let title: String
    /// The SF Symbol names to try for the group's icon, best first. Empty for the app view, whose icon is the app's.
    public let symbolCandidates: [String]
    /// Why the item may not be chosen, such as "Used only with Chrome", or nil when it may. A disabled item stays in
    /// its menu, greyed, so the choice that a menu shows is still visible.
    public let disabledReason: String?
    /// The short name of the app the group is marked for, such as "Chrome", or nil when no app marks it. Always nil for
    /// the app's own buttons, which name their app in the title.
    public let markName: String?

    /// The words a menu shows for the item. A greyed item shows its reason in brackets, since the reason already names
    /// the app; otherwise a marked group shows the app's name in brackets; otherwise the title alone.
    public var menuTitle: String {
        if let disabledReason {
            return "\(title) (\(disabledReason))"
        }
        if let markName {
            return "\(title) (\(markName))"
        }
        return title
    }

    /// True when the item is greyed: it may not be chosen, and `disabledReason` says why.
    public var isDisabled: Bool {
        disabledReason != nil
    }

    /// Creates one item from its parts. An item with no `disabledReason` may be chosen, and an item with no `markName`
    /// is marked for no app.
    public init(
        view: GroupID, title: String, symbolCandidates: [String], disabledReason: String? = nil,
        markName: String? = nil
    ) {
        self.view = view
        self.title = title
        self.symbolCandidates = symbolCandidates
        self.disabledReason = disabledReason
        self.markName = markName
    }

    /// The items of `groups` in config order, one for each group, with its name and its icon names. The group that is
    /// `normal` carries " (normal)" after its name, and a nil `normal` marks no group. With a `use`, a group that may
    /// not be chosen for it is greyed with its reason; a nil `use` greys nothing.
    ///
    /// - Parameters:
    ///   - groups: the groups of the config, in config order.
    ///   - normal: the normal view of the app the pop-up is for, or nil when no mark is wanted.
    ///   - use: the use the menu offers the groups for, or nil when no group is greyed.
    static func groups(_ groups: [BarGroup], normal: GroupID? = nil, use: GroupUse? = nil) -> [ViewMenuItem] {
        groups.map { group in
            ViewMenuItem(
                view: group.id, title: marked(group.name, isNormal: group.id == normal),
                symbolCandidates: GroupIcon.candidates(for: group.symbol),
                disabledReason: use.flatMap { AppGroupChoice.restriction(of: group, for: $0) },
                markName: AppGroupChoice.markName(of: group))
        }
    }

    /// The item of the app's own buttons: "<Short name> buttons", with " (normal)" after it when it is the normal view.
    /// It has no symbol names, since its icon is the app's own.
    static func appButtons(of preset: AppPreset, isNormal: Bool) -> ViewMenuItem {
        ViewMenuItem(
            view: .appView, title: marked("\(preset.name) buttons", isNormal: isNormal), symbolCandidates: [])
    }

    /// The words of an item, with the normal-view mark after them when `isNormal` is true.
    private static func marked(_ title: String, isNormal: Bool) -> String {
        isNormal ? "\(title) (normal)" : title
    }
}

/// One item of the Default Group pop-up: a group of the file, or App Group.
public enum DefaultGroupItem: Equatable, Sendable {
    /// A group of the file, with its name and its icon names.
    case group(ViewMenuItem)
    /// App Group, which the pop-up titles `DefaultGroupPopUp.appGroupTitle`.
    case appGroup

    /// The choice the item makes when the pop-up picks it: its group as the Default Group, or App Group.
    public var choice: DefaultGroupChoice {
        switch self {
        case .group(let item):
            return .group(item.view)
        case .appGroup:
            return .appGroup
        }
    }
}

/// The Default Group pop-up of the Bar block: the groups in config order with their icons, then App Group. It selects
/// App Group while the app's own buttons take the bar, and otherwise the group that the bar returns to.
public struct DefaultGroupPopUp: Equatable, Sendable {
    /// The label the pop-up is named by.
    public static let label = "Default Group"
    /// The title of the App Group item, which the pop-up lists after the groups.
    public static let appGroupTitle = "App Group"

    /// The items in the order the pop-up lists them: the groups in config order, then App Group.
    public let items: [DefaultGroupItem]
    /// The choice the pop-up selects: App Group, or the group that is the Default Group.
    public let selected: DefaultGroupChoice

    /// Creates the pop-up from the groups it lists, in config order, and the choice it selects. App Group is listed
    /// after the groups.
    public init(groups: [ViewMenuItem], selected: DefaultGroupChoice) {
        items = groups.map { DefaultGroupItem.group($0) } + [DefaultGroupItem.appGroup]
        self.selected = selected
    }
}

/// The Secondary Group pop-up of the Bar block, shown only while App Group is the Default Group. It selects the group
/// that apps with no buttons of their own show, which is the whole bar's main view under App Group.
public struct SecondaryGroupPopUp: Equatable, Sendable {
    /// The label the pop-up is named by.
    public static let label = "Secondary Group"
    /// The caption under the pop-up, which says what the Secondary Group is for.
    public static let caption = "Used for apps that don't have their own buttons."

    /// The groups in config order, each with its name and icon names.
    public let groups: [ViewMenuItem]
    /// The group the pop-up selects.
    public let selected: GroupID

    /// Creates the pop-up from its groups and the group it selects.
    public init(groups: [ViewMenuItem], selected: GroupID) {
        self.groups = groups
        self.selected = selected
    }
}

/// One item of the holding-fn pop-up: a group of the file, or Next group, which steps to the next group in
/// the list.
public enum FnHoldItem: Equatable, Sendable {
    /// A group of the file, with its name and its icon names.
    case group(ViewMenuItem)
    /// Next group, which holding fn steps to from the group the bar is on.
    case nextGroup

    /// The choice the item makes when the pop-up picks it: its group, or the next group.
    public var choice: FnHoldChoice {
        switch self {
        case .group(let item):
            return .group(item.view)
        case .nextGroup:
            return .nextGroup
        }
    }
}

/// The holding-fn pop-up of the Bar block: the groups in config order with their icons, then Next group. It
/// selects the choice that holding fn shows, and its caption says what that choice does.
public struct FnHoldPopUp: Equatable, Sendable {
    /// The label the pop-up is named by.
    public static let label = "Holding fn shows"
    /// The title of the Next group item, which the pop-up lists after the groups.
    public static let nextGroupTitle = "Next group"
    /// The caption under the pop-up while a group is chosen.
    private static let groupCaption = """
        Holding fn shows this group. If the bar is already on it, holding fn changes nothing.
        """
    /// The caption under the pop-up while Next group is chosen.
    private static let nextGroupCaption = """
        Holding fn shows the next group, as a tap on the group switch does.
        """

    /// The items in the order the pop-up lists them: the groups in config order, then Next group.
    public let items: [FnHoldItem]
    /// The choice the pop-up selects: the one that holding fn shows.
    public let selected: FnHoldChoice

    /// Creates the pop-up from the groups it lists, in config order, and the choice it selects.
    /// Next group is listed after the groups.
    public init(groups: [ViewMenuItem], selected: FnHoldChoice) {
        items = groups.map { FnHoldItem.group($0) } + [FnHoldItem.nextGroup]
        self.selected = selected
    }

    /// The caption that follows the selected choice: what holding fn does with a group, or with Next group.
    public var caption: String {
        switch selected {
        case .group:
            return Self.groupCaption
        case .nextGroup:
            return Self.nextGroupCaption
        }
    }
}
