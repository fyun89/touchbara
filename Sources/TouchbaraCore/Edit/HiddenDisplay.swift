/// The state of the Apps part of the Hidden list: ready, still being read, or read with no folder readable.
public enum HiddenAppsStatus: Equatable, Sendable {
    /// The folders are read, or the read has not yet taken long enough to show.
    case ready
    /// The folders are still being read, which the Apps heading says with "Finding apps…".
    case finding
    /// No folder could be read, which the Apps heading says with "Can't read the Applications folders.".
    case unreadable
}

/// A message row of the Hidden list. A message is never selected.
public enum HiddenMessage: Equatable, Sendable {
    /// "Finding apps…" under Apps, while the folders are read.
    case findingApps
    /// "Can't read the Applications folders." under Apps, when no folder can be read.
    case cannotReadFolders
    /// "No matches. Items on this group are in Displayed." when no entry matches the search.
    case noMatch

    /// The words the message is drawn with.
    public var text: String {
        switch self {
        case .findingApps:
            return "Finding apps…"
        case .cannotReadFolders:
            return "Can't read the Applications folders."
        case .noMatch:
            return "No matches. Items on this group are in Displayed."
        }
    }
}

/// One drawn row of the Hidden list, in draw order: a heading, an app's heading, an entry or a message.
public enum HiddenDisplayRow: Equatable, Sendable {
    /// A heading. Headings are never selected.
    case heading(HiddenSection)
    /// The heading of an installed app's buttons, such as "Herdr Buttons". It is never selected.
    case appHeading(String)
    /// An entry, which can be selected by its id.
    case entry(HiddenRow)
    /// A message. Messages are never selected.
    case message(HiddenMessage)

    /// The id a selection can keep for this row: the id of an entry, or nil for a heading or a message.
    public var selectableID: String? {
        if case .entry(let row) = self {
            return row.id
        }
        return nil
    }
}

extension HiddenDisplayRow: SelectableListRow {}

/// The rows the Hidden list draws, with its headings and messages.
public enum HiddenDisplay {
    /// The rows `list` draws, given the state of the Apps part and whether a reading of the folders is still going.
    /// A heading is drawn only over its rows or its message, so a filtered list keeps only the headings that have a
    /// match. The app blocks are drawn after Custom and before Apps, each under its own heading. Apps keeps its heading
    /// for its message while the folders are read or cannot be read. The no-match message ends the rows when
    /// no entry matches, and it waits while a reading runs, since an app that is not read yet may still match.
    /// `readingRunning` is true from the start of a reading, including the time before "Finding apps…" is due, which
    /// the status alone does not show.
    public static func rows(
        of list: HiddenList, apps: HiddenAppsStatus, readingRunning: Bool = false
    ) -> [HiddenDisplayRow] {
        var rows: [HiddenDisplayRow] = []
        for section in HiddenSection.allCases {
            if section == .apps {
                rows += appBlockRows(list.appBlocks)
            }
            rows += sectionRows(section, of: list, apps: apps)
        }
        let readingWaits = readingRunning || apps == .finding
        if list.showsNoMatch && !readingWaits {
            rows.append(.message(.noMatch))
        }
        return rows
    }

    /// The rows of one heading: the heading, its entries and, for Apps, its message. Nothing is drawn for a heading
    /// that has neither entries nor a message.
    private static func sectionRows(
        _ section: HiddenSection, of list: HiddenList, apps: HiddenAppsStatus
    ) -> [HiddenDisplayRow] {
        let entries = list.sections.first { $0.section == section }?.rows ?? []
        let message = section == .apps ? appMessage(for: apps) : nil
        guard !entries.isEmpty || message != nil else { return [] }
        var rows: [HiddenDisplayRow] = [.heading(section)] + entries.map { HiddenDisplayRow.entry($0) }
        if let message {
            rows.append(.message(message))
        }
        return rows
    }

    /// The drawn rows of the app blocks: each block's heading, then its buttons in their order.
    private static func appBlockRows(_ blocks: [HiddenAppBlock]) -> [HiddenDisplayRow] {
        blocks.flatMap { block in
            [HiddenDisplayRow.appHeading(block.heading)] + block.rows.map { HiddenDisplayRow.entry($0) }
        }
    }

    /// The message the Apps heading shows for `apps`, or nil when the folders are ready.
    private static func appMessage(for apps: HiddenAppsStatus) -> HiddenMessage? {
        switch apps {
        case .ready:
            return nil
        case .finding:
            return .findingApps
        case .unreadable:
            return .cannotReadFolders
        }
    }
}
