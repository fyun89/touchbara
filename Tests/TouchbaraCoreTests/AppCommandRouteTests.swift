import Testing

@testable import TouchbaraCore

/// The route of an app command reference: the offered row of the command table that the reference
/// names. Only a reference to an offered row has a route, so a press reaches the command tool only
/// through a row the table holds.
@Suite("App command route")
struct AppCommandRouteTests {
    /// A row for a test to place in a table. Its fields are fixed test values, not Herdr's, so no test
    /// depends on the shipped table being offered.
    private static func injectedRow(buttonID: String = "app.test.run", offered: Bool) -> AppCommandRow {
        AppCommandRow(
            buttonID: buttonID, bundleID: "dev.test.app", toolPath: "~/.local/bin/test-app",
            signingIdentifier: "dev.test.app", teamIdentifier: "TESTTEAM01", arguments: ["do", "tab.next"],
            shippedKey: "cmd-t", offered: offered)
    }

    /// Input: a reference to "app.test.run", and a table that holds one offered row with that id.
    /// Expected: the route carries that row unchanged. Why: once a row is offered, a press must run the row
    /// the table holds, with its tool, its pins and its fixed arguments.
    @Test("a reference to an offered row gives a route that carries that row")
    func offeredRowGivesItsRoute() {
        let row = Self.injectedRow(offered: true)
        let route = AppCommandRoute.of(.appCommand(button: "app.test.run"), in: [row])
        #expect(route?.row == row)
    }

    /// Input: a reference to "app.test.run", and a table that holds the row with that id but not offered.
    /// Expected: no route. Why: a row stays off the bar until its live checks pass, so a press must not reach
    /// its tool before then.
    @Test("a reference to a row that is not offered gives no route")
    func notOfferedRowGivesNoRoute() {
        let route = AppCommandRoute.of(
            .appCommand(button: "app.test.run"), in: [Self.injectedRow(offered: false)])
        #expect(route == nil)
    }

    /// Input: a reference to "app.test.run" against an empty table, then against a table whose only row has
    /// another id. Expected: no route in either case. Why: a reference to a row the table no longer has
    /// names nothing to run.
    @Test("a reference to an id that no table row holds gives no route")
    func unknownIDGivesNoRoute() {
        #expect(AppCommandRoute.of(.appCommand(button: "app.test.run"), in: []) == nil)
        let other = [Self.injectedRow(buttonID: "app.test.other", offered: true)]
        #expect(AppCommandRoute.of(.appCommand(button: "app.test.run"), in: other) == nil)
    }

    /// Input: references to "app.chrome.back" (a Chrome button) and "app.herdr.approve" (a Herdr word),
    /// against the table as shipped. Expected: no route for either. Why: a button of another app, and a word
    /// that types text, never reach the command tool.
    @Test("a Chrome button and a Herdr word give no route")
    func otherAppsButtonsGiveNoRoute() {
        #expect(AppCommandRoute.of(.appCommand(button: "app.chrome.back"), in: AppCommandTable.rows) == nil)
        #expect(AppCommandRoute.of(.appCommand(button: "app.herdr.approve"), in: AppCommandTable.rows) == nil)
    }

    /// Input: a keystroke action, and a typeText action whose text is "app.test.run", both against a table
    /// that holds an offered row with that id. Expected: no route for either. Why: only an app command
    /// reference names a row, so the other actions keep their own path and never reach the tool.
    @Test("an action that is not an app command gives no route")
    func otherActionsGiveNoRoute() {
        let table = [Self.injectedRow(offered: true)]
        #expect(AppCommandRoute.of(.keystroke(keyCode: 2, modifiers: [.command]), in: table) == nil)
        #expect(AppCommandRoute.of(.typeText("app.test.run"), in: table) == nil)
    }
}
