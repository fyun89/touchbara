import Testing

@testable import TouchbaraCore

/// The "No matches" row while the Applications folders are read. A query that no row holds says so only once
/// the reading has ended, since an app that is not read yet may still match.
@Suite("No matches waits for the Applications reading")
struct HiddenNoMatchWaitsTests {
    /// Input: a search for "zzz", which no row holds, while the reading is still running and before "Finding
    /// apps…" is due. Expected: no row at all, so no "No matches" message. Why: the reading has not finished,
    /// so an app not read yet may still match.
    @Test("no matches is withheld while a reading runs, even before the finding wait ends")
    func noMatchIsWithheldWhileTheReadingRuns() throws {
        let rows = HiddenDisplay.rows(
            of: try HiddenFixtures.list(query: "zzz"), apps: .ready, readingRunning: true)
        #expect(rows.isEmpty)
    }

    /// Input: the same search with the reading past the wait, so "Finding apps…" is due. Expected: the Apps
    /// heading with the finding message, and no "No matches" message. Why: the finding message already waits
    /// for the reading, and the no-match message stays back with it.
    @Test("no matches is withheld while Finding apps shows")
    func noMatchIsWithheldWhileFindingAppsShows() throws {
        let rows = HiddenDisplay.rows(
            of: try HiddenFixtures.list(query: "zzz"), apps: .finding, readingRunning: true)
        #expect(rows == [.heading(.apps), .message(.findingApps)])
    }

    /// Input: the same search once the reading has ended and no reading runs. Expected: the "No matches"
    /// message alone. Why: after the reading ends, a query no row holds says so.
    @Test("no matches shows once the reading has ended")
    func noMatchShowsOnceTheReadingEnds() throws {
        let rows = HiddenDisplay.rows(
            of: try HiddenFixtures.list(query: "zzz"), apps: .ready, readingRunning: false)
        #expect(rows == [.message(.noMatch)])
    }

    /// Input: a reading that started at 10.0 seconds, read at 10.1 seconds, with the search "zzz". Expected:
    /// the status is still ready, and no row is drawn, because the rule reads whether a reading runs and not
    /// only the status. Why: the tenth of a second before "Finding apps…" is due is the window in which "No
    /// matches" would wrongly show.
    @Test("a reading that has run for a tenth of a second withholds no matches")
    func noMatchIsWithheldBeforeTheWaitEnds() throws {
        let reading = InstalledAppReading.inProgress(startedAt: 10)
        let status = InstalledAppReading.status(of: reading, now: 10.1)
        #expect(status == .ready)
        let rows = HiddenDisplay.rows(
            of: try HiddenFixtures.list(query: "zzz"), apps: status,
            readingRunning: InstalledAppReading.isRunning(reading))
        #expect(rows.isEmpty)
    }

    /// Input: a reading in progress, a finished reading that found a folder, a finished reading that found none,
    /// and no reading at all. Expected: running, not running, not running and not running. Why: only a reading that
    /// has not finished keeps "No matches" back.
    @Test("only a reading still in progress counts as running")
    func onlyAnUnfinishedReadingIsRunning() {
        #expect(InstalledAppReading.isRunning(.inProgress(startedAt: 10)))
        #expect(InstalledAppReading.isRunning(.finished(allFoldersUnreadable: false)) == false)
        #expect(InstalledAppReading.isRunning(.finished(allFoldersUnreadable: true)) == false)
        #expect(InstalledAppReading.isRunning(nil) == false)
    }
}
