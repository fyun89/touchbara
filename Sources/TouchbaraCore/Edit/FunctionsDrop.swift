/// The texts a Functions drag writes and reads on the pasteboard, in one place so that the text a drag writes
/// and the text a drop reads cannot drift apart: the two prefixes, each of them ending in the colon that
/// separates it from the value the text carries, and the digits a Hidden index is written in.
private enum FunctionsDragText {
    /// The prefix of a Displayed payload text, colon included, followed by the item id, which may hold
    /// colons of its own.
    static let displayedPrefix = "displayed:"
    /// The prefix of a Hidden payload text, colon included, followed by the index of the inventory entry.
    static let hiddenPrefix = "hidden:"
    /// The prefix of an installed payload text. The text is the whole row id of the app, which starts with this
    /// prefix, so it is read back whole and never cut at a colon of its own.
    static let installedPrefix = InstalledAppEntry.rowIDPrefix
    /// The prefix of an app button payload text, colon included, followed by the button id, which may hold colons
    /// of its own.
    static let appCommandPrefix = "appcommand:"
    /// The digits an index is written in, so that a value with a sign, a dot or a blank is no index.
    static let digits: ClosedRange<Character> = "0"..."9"

    /// True when `value` is exactly a run of decimal digits, the only form a Hidden index is written in.
    static func isDigitsOnly(_ value: String) -> Bool {
        !value.isEmpty && value.allSatisfy({ digits.contains($0) })
    }

    /// The value that follows `prefix` in `text`, or nil when `text` does not open with that prefix. The
    /// prefixes end in the colon that separates them from their value, and only that one colon separates:
    /// a later colon belongs to the value, so an id that holds colons stays whole.
    static func value(after prefix: String, in text: String) -> String? {
        guard text.hasPrefix(prefix) else { return nil }
        return String(text.dropFirst(prefix.count))
    }
}

/// What a drag between the two lists of the Functions tab carries: one row of one of them. A drag leaves the
/// tab as text on the pasteboard and comes back as one of these values, so that text is the whole contract
/// between the list a row is dragged from and the list it is dropped on, and the enum keeps the two forms
/// apart, so a drop knows which list a row came from.
public enum FunctionsDragPayload: Equatable, Sendable {
    /// A row of the Displayed list, carried by the id of the item its row stands for.
    case displayed(id: String)
    /// A row of the Hidden list, carried by the index of the entry in `FunctionsListModel.hidden`.
    case hidden(index: Int)
    /// A row of the installed apps in the Hidden list, carried by its row id ("installed:<bundle id or path>"). The
    /// row id is the whole text. A drop of it on Displayed shows its app at the drop row, and the row id
    /// itself never reaches config.
    case installed(id: String)
    /// A row of the app buttons in the Hidden list, carried by the id of its button, such as "app.herdr.split-right".
    /// A drop of it on Displayed shows that button at the drop row.
    case appCommand(id: String)

    /// The text of the payload: "displayed:<id>" for a Displayed row, "hidden:<index>" for a Hidden one, the row id
    /// itself for an installed app, and "appcommand:<button id>" for an app button, so that a drag can leave the tab
    /// and meet the drop on this text alone.
    public var text: String {
        switch self {
        case .displayed(let id):
            return FunctionsDragText.displayedPrefix + id
        case .hidden(let index):
            return FunctionsDragText.hiddenPrefix + String(index)
        case .installed(let id):
            return id
        case .appCommand(let id):
            return FunctionsDragText.appCommandPrefix + id
        }
    }

    /// Reads a payload back from `text`. Returns nil for any text that is none of the forms: a text with no colon
    /// or a prefix the rule does not know, an empty id after "displayed:" or "appcommand:", or a "hidden:" value
    /// that is no non-negative whole number, so a drag whose text was mangled on the way drops nothing instead of
    /// guessing a row. An id may hold colons itself, since only the colon the prefix ends in separates the prefix
    /// from the value it carries.
    public init?(text: String) {
        if let id = FunctionsDragText.value(after: FunctionsDragText.displayedPrefix, in: text) {
            guard !id.isEmpty else { return nil }
            self = .displayed(id: id)
            return
        }
        if let id = FunctionsDragText.value(after: FunctionsDragText.appCommandPrefix, in: text) {
            guard !id.isEmpty else { return nil }
            self = .appCommand(id: id)
            return
        }
        if let id = Self.installedID(in: text) {
            self = .installed(id: id)
            return
        }
        guard let value = FunctionsDragText.value(after: FunctionsDragText.hiddenPrefix, in: text)
        else { return nil }
        guard let index = Self.hiddenIndex(in: value) else { return nil }
        self = .hidden(index: index)
    }

    /// The inventory index a Hidden payload text carries. The digits check lets nothing through but a run of
    /// decimal digits, so the conversion cannot fail here, and "1.5", "-1" and "3 " stay no index.
    private static func hiddenIndex(in value: String) -> Int? {
        guard FunctionsDragText.isDigitsOnly(value) else { return nil }
        return Int(value)
    }

    /// The row id an installed payload text carries: the whole text, when it opens with the installed prefix and
    /// has an id after it. Only that prefix is checked, so the id may hold colons of its own.
    private static func installedID(in text: String) -> String? {
        guard let value = FunctionsDragText.value(after: FunctionsDragText.installedPrefix, in: text),
            !value.isEmpty
        else { return nil }
        return text
    }
}

/// The list a drop lands on: the Displayed list, which draws the items of the shown group in bar order and
/// ends with the pinned group switch row, or the Hidden list, which holds what the popup offers for the
/// group. A drop rule reads the list it lands on, since the same payload asks for a different command on
/// each of the two.
public enum FunctionsDropList: Equatable, Sendable {
    /// The Displayed list.
    case displayed
    /// The Hidden list.
    case hidden
}

/// What a drop asks the edit draft to do: move a Displayed item to a place among the items, show a Hidden
/// entry, an installed app or an app button at a place on the shown group, or hide a Displayed item. The drop
/// rule answers here and nowhere else, so the view only hands over the row the table reports and the draft only
/// does the command it is given.
public enum FunctionsDropCommand: Equatable, Sendable {
    /// Move the item `id` to the place `to`, which counts the places the other items leave after the dragged
    /// row lifts out of the list.
    case move(id: String, to: Int)
    /// Take the inventory entry at `inventoryIndex` out of Hidden and place it at `at` on the shown group.
    case show(inventoryIndex: Int, at: Int)
    /// Show the installed app row `id` as a new Open App button at place `at` on the shown group,
    /// as Show makes it. The tab finds the app by the id in the Hidden list it is dropped from.
    case showInstalled(id: String, at: Int)
    /// Show the app button `id` as a new button at place `at` on the shown group. The draft looks the button up by
    /// the id and refuses an id that no app button holds.
    case showAppCommand(id: String, at: Int)
    /// Take the item `id` out of the bar, so the popup offers it again in Hidden.
    case hide(id: String)
}

/// What a drop of one Functions row asks the edit draft to do, read from the payload the drag carries, the
/// list it lands on and the row the table reports, against the list model the drop happens on. The rule
/// lives here so the view only translates an AppKit drop into these values and the draft only does the
/// command it is given; a drop that is not allowed or that leaves the lists as they were answers nil, so the
/// view drops nothing.
public enum FunctionsDropRule {
    /// The command for dropping `payload` on `list` at `row`, where `row` is the row index of the drop as
    /// NSTableView gives it for "drop above row `row`" (0 for the top, the row count for the end), and
    /// `model` is the list model now. Returns nil when the drop does nothing or is not allowed: a drop inside
    /// Hidden, an id or an index the model does not hold, the pinned group switch row, or a drop that leaves
    /// the list as it was. An installed app row dropped on Displayed is a show at the drop row.
    public static func command(
        for payload: FunctionsDragPayload, on list: FunctionsDropList, row: Int, model: FunctionsListModel
    ) -> FunctionsDropCommand? {
        switch (payload, list) {
        case (.displayed(let id), .displayed):
            return displayedMove(id: id, row: row, model: model)
        case (.hidden(let index), .displayed):
            return hiddenShow(index: index, row: row, model: model)
        case (.installed(let id), .displayed):
            return installedShow(id: id, row: row, model: model)
        case (.appCommand(let id), .displayed):
            return appCommandShow(id: id, row: row, model: model)
        case (.displayed(let id), .hidden):
            return displayedHide(id: id, model: model)
        case (.hidden, .hidden), (.installed, .hidden), (.appCommand, .hidden):
            return nil
        }
    }

    /// The move a Displayed row dropped on Displayed asks for. The row must be a movable row of `model`, and
    /// the place counts the place the row takes with it once it lifts out, so a drop above a lower row lands
    /// one place higher and a drop that leaves the list as it was asks for nothing.
    private static func displayedMove(
        id: String, row: Int, model: FunctionsListModel
    ) -> FunctionsDropCommand? {
        guard let from = Self.movableIndex(of: id, in: model) else { return nil }
        let target = Self.targetRow(row, itemCount: Self.itemCount(of: model))
        let place = ReorderPlace.finalIndex(moving: from, droppedAbove: target)
        guard place != from else { return nil }
        return .move(id: id, to: place)
    }

    /// The show a Hidden entry dropped on Displayed asks for. The index must be an entry of the inventory,
    /// and the entry is placed at the row the drop reports, above the row that stands there or after the last
    /// item when the row stands at or past the pinned group switch row.
    private static func hiddenShow(
        index: Int, row: Int, model: FunctionsListModel
    ) -> FunctionsDropCommand? {
        guard model.hidden.indices.contains(index) else { return nil }
        let at = Self.targetRow(row, itemCount: Self.itemCount(of: model))
        return .show(inventoryIndex: index, at: at)
    }

    /// The show an installed app row dropped on Displayed asks for: the row id, at the place the drop reports, as a
    /// Hidden entry is shown. The rule holds no list of installed apps, so it does not look the app up; the
    /// tab finds the row in the Hidden list it is dropped from.
    private static func installedShow(
        id: String, row: Int, model: FunctionsListModel
    ) -> FunctionsDropCommand {
        .showInstalled(id: id, at: Self.targetRow(row, itemCount: Self.itemCount(of: model)))
    }

    /// The show an app button row dropped on Displayed asks for: the button id, at the place the drop reports, as a
    /// Hidden entry is shown. The rule holds no table of app buttons, so the draft checks the id when it shows it.
    private static func appCommandShow(
        id: String, row: Int, model: FunctionsListModel
    ) -> FunctionsDropCommand {
        .showAppCommand(id: id, at: Self.targetRow(row, itemCount: Self.itemCount(of: model)))
    }

    /// The hide a Displayed row dropped on Hidden asks for. Hidden holds every entry the popup can offer and
    /// has no order to place one in, so the row of the drop says nothing and the command only takes the item
    /// out of the bar; the row must still be a movable row of `model`.
    private static func displayedHide(id: String, model: FunctionsListModel) -> FunctionsDropCommand? {
        guard Self.movableIndex(of: id, in: model) != nil else { return nil }
        return .hide(id: id)
    }

    /// The index in `model.displayed` of the row the item `id` stands for, or nil when the model holds no
    /// such row or that row is the pinned group switch row. The switch row stands for no item, so it can
    /// neither move, be hidden nor be shown, and an id the list does not hold is no drag of it.
    private static func movableIndex(of id: String, in model: FunctionsListModel) -> Int? {
        guard let index = model.displayed.firstIndex(where: { $0.id == id }) else { return nil }
        return model.displayed[index].isPinned ? nil : index
    }

    /// How many Displayed rows are items: every row that is not the pinned group switch row, which stands
    /// last, takes no place in the order the items keep, and takes no drop.
    private static func itemCount(of model: FunctionsListModel) -> Int {
        model.displayed.filter { !$0.isPinned }.count
    }

    /// The place a drop lands at: the row of the table, counted as the top of the list when it is negative,
    /// and as the place after the last item when it stands at or past the pinned switch row or past the end,
    /// since nothing may move onto the switch row and no row stands under it.
    private static func targetRow(_ row: Int, itemCount: Int) -> Int {
        min(max(row, 0), itemCount)
    }
}
