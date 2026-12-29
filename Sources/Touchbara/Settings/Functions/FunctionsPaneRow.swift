import Foundation
import TouchbaraCore

/// One row a list pane draws: an item row of Displayed or an entry of Hidden, with the payload that dragging it
/// carries, or a heading, an app's heading or a message of the Hidden list. Only an item or an entry
/// can be selected.
enum FunctionsPaneRow: Equatable, SelectableListRow {
    /// An item row or an entry row, and the payload a drag of it carries (nil when a drag carries nothing).
    case row(FunctionsRow, dragPayload: FunctionsDragPayload?)
    /// A heading of the Hidden list, drawn as a group row that is never selected.
    case heading(HiddenSection)
    /// The heading of an installed app's buttons in the Hidden list, drawn as a text row that is never selected.
    case appHeading(String)
    /// A message of the Hidden list, drawn as a text row that is never selected.
    case message(HiddenMessage)

    /// The id of the row a selection can keep, or nil for a heading or a message.
    var rowID: String? {
        if case .row(let row, _) = self {
            return row.id
        }
        return nil
    }

    /// The id a selection on the row keeps, which is the row id (`SelectableListRow`).
    var selectableID: String? {
        rowID
    }

    /// The payload a drag of the row carries, or nil for a heading, a message or a row that carries nothing.
    var dragPayload: FunctionsDragPayload? {
        if case .row(_, let payload) = self {
            return payload
        }
        return nil
    }

    /// The Functions row the row stands for, or nil for a heading or a message.
    var functionsRow: FunctionsRow? {
        if case .row(let row, _) = self {
            return row
        }
        return nil
    }

    /// The rows of the Displayed list: each item row drags its own item, and the pinned group switch row drags nothing.
    static func displayed(_ rows: [FunctionsRow]) -> [FunctionsPaneRow] {
        rows.map { row in
            .row(row, dragPayload: row.isPinned ? nil : FunctionsDragPayload.displayed(id: row.id))
        }
    }

    /// The rows of the Hidden list as they are drawn: a heading or a message as it is, and an entry as an item row.
    static func hidden(_ rows: [HiddenDisplayRow]) -> [FunctionsPaneRow] {
        rows.map { drawn in
            switch drawn {
            case .heading(let section):
                return .heading(section)
            case .appHeading(let text):
                return .appHeading(text)
            case .message(let message):
                return .message(message)
            case .entry(let entry):
                return .row(functionsRow(for: entry), dragPayload: payload(of: entry))
            }
        }
    }

    /// The payload a drag of the entry carries: the inventory index of an entry of the bar's inventory, the id of an
    /// installed app, which is not in the inventory yet, or the button id of an app button the inventory does not
    /// hold.
    private static func payload(of entry: HiddenRow) -> FunctionsDragPayload? {
        switch entry.source {
        case .inventory(let index):
            return FunctionsDragPayload.hidden(index: index)
        case .installed:
            return FunctionsDragPayload.installed(id: entry.id)
        case .appCommand(let id):
            return FunctionsDragPayload.appCommand(id: id)
        }
    }

    /// The row an entry is drawn with, as the cell draws every item row: its title, its detail, its symbol, its
    /// picture or app icon, its app file and the width of a spacer. A Hidden row has no units text and is never pinned
    /// or dimmed.
    static func functionsRow(for entry: HiddenRow) -> FunctionsRow {
        FunctionsRow(
            id: entry.id, title: entry.title, symbol: entry.symbol, detail: entry.detail, isPinned: false,
            isDimmed: false, spacerWidth: entry.spacerWidth, widthText: nil, image: entry.image,
            appURL: entry.appURL)
    }
}
