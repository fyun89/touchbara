import Foundation
import Testing

@testable import TouchbaraCore

/// A usable file with warnings starts the app at once: nothing is asked, and the warnings come
/// along for the menu and the notice.
@Suite("Startup with a file that has warnings")
struct ConfigStartupWarningsTests {
    /// Input: a file with a bad height. Expected: the app starts on the file's config with the
    /// defaults for the bad value, no message, no note, access open, and the warning. Nothing is
    /// asked. Why: a warning is neither the old format nor a failure, so the launch questions do
    /// not apply.
    @Test("a file with warnings starts with its config and warnings, and nothing is asked")
    func warnedFileStartsWithoutAQuestion() throws {
        try withTemporaryDirectory { directory in
            let file = directory.appending(path: "config.json")
            try Data(#"{"version":2,"bar":{"height":"tall"}}"#.utf8).write(to: file)
            let asker = ScriptedAsker()
            let outcome = ConfigStartupFlow.run(store: ConfigStore(fileURL: file), asker: asker)
            let startup = try #require(outcome.startup)
            #expect(startup.config == ConfigDocument.defaults)
            #expect(startup.message == nil)
            #expect(startup.note == nil)
            #expect(startup.access == .open)
            #expect(WarningFixtures.sortedFields(startup.warnings) == ["bar.height"])
            #expect(asker.questionCount == 0)
        }
    }
}
