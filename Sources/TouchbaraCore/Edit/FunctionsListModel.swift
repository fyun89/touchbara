import CoreGraphics
import Foundation

/// One row of a Functions list: what the Functions tab draws for one item, and for the group switch row,
/// which is not an item. A row says everything the view draws, so the view needs no rule of its own: the
/// title, the symbol, the detail text, the width of a spacer, and the marks of the bar, pinned and dimmed.
public struct FunctionsRow: Equatable, Sendable {
    /// The id of the pinned group switch row. A bar with two or more groups draws the group switch after
    /// its last item, and the switch is not an item, so its row takes this id instead of an item id.
    public static let pinnedID = "group-switch"
    /// The id of the item the row stands for, or `FunctionsRow.pinnedID` on the pinned group switch row.
    public let id: String
    /// The text of the row: the item's own title, the name of a spacer, or the item id when there is none.
    public let title: String
    /// The SF Symbol name of the row, or nil when the row draws no icon, as every spacer row does.
    public let symbol: String?
    /// The secondary-colour text of the row: the kind of the item, "Always" for a spacer the popup always
    /// offers, "Always last" on the pinned row, or "Not shown: bar full" on a row the bar drops.
    public let detail: String
    /// True only for the pinned group switch row, the one row a bar with two or more groups always draws.
    public let isPinned: Bool
    /// True only for a Displayed row the bar drops at the session's width, so the item is drawn nowhere.
    public let isDimmed: Bool
    /// The width in points of a spacer row, which the view draws as a dashed box of that width, or nil for
    /// any other row, which has no box to draw.
    public let spacerWidth: CGFloat?
    /// The units of the item the row stands for, in the words a resize bar uses, for example "4 units", which
    /// a Displayed item row shows and the bar draws beside the item. Nil on a dropped row, on the pinned
    /// group switch row and on every Hidden row, since none of those is an item the bar draws at the width
    /// the session uses.
    public let widthText: String?
    /// The picture or app icon of the row's item, drawn as it is, or nil when the item has none and on every row
    /// that is not an item, such as the pinned group switch row. It is the same image the bar draws.
    public let image: ItemImage?
    /// The app file the row's item opens, when it is an Open App button for an app, or nil for any other row.
    public let appURL: URL?

    /// Builds one row, naming every field in the order the row is drawn, so a caller can say the whole row.
    /// The width text, the image and the app file come last and hold defaults, so a caller that names seven
    /// fields says a row that shows no units, no picture and no app.
    public init(
        id: String, title: String, symbol: String?, detail: String, isPinned: Bool, isDimmed: Bool,
        spacerWidth: CGFloat?, widthText: String? = nil, image: ItemImage? = nil, appURL: URL? = nil
    ) {
        self.id = id
        self.title = title
        self.symbol = symbol
        self.detail = detail
        self.isPinned = isPinned
        self.isDimmed = isDimmed
        self.spacerWidth = spacerWidth
        self.widthText = widthText
        self.image = image
        self.appURL = appURL
    }

    /// The icon the row draws, by the rule the bar's buttons use (`IconChoice.choose`): the image when the view can
    /// draw it, else the symbol when the system knows its name, else no icon. `imageDrawable` says the view can draw
    /// the row's picture or app icon, which is false for a picture file that is missing.
    public func iconChoice(symbolKnown: Bool, imageDrawable: Bool) -> IconChoice {
        IconChoice.choose(
            hasImage: image != nil, imageDrawable: imageDrawable, hasSymbol: symbol != nil,
            symbolKnown: symbolKnown)
    }
}

/// The fixed texts a Functions row shows, beyond the word of the kind. They live in one place, so both lists
/// word a mark of the bar the same way, and the wording is written once.
private enum FunctionsRowText {
    /// The detail of a Displayed row the bar drops: the item is on screen nowhere at the width the bar uses.
    static let barFull = "Not shown: bar full"
    /// The detail of a Hidden spacer entry: a spacer is never used up, so the popup always offers it.
    static let always = "Always"
    /// The title of the pinned group switch row: pressing it moves the bar to the next group.
    static let pinnedTitle = "Next group"
    /// The symbol of the pinned group switch row: the switch takes the bar somewhere else.
    static let pinnedSymbol = "lock.fill"
    /// The detail of the pinned group switch row: the bar draws the switch after the last item, always.
    static let pinnedDetail = "Always last"
}

/// The rows of the two lists of the Functions tab, read from one edit draft. Displayed is the shown group in
/// bar order, with the rows the bar drops marked and the pinned group switch row last when the bar draws it.
/// Hidden is what the popup offers for the group, the three spacer entries first. The model reads the draft
/// every time it is built, so an edit reaches both lists, and equality follows the draft.
public struct FunctionsListModel: Equatable, Sendable {
    /// The Displayed rows: one per item of the shown group in bar order, then the pinned group switch row
    /// when the config has two or more groups.
    public let displayed: [FunctionsRow]
    /// The Hidden rows: one per entry of the inventory, in the order the popup offers them.
    public let hidden: [FunctionsRow]

    /// Reads the draft of `session` into the two lists. The drop marks follow the width the session uses, so
    /// a narrow bar marks the rows the bar cannot draw, and the pinned row is never marked. Every row the bar
    /// draws also says the units of the item behind it, read from the same draft, so a resize reaches the
    /// width text at once.
    public init(session: EditSession) {
        displayed = Self.displayedRows(session: session)
        hidden = session.inventory.map { Self.hiddenRow($0) }
    }

    /// The Displayed rows of a session: the items in bar order, the ones the layout drops from the end marked as not
    /// shown and dimmed, and the pinned group switch row last when the bar draws the switch. The drop count and the
    /// switch come from the session, so the marks are the layout's own, with the pin counted.
    private static func displayedRows(session: EditSession) -> [FunctionsRow] {
        let items = session.items
        // The layout drops from the end, so the items past this many are the ones no bar tile draws.
        let drawnCount = items.count - session.droppedCount
        let rows = items.enumerated().map { index, item in
            let dropped = index >= drawnCount
            // Only a row the bar draws says the units, since a dropped item is drawn nowhere at this width.
            let units: Int? = dropped ? nil : session.widthUnits(of: item.id)
            return displayedRow(item, isDropped: dropped, widthText: units.map(WidthControl.unitsText))
        }
        // The bar draws the group switch with two or more groups, or with one group when the session reserves the app
        // switch (an app view in front). The switch is not an item, so its row is built here and stands last.
        guard session.drawsGroupSwitch else { return rows }
        return rows + [pinnedRow]
    }

    /// The Displayed row of one item. A full bar drops the last items of a group, so a dropped item's row
    /// says the bar is full and is dimmed, while a drawn item keeps its kind as its detail. The width text is
    /// passed in, since the model reads the units off the session, and a dropped row is given none.
    private static func displayedRow(_ item: BarItem, isDropped: Bool, widthText: String?) -> FunctionsRow {
        FunctionsRow(
            id: item.id, title: rowTitle(item), symbol: item.symbol,
            detail: isDropped ? FunctionsRowText.barFull : detailText(of: item),
            isPinned: false, isDimmed: isDropped, spacerWidth: spacerWidth(of: item),
            widthText: widthText, image: item.image, appURL: item.openedAppURL)
    }

    /// The Hidden row of one inventory entry: the same title, symbol and spacer width as its Displayed
    /// row, and "Always" for a spacer entry, which is never used up, or the kind text for any other entry.
    /// Nothing a popup offers is dimmed or pinned, since every entry it lists can be placed on the group.
    private static func hiddenRow(_ item: BarItem) -> FunctionsRow {
        FunctionsRow(
            id: item.id, title: rowTitle(item), symbol: item.symbol,
            detail: item.kind == .spacer ? FunctionsRowText.always : detailText(of: item),
            isPinned: false, isDimmed: false, spacerWidth: spacerWidth(of: item),
            image: item.image, appURL: item.openedAppURL)
    }

    /// The pinned group switch row, the row the bar draws after its last item when it draws the group switch: with two
    /// or more groups, or with one group and an app view in front. It is not an item, so it is built here rather than
    /// read from the draft, and it is never dimmed.
    private static let pinnedRow = FunctionsRow(
        id: FunctionsRow.pinnedID, title: FunctionsRowText.pinnedTitle, symbol: FunctionsRowText.pinnedSymbol,
        detail: FunctionsRowText.pinnedDetail, isPinned: true, isDimmed: false, spacerWidth: nil)

    /// The title a row shows: the item's own title when it has one, the name of a spacer for a spacer with
    /// none ("Spacer", "Wide Spacer", or "Spacer, 40 pt" for a hand-edited width), and the item id otherwise,
    /// so that every row is labelled. The model never cuts a title; the view truncates a long title.
    private static func rowTitle(_ item: BarItem) -> String {
        guard item.title.isEmpty else { return item.title }
        return item.kind == .spacer ? SpacerVariant.label(forSpacerWidth: item.width.preferred) : item.id
    }

    /// The width in points of a spacer row, which the view draws as a dashed box of it, and nil for any other
    /// row, which has no box to draw. The preferred width is used, so a spacer shows the width it takes.
    private static func spacerWidth(of item: BarItem) -> CGFloat? {
        item.kind == .spacer ? item.width.preferred : nil
    }

    /// The detail a row shows for an item: what a button the user built does, or the app a built-in app
    /// button opens, and the kind word for every other item.
    private static func detailText(of item: BarItem) -> String {
        ButtonDetail.text(for: item) ?? kindText(of: item.kind)
    }

    /// The kind word a row's detail shows: the name of what the item is, so a row says what it controls.
    private static func kindText(of kind: ItemKind) -> String {
        switch kind {
        case .button:
            return "Button"
        case .toggle:
            return "Toggle"
        case .slider:
            return "Slider"
        case .spacer:
            return "Spacer"
        }
    }
}
