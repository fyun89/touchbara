import Testing

@testable import TouchbaraCore

@Suite("The tool path of an app command, with the home folder in place of ~/")
struct AppCommandExpandedToolPathTests {
    @Test("a tool path that starts with ~/ takes the home folder in its place")
    func tildePathTakesTheHomeFolder() throws {
        // Input: Herdr's row, whose tool is "~/.local/bin/herdr-app", and the home folder "/Users/example".
        // Expected: "/Users/example/.local/bin/herdr-app". Why: the bar and the runner must check the same file.
        let row = try #require(AppCommandTable.rows.first)
        #expect(row.expandedToolPath(home: "/Users/example") == "/Users/example/.local/bin/herdr-app")
    }

    @Test("an absolute tool path is returned as it is, whatever the home folder")
    func absolutePathIsKept() {
        // Input: a row whose tool is "/opt/tools/herdr-app", with the home folder "/Users/example".
        // Expected: the same path. Why: only the ~/ form is a link into the home folder, so an absolute path stays.
        let row = toolRow(path: "/opt/tools/herdr-app")
        #expect(row.expandedToolPath(home: "/Users/example") == "/opt/tools/herdr-app")
    }

    @Test("a tool path that names another user's folder with ~ is returned as it is")
    func otherUsersTildeIsKept() {
        // Input: a row whose tool is "~other/bin/herdr-app", with the home folder "/Users/example".
        // Expected: the same path. Why: the rule reads only the ~/ form, which is this user's folder, and must not
        // guess the folder of another user.
        let row = toolRow(path: "~other/bin/herdr-app")
        #expect(row.expandedToolPath(home: "/Users/example") == "~other/bin/herdr-app")
    }

    /// A row whose tool is at `path`, with its other fields fixed, so a test varies only the path.
    private func toolRow(path: String) -> AppCommandRow {
        AppCommandRow(
            buttonID: "app.test.tool", bundleID: "dev.test.app", toolPath: path,
            signingIdentifier: "dev.test.app", teamIdentifier: "TESTTEAM01", arguments: ["do", "tab.prev"],
            shippedKey: "cmd-[", offered: true)
    }
}
