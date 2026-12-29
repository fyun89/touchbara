import Foundation
import Testing

@testable import TouchbaraCore

/// The names a button's target is known by: the app's name, the host of a web address, and the name of a
/// script file with or without its extension. The title fill-in and the Functions row read them
/// from `ButtonNames`.
@Suite("Names of a button's target")
struct ButtonNamesTests {
    /// Input: the file URL of Safari.app and of Google Chrome.app. Expected: "Safari" and "Google Chrome".
    /// Why: the app name is the file name without ".app", the name a row and a title show.
    @Test("an app is named by its file name without .app")
    func appIsNamedByItsFileName() {
        #expect(ButtonNames.app(URL(fileURLWithPath: "/Applications/Safari.app")) == "Safari")
        #expect(ButtonNames.app(URL(fileURLWithPath: "/Applications/Google Chrome.app")) == "Google Chrome")
    }

    /// Input: https://www.github.com/x and https://example.com/docs. Expected: "github.com" and
    /// "example.com". Why: the host is the name of a web address, without "www.".
    @Test("a web address is named by its host without www.")
    func websiteIsNamedByItsHost() throws {
        let withWWW = try #require(URL(string: "https://www.github.com/x"))
        let plain = try #require(URL(string: "https://example.com/docs"))
        #expect(ButtonNames.website(withWWW) == "github.com")
        #expect(ButtonNames.website(plain) == "example.com")
    }

    /// Input: "/Users/me/bin/deploy.sh". Expected: the file name "deploy.sh" with its extension, and the
    /// title "deploy" without it. Why: a row names the file as it is,
    /// while a button title drops the extension.
    @Test("a script is named with its extension in a row and without it in a title")
    func scriptNamesWithAndWithoutExtension() {
        #expect(ButtonNames.scriptFileName("/Users/me/bin/deploy.sh") == "deploy.sh")
        #expect(ButtonNames.scriptTitle("/Users/me/bin/deploy.sh") == "deploy")
    }

    /// Input: an empty script path. Expected: both names are empty. Why: an empty path names no file, and the
    /// caller decides what a row shows for it.
    @Test("an empty script path names nothing")
    func emptyScriptPathNamesNothing() {
        #expect(ButtonNames.scriptFileName("").isEmpty)
        #expect(ButtonNames.scriptTitle("").isEmpty)
    }
}
