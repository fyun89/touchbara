import Foundation
import Testing

@testable import TouchbaraCore

/// The rows of a Hidden list are kept in the order the list draws them. Return and the row selected after Show read the
/// list's rows, so the list and its display must agree on the order, including the app blocks between Custom and Apps.
@Suite("Hidden list rows follow the drawn order")
struct HiddenListDrawOrderTests {
    private static let herdr = InstalledAppEntry(
        name: "Herdr", path: "/Applications/Herdr.app", bundleID: "dev.herdr.app")
    private static let finder = InstalledAppEntry(
        name: "Finder", path: "/System/Library/CoreServices/Finder.app", bundleID: "com.apple.finder")

    /// The list of the function-keys group with a website button in Hidden, Herdr's five offered buttons and Finder
    /// installed, searched for `query`.
    private static func list(query: String) throws -> HiddenList {
        let site = BarItem(
            id: "site",
            kind: .button(.openURL(URL(string: "https://example.com") ?? URL(fileURLWithPath: "/"))),
            title: "Example")
        let config = EditFixtures.config(functionKeys: PrebuiltGroups.functionKeys.items, unused: [site])
        let session = try EditFixtures.session(config, width: 1200)
        return HiddenList(
            session: session, installed: [herdr, finder], ownBundleID: nil, missingPaths: [],
            bundleIDOfApp: { _ in nil }, appCommandTable: AppCommandFixtures.offeredHerdrRows,
            appCommandKeyAnswer: { _ in .shippedDefault }, query: query)
    }

    /// The entries of a drawn list, in the order they are drawn, with the headings and messages left out.
    private static func drawnEntries(of list: HiddenList) -> [HiddenRow] {
        HiddenDisplay.rows(of: list, apps: .ready).compactMap { row -> HiddenRow? in
            if case .entry(let entry) = row {
                return entry
            }
            return nil
        }
    }

    /// Input: a website button in Hidden, Herdr's five offered buttons, and Finder installed, with no search. Expected:
    /// the list's rows are the drawn entries in the same order, and the order runs the website button, then Herdr's
    /// five buttons, then Finder. Why: the list's order is the order a Return or a selection after Show reads.
    @Test("the rows of the list are the drawn entries, in the same order, with the app block before Apps")
    func listRowsMatchTheDrawnOrder() throws {
        let list = try Self.list(query: "")
        #expect(list.rows == Self.drawnEntries(of: list))
        let ids = list.rows.map(\.id)
        let site = try #require(ids.firstIndex(of: "site"))
        let agents = try #require(ids.firstIndex(of: "app.herdr.agents"))
        let splitDown = try #require(ids.firstIndex(of: "app.herdr.split-down"))
        let finder = try #require(ids.firstIndex(of: Self.finder.rowID))
        #expect(site < agents)
        #expect(agents < splitDown)
        #expect(splitDown < finder)
    }

    /// Input: the same list searched for "split", which keeps only Herdr's two splits. Expected: the list's rows are
    /// the drawn entries in the same order, and they are the two splits only. Why: a search changes which rows are
    /// drawn, and the rows the list keeps must still follow the drawn order.
    @Test("a search keeps the drawn order for the rows it keeps")
    func searchKeepsTheDrawnOrder() throws {
        let list = try Self.list(query: "split")
        #expect(list.rows == Self.drawnEntries(of: list))
        #expect(list.rows.map(\.id) == ["app.herdr.split-right", "app.herdr.split-down"])
    }
}
