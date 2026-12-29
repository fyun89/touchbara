import Testing

@testable import TouchbaraCore

/// The selection of the Hidden list across the rebuilds that a search and a scan result cause. The selection
/// names an entry by its id, so a row that moves when apps arrive keeps its selection, and a heading or a
/// message is never the selection.
@Suite("Hidden selection across search and scan results")
struct HiddenSelectionDisplayTests {
    /// The Google Chrome app, which sorts before Safari in the Apps list.
    private let chrome = HiddenFixtures.app(
        "Google Chrome", at: "/Applications/Google Chrome.app", bundle: "com.google.Chrome")

    /// Input: Safari selected in the default config, and the scan finds Chrome, which is drawn above Safari.
    /// Expected: Safari stays selected, and its row has moved. Why: a late scan result must not move the
    /// selection, so the selection names the entry and not the place it had.
    @Test("a scan result that adds an app above the selected row keeps the selection on its entry")
    func selectionSurvivesAScanResult() throws {
        let before = HiddenDisplay.rows(of: try HiddenFixtures.list(), apps: .ready)
        let after = HiddenDisplay.rows(of: try HiddenFixtures.list(installed: [chrome]), apps: .ready)
        #expect(HiddenSelection.keptEntry("safari", in: after) == "safari")
        #expect(entryIDs(in: after).firstIndex(of: "safari") != entryIDs(in: before).firstIndex(of: "safari"))
    }

    /// Input: Safari selected, and a search for "calc" that filters it out. Expected: nothing stays selected.
    /// Why: a filter that removes the selected row keeps nothing, as the list has no row to select.
    @Test("a search that filters out the selected row keeps nothing")
    func filteredOutSelectionIsNotKept() throws {
        let filtered = HiddenDisplay.rows(of: try HiddenFixtures.list(query: "calc"), apps: .ready)
        #expect(HiddenSelection.keptEntry("safari", in: filtered) == nil)
    }

    /// Input: a selection equal to the title of the Apps heading, and the drawn rows that include that
    /// heading. Expected: nothing stays selected. Why: a heading is never selected, so no string names one.
    @Test("a heading is never kept as the selection")
    func headingIsNeverKept() throws {
        let rows = HiddenDisplay.rows(of: try HiddenFixtures.list(), apps: .ready)
        #expect(rows.contains(.heading(.apps)))
        #expect(HiddenDisplayRow.heading(.apps).selectableID == nil)
        #expect(HiddenSelection.keptEntry("Apps", in: rows) == nil)
    }

    /// Input: a message row drawn under Apps while the apps are read, and a selection that names the message.
    /// Expected: nothing stays selected, and with no selection at all nothing is selected either. Why:
    /// "Finding apps…" and the other messages are never selected, so no selection can name one.
    @Test("a message row is never kept as the selection")
    func messagesAreNeverKept() throws {
        let rows = HiddenDisplay.rows(of: try HiddenFixtures.list(), apps: .finding)
        #expect(rows.contains(.message(.findingApps)))
        #expect(HiddenDisplayRow.message(.findingApps).selectableID == nil)
        #expect(HiddenSelection.keptEntry("findingApps", in: rows) == nil)
        #expect(HiddenSelection.keptEntry(nil, in: rows) == nil)
    }

    /// The ids of the entry rows of `rows`, in draw order.
    private func entryIDs(in rows: [HiddenDisplayRow]) -> [String] {
        rows.compactMap { row in
            if case .entry(let entry) = row { return entry.id }
            return nil
        }
    }
}
