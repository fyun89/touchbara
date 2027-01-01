import Testing

@testable import TouchbaraCore

@Suite("Dock setup decision and words")
struct DockSetupTests {
    // Input: each edge with auto-hide on and off. Expected: only a bottom Dock with auto-hide on is set. Why: the
    // bar works best with the Dock hidden at the bottom, so a Dock on a side or the top, or one that stays visible,
    // needs the change.
    @Test("only a bottom Dock with auto-hide on counts as set")
    func onlyBottomWithAutohideIsSet() {
        #expect(DockSetup.isSet(edge: .bottom, autohide: true))
        #expect(!DockSetup.isSet(edge: .bottom, autohide: false))
        #expect(!DockSetup.isSet(edge: .left, autohide: true))
        #expect(!DockSetup.isSet(edge: .right, autohide: true))
        #expect(!DockSetup.isSet(edge: .top, autohide: true))
        #expect(!DockSetup.isSet(edge: .left, autohide: false))
        #expect(!DockSetup.isSet(edge: .right, autohide: false))
        #expect(!DockSetup.isSet(edge: .top, autohide: false))
    }

    // Input: the four facts in all 16 combinations. Expected: the prompt shows in one row only, where the Dock is not
    // set, the user has not ticked "Don't remind me", the bar is on screen, and no old-config question was shown this
    // launch. Why: every other row is a launch where the prompt must stay away.
    @Test("the prompt shows in one row only: Dock unset, not suppressed, bar on screen, no startup question")
    func promptShowsInOneRowOnly() {
        // Each row holds the four inputs as 1 (true) or 0 (false), in the order isSet, suppressed, barOnScreen,
        // startupAsked, and then the answer the prompt must give.
        let rows: [(inputs: String, prompts: Bool)] = [
            ("0000", false), ("0001", false), ("0010", true), ("0011", false),
            ("0100", false), ("0101", false), ("0110", false), ("0111", false),
            ("1000", false), ("1001", false), ("1010", false), ("1011", false),
            ("1100", false), ("1101", false), ("1110", false), ("1111", false)
        ]
        for row in rows {
            let bits = row.inputs.map { $0 == "1" }
            let prompts = DockSetup.shouldPrompt(
                isSet: bits[0], suppressed: bits[1], barOnScreen: bits[2], startupAsked: bits[3])
            #expect(prompts == row.prompts, "inputs \(row.inputs)")
        }
    }

    // Input: none. Expected: the defaults key that holds the "Don't remind me" choice is dockPromptSuppressed. Why:
    // the choice lives in user defaults, not in the config file, and other code finds it by this name.
    @Test("the suppression choice is stored under the dockPromptSuppressed defaults key")
    func suppressionKeyName() {
        #expect(DockSetup.suppressionKey == "dockPromptSuppressed")
    }

    // Input: the launch prompt's words. Expected: the exact sentences and button titles. Why: the wording is fixed,
    // so a changed word must change this test too.
    @Test("the launch prompt words are exact")
    func promptWordsAreExact() {
        #expect(DockWords.promptTitle == "Touchbara works best with the Dock hidden at the bottom.")
        #expect(
            DockWords.promptText
                == "Change your Dock settings now? The Dock will restart, so it blinks briefly. "
                + "You can undo this in System Settings > Desktop & Dock.")
        #expect(DockWords.dontRemindMe == "Don't remind me")
        #expect(DockWords.changeDock == "Change Dock")
        #expect(DockWords.notNow == "Not Now")
    }

    // Input: the failure alert's words. Expected: the exact title, text and button titles. Why: the text tells the
    // user the two settings to set by hand, so its wording is part of the fix.
    @Test("the failure alert words are exact")
    func failureWordsAreExact() {
        #expect(DockWords.failureTitle == "Touchbara could not change the Dock.")
        #expect(
            DockWords.failureText
                == "Turn on \"Automatically hide and show the Dock\" and set Position on screen to Bottom "
                + "in System Settings > Desktop & Dock.")
        #expect(DockWords.openDesktopSettings == "Open Desktop & Dock")
        #expect(DockWords.okButton == "OK")
    }

    // Input: the Settings row's words and its spinner label. Expected: the exact label and captions. Why: the row
    // says what the change does and that the Dock blinks, and VoiceOver reads the same words.
    @Test("the Settings row words are exact")
    func settingsRowWordsAreExact() {
        #expect(DockWords.rowLabel == "Dock")
        #expect(
            DockWords.notSetCaption
                == "Hides the Dock at the bottom of the screen. The Dock restarts, so it blinks briefly.")
        #expect(DockWords.doneCaption == "The Dock is hidden at the bottom.")
        #expect(DockWords.changingLabel == "Changing the Dock")
    }
}
