@testable import TouchbaraCore

/// The fixtures the app command tests share. The shipped table offers no row until the live checks pass, so a test that
/// needs an offered row copies the table with `offered` set, and never changes the shipped table.
enum AppCommandFixtures {
    /// A copy of `row` with `offered` set to `offered`. Every other field is kept as it is.
    static func row(_ row: AppCommandRow, offered: Bool) -> AppCommandRow {
        AppCommandRow(
            buttonID: row.buttonID, bundleID: row.bundleID, toolPath: row.toolPath,
            signingIdentifier: row.signingIdentifier, teamIdentifier: row.teamIdentifier,
            arguments: row.arguments, shippedKey: row.shippedKey, offered: offered)
    }

    /// The five shipped Herdr rows in bar order, each offered, so a test has a route and a block without flipping the
    /// shipped table.
    static var offeredHerdrRows: [AppCommandRow] {
        AppCommandTable.rows.map { row($0, offered: true) }
    }

    /// An offered row for the button `buttonID` of the app with `bundleID`, with fixed test values for its tool and its
    /// key, so a test can add a row of another app to a table.
    static func offeredRow(buttonID: String, bundleID: String) -> AppCommandRow {
        AppCommandRow(
            buttonID: buttonID, bundleID: bundleID, toolPath: "~/.local/bin/test-app",
            signingIdentifier: "dev.test.app", teamIdentifier: "TESTTEAM01", arguments: ["do", "tab.prev"],
            shippedKey: "cmd-[", offered: true)
    }

    /// The ids of the five Herdr buttons in bar order: Next agent, Next tab, the sidebar, Split Right and Split Down.
    static var herdrButtonIDs: [String] {
        [
            "app.herdr.agents", "app.herdr.tabs", "app.herdr.sidebar", "app.herdr.split-right",
            "app.herdr.split-down"
        ]
    }
}
