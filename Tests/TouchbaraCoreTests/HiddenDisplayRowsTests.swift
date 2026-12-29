import Testing

@testable import TouchbaraCore

/// The drawn rows of the Hidden list: the headings, the entry rows and the message rows. The rows are built
/// from a Hidden list and the state of the reading of the Applications folders, with the time passed in, so
/// the rules are tested without a window or a clock.
@Suite("Hidden list rows with headings and messages")
struct HiddenDisplayRowsTests {
    /// Input: the default config with one installed app, Notes, and the reading finished. Expected: the headings
    /// Spacers, Keyboard and Apps in that order, and no Custom heading, with the Apps rows A to Z (Calc, Notes,
    /// Safari). Why: a heading comes before its rows, and a heading with no rows is not drawn.
    @Test("headings come in draw order and a heading with no rows is not drawn")
    func headingsComeInDrawOrder() throws {
        let notes = HiddenFixtures.app("Notes", at: "/Applications/Notes.app", bundle: "com.apple.Notes")
        let list = try HiddenFixtures.list(installed: [notes])
        let rows = HiddenDisplay.rows(of: list, apps: .ready)
        #expect(rows.headings == [.spacers, .keyboard, .apps])
        #expect(rows.entryIDs.suffix(3) == ["calculator", "installed:com.apple.Notes", "safari"])
        #expect(rows.messages.isEmpty)
    }

    /// Input: the default config searched for "calc", so only Calc matches. Expected: the Apps heading alone, with
    /// the Calc row under it. Why: the headings of a filtered list are drawn only when they have a row.
    @Test("a search that matches one app draws only the Apps heading")
    func aSearchDrawsOnlyTheHeadingsWithAMatch() throws {
        let rows = HiddenDisplay.rows(of: try HiddenFixtures.list(query: "calc"), apps: .ready)
        #expect(rows.headings == [.apps])
        #expect(rows.entryIDs == ["calculator"])
    }

    /// Input: the default config while the reading of the folders is still going on past the wait. Expected: the
    /// "Finding apps…" message comes last under Apps, after the built-in apps. Why: the message sits
    /// under the existing app items while the folders are read.
    @Test("Finding apps shows under Apps after the existing app items")
    func findingAppsFollowsTheAppItems() throws {
        let rows = HiddenDisplay.rows(of: try HiddenFixtures.list(), apps: .finding)
        #expect(rows.entryIDs.suffix(2) == ["calculator", "safari"])
        #expect(rows.last == .message(.findingApps))
        #expect(rows.messages == [.findingApps])
    }

    /// Input: a search for "volume" with no folder readable. Expected: the Keyboard heading with its volume row,
    /// then the Apps heading, which is drawn for its message alone, and "Can't read the Applications folders." as
    /// the last row. Why: the Apps heading is kept when no app row matches, so the message has a place.
    @Test("an unreadable Applications folder shows its message under Apps, which keeps its heading")
    func unreadableFoldersShowTheirMessage() throws {
        let rows = HiddenDisplay.rows(of: try HiddenFixtures.list(query: "volume"), apps: .unreadable)
        #expect(rows.headings == [.keyboard, .apps])
        #expect(rows.entryIDs == ["volume"])
        #expect(rows.last == .message(.cannotReadFolders))
    }

    /// Input: a search for "zzz", which no row holds, with the reading finished. Expected: one row, the no-match
    /// message, and no heading. Why: a query no row matches draws the no-match row alone.
    @Test("a query no row matches draws only the no-match message")
    func noMatchDrawsOnlyTheMessage() throws {
        let rows = HiddenDisplay.rows(of: try HiddenFixtures.list(query: "zzz"), apps: .ready)
        #expect(rows == [.message(.noMatch)])
    }

    /// Input: the three kinds of row, a heading, an entry and a message. Expected: only the entry has a selectable
    /// id, and the heading and the message have none. Why: headings and messages are never selected, and the
    /// selection is kept by the id an entry carries.
    @Test("only an entry row has an id that can be selected")
    func onlyEntriesAreSelectable() throws {
        let entry = try #require(try HiddenFixtures.list().rows.first)
        #expect(HiddenDisplayRow.heading(.apps).selectableID == nil)
        #expect(HiddenDisplayRow.message(.findingApps).selectableID == nil)
        #expect(HiddenDisplayRow.entry(entry).selectableID == entry.id)
    }

    /// Input: a reading that started at 10.0 seconds on the injected clock, read at 10.49 and at 10.5 seconds.
    /// Expected: the message is not due at 10.49 and is due at 10.5. Why: "Finding apps…" shows only when the reading
    /// takes longer than half a second.
    @Test("Finding apps is due only once the reading has taken half a second")
    func findingWaitsHalfASecond() {
        #expect(InstalledAppReading.status(of: .inProgress(startedAt: 10), now: 10.49) == .ready)
        #expect(InstalledAppReading.status(of: .inProgress(startedAt: 10), now: 10.5) == .finding)
        #expect(InstalledAppReading.status(of: .inProgress(startedAt: 10), now: 12) == .finding)
    }

    /// Input: a finished reading in which no folder could be read, and one in which some folder could be read, and
    /// no reading at all. Expected: unreadable, ready and ready. Why: the message says the folders cannot be read
    /// only when none can be, since one failing folder alone is skipped without a message.
    @Test("a reading that found no readable folder is unreadable, and no reading is ready")
    func unreadableOnlyWhenNoFolderIsReadable() {
        #expect(InstalledAppReading.status(of: .finished(allFoldersUnreadable: true), now: 99) == .unreadable)
        #expect(InstalledAppReading.status(of: .finished(allFoldersUnreadable: false), now: 99) == .ready)
        #expect(InstalledAppReading.status(of: nil, now: 0) == .ready)
    }
}

/// The ids of the entry rows of a drawn list, in draw order.
extension Array where Element == HiddenDisplayRow {
    fileprivate var entryIDs: [String] {
        compactMap { row in
            if case .entry(let entry) = row { return entry.id }
            return nil
        }
    }

    fileprivate var headings: [HiddenSection] {
        compactMap { row in
            if case .heading(let section) = row { return section }
            return nil
        }
    }

    fileprivate var messages: [HiddenMessage] {
        compactMap { row in
            if case .message(let message) = row { return message }
            return nil
        }
    }
}
