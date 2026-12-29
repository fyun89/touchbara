import Testing

@testable import TouchbaraCore

/// The sentence a script's exit reports on the status menu. It names the button of the press that started
/// the run, so a late report still says which button it is about.
@Suite("Script exit sentence")
struct ScriptExitWordsTests {
    /// Input: exit code 0 for "deploy". Expected: no sentence. Why: a script that finished cleanly reports nothing.
    @Test("a clean exit reports no sentence")
    func cleanExitSaysNothing() {
        #expect(ScriptExitWords.sentence(title: "deploy", exitCode: 0) == nil)
    }

    /// Input: exit code 2 for "deploy". Expected: the title in curly quotes and the code in brackets. Why:
    /// the status menu shows this sentence exactly as it is built.
    @Test("a non-zero exit names the button and its code")
    func nonZeroExitNamesTheButtonAndCode() {
        #expect(
            ScriptExitWords.sentence(title: "deploy", exitCode: 2)
                == "\u{201C}deploy\u{201D} stopped with an error (code 2).")
    }

    /// Input: exit code 255, the largest code a script can exit with. Expected: the sentence shows 255. Why: the
    /// code is shown as the script gave it, with no cap.
    @Test("the largest exit code is shown as it is")
    func largestCodeIsShown() {
        #expect(ScriptExitWords.sentence(title: "deploy", exitCode: 255)?.contains("(code 255).") == true)
    }

    /// Input: exit code -1, which the spawner reports for a script killed by a signal or a wait that failed. Expected:
    /// a sentence that says it stopped, with no code. Why: -1 is not a code the script chose, so it must not read as
    /// "code -1".
    @Test("a stop with no exit code says it stopped unexpectedly and shows no code")
    func signalStopHasNoCode() throws {
        let sentence = try #require(ScriptExitWords.sentence(title: "deploy", exitCode: -1))
        #expect(sentence == "\u{201C}deploy\u{201D} stopped unexpectedly.")
        #expect(!sentence.contains("code"))
    }

    /// Input: two presses of different buttons, each with its own title. Expected: each sentence names only its own
    /// title. Why: a late exit reports its own press, so it never names another button.
    @Test("each sentence names the button of its own press")
    func sentenceNamesItsOwnButton() throws {
        let backup = try #require(ScriptExitWords.sentence(title: "Backup", exitCode: 1))
        let deploy = try #require(ScriptExitWords.sentence(title: "deploy", exitCode: 1))
        #expect(backup.hasPrefix("\u{201C}Backup\u{201D}"))
        #expect(deploy.hasPrefix("\u{201C}deploy\u{201D}"))
    }
}
