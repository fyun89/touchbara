/// One row of the app command table: the fixed command that one of Herdr's command buttons runs, and the tool that
/// runs it. Touchbara owns every field. No config file sets one, so a copied, edited or planted file cannot add a
/// command or change the arguments the tool receives.
public struct AppCommandRow: Equatable, Sendable {
    /// The id of the preset button this row runs for, such as "app.herdr.split-right".
    public let buttonID: String
    /// The bundle id of the app the command goes to, "dev.herdr.app" for Herdr.
    public let bundleID: String
    /// The path of the tool from the home folder. It is a link into the app bundle: "~/.local/bin/herdr-app".
    public let toolPath: String
    /// The code signing identifier the tool must carry. A tool that does not match is refused on every press.
    public let signingIdentifier: String
    /// The team identifier the tool must carry, which pins its developer as well as its identifier.
    public let teamIdentifier: String
    /// The fixed argument list of the command, the same on every press, such as ["do", "pane.split:right"].
    public let arguments: [String]
    /// The key Herdr ships for this command, in Herdr's own name form, such as "cmd-d". A user's keys file can remap
    /// it, and that file is read by this name.
    public let shippedKey: String
    /// True when the button is offered on the bar. Each row stays false until the live checks pass with Herdr running.
    public let offered: Bool
}

extension AppCommandRow {
    /// True when the table offers the row and its key answer offers the button. The key is asked for only an offered
    /// row, so a withheld row never asks for its key. The Edit Bar tile and the Hidden block both read this rule.
    /// The press route reads `offered` alone, since the press rule checks the key itself.
    public func isOffered(by key: @autoclosure () -> HerdrKeyAnswer) -> Bool {
        offered && key().offersButton
    }

    /// The tool's path with the home folder in place of a leading "~/", such as "/Users/example/.local/bin/herdr-app".
    /// The bar checks the file at this path and the runner starts the file it checked, so both read the path here. A
    /// path without a leading "~/" is returned as it is.
    public func expandedToolPath(home: String) -> String {
        guard toolPath.hasPrefix("~/") else { return toolPath }
        return home + String(toolPath.dropFirst())
    }
}

/// The table of app commands. Its rows are the five Herdr buttons that run a command, in bar order. The three Herdr
/// words (Approve, Disapprove and Elaborate) type text instead, so they have no row.
public enum AppCommandTable {
    /// Every row, in bar order.
    public static let rows: [AppCommandRow] = [
        herdr(button: "agents", command: "agent.next", key: "cmd-]"),
        herdr(button: "tabs", command: "tab.next", key: "ctrl-tab"),
        herdr(button: "sidebar", command: "layout.toggle:sidebar", key: "cmd-b"),
        herdr(button: "split-right", command: "pane.split:right", key: "cmd-d"),
        herdr(button: "split-down", command: "pane.split:down", key: "cmd-shift-d")
    ]

    /// The row of Herdr's command tool for the preset button `app.herdr.<button>`. The argument list is `do` followed
    /// by `command`. The identifier and the team are the ones Herdr's tool is signed with.
    private static func herdr(button: String, command: String, key: String) -> AppCommandRow {
        AppCommandRow(
            buttonID: "app.herdr.\(button)", bundleID: "dev.herdr.app", toolPath: "~/.local/bin/herdr-app",
            signingIdentifier: "dev.herdr.app", teamIdentifier: "2W9652Q7QR", arguments: ["do", command],
            shippedKey: key, offered: false)
    }
}
