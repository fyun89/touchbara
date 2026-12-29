import Foundation
import Testing

@testable import TouchbaraCore

/// Which step addresses open an app: a file whose name ends in .app in any case, with a name before the dot. The step
/// rule and the step summaries ask the same question, so a step the rule accepts as an app is named as an app.
@Suite("Step addresses that open an app")
struct MacroRuleAppStepTests {
    /// Input: Safari.app, the same name in capitals, and a web address whose name ends in .app. Expected: the first
    /// two open an app and the web address does not. Why: an app bundle is a file, so a web address is never an app
    /// step, whatever its name ends in.
    @Test("an app bundle file opens an app, in any case, and a web address never does")
    func appBundlesOpenAnApp() throws {
        #expect(MacroRule.opensAnApp(URL(fileURLWithPath: "/Applications/Safari.app")))
        #expect(MacroRule.opensAnApp(URL(fileURLWithPath: "/Applications/NOTES.APP")))
        #expect(!MacroRule.opensAnApp(try #require(URL(string: "https://example.com/Notes.app"))))
    }

    /// Input: a text file, and a file named only ".app", with nothing before the dot. Expected: neither opens an app.
    /// Why: a document opens no app, and a bundle name needs at least one character before ".app".
    @Test("a document, and a name with nothing before .app, open no app")
    func documentsOpenNoApp() {
        #expect(!MacroRule.opensAnApp(URL(fileURLWithPath: "/Users/me/notes.txt")))
        #expect(!MacroRule.opensAnApp(URL(fileURLWithPath: "/Applications/.app")))
    }
}
