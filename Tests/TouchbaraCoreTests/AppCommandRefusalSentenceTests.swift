import Testing

@testable import TouchbaraCore

@Suite("The tooltip of a dimmed app command button, by the refusal that dims it")
struct AppCommandRefusalSentenceTests {
    @Test("no route gets the words that say the app must be in front")
    func noRouteSaysAppMustBeInFront() {
        // Input: the refusal noRoute for Herdr.
        // Expected: "This button needs Herdr in front, so it can't work in a group."
        // Why: a button with no background route works only while its app is in front.
        let sentence = AppCommandWords.sentence(for: .noRoute, app: "Herdr")
        #expect(sentence == "This button needs Herdr in front, so it can't work in a group.")
    }

    @Test("a key that is not a command gets the same words as no route")
    func keyNotACommandSharesNoRouteWords() {
        // Input: the refusal keyNotACommand for Herdr.
        // Expected: the same sentence as noRoute.
        // Why: with no command to run, the button has no route, and the user sees the same reason.
        let sentence = AppCommandWords.sentence(for: .keyNotACommand, app: "Herdr")
        #expect(sentence == AppCommandWords.sentence(for: .noRoute, app: "Herdr"))
    }

    @Test("an app that is not on this Mac gets the not-installed words")
    func notInstalledGetsNotOnThisMac() {
        // Input: the refusal notInstalled for Herdr.
        // Expected: "Herdr is not on this Mac."
        // Why: the user sees that the app is missing, not that it is stopped.
        let sentence = AppCommandWords.sentence(for: .notInstalled, app: "Herdr")
        #expect(sentence == "Herdr is not on this Mac.")
    }

    @Test("an installed app whose command tool is missing gets the tool-missing words")
    func toolMissingGetsToolWords() {
        // Input: the refusal toolMissing for Herdr.
        // Expected: "Herdr's command tool is not on this Mac."
        // Why: the app is there, so the words must not say the app is missing.
        let sentence = AppCommandWords.sentence(for: .toolMissing, app: "Herdr")
        #expect(sentence == "Herdr's command tool is not on this Mac.")
    }

    @Test("an installed app that is not running gets the not-running words")
    func notRunningGetsNotRunningWords() {
        // Input: the refusal notRunning for Herdr.
        // Expected: "Herdr is not running."
        // Why: the user sees that starting the app is the fix.
        let sentence = AppCommandWords.sentence(for: .notRunning, app: "Herdr")
        #expect(sentence == "Herdr is not running.")
    }

    @Test("a busy button has no words, since its press is ignored and the button still works")
    func busyHasNoWords() {
        // Input: the refusal busy for Herdr.
        // Expected: nil.
        // Why: a busy button is not dimmed; its press is ignored without a word, so no reason shows.
        #expect(AppCommandWords.sentence(for: .busy, app: "Herdr") == nil)
    }

    @Test("not installed and not running never share words, so each dims with its own reason")
    func notInstalledAndNotRunningDiffer() {
        // Input: the refusals notInstalled and notRunning for Herdr.
        // Expected: two different sentences.
        // Why: a swap of the two would tell the user of a stopped app that it is missing, the wrong reason.
        let missing = AppCommandWords.sentence(for: .notInstalled, app: "Herdr")
        let stopped = AppCommandWords.sentence(for: .notRunning, app: "Herdr")
        #expect(missing != stopped)
    }
}
