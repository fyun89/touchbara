import Foundation
import Testing

@testable import TouchbaraCore

/// The words a state shows, the tooltip of a dimmed bar button and the note line of the sheet, come from one
/// home: `ScriptState.tooltip` and `ScriptState.note`, which both answer nil for the runnable state.
@Suite("Tooltips and notes of the script states")
struct ScriptStateCopyTests {
    /// Input: every state, read through its tooltip and its note. Expected: the words in the table below, and
    /// runnable with neither. Why: a dimmed button and the sheet say why a script does not run, in the same
    /// words everywhere.
    @Test("each state gives its own tooltip and its own note, and runnable gives neither")
    func tooltipAndNotePerState() {
        let words: [ScriptState: (tooltip: String?, note: String?)] = [
            .off: (
                tooltip: "Script buttons are off. Turn them on in Settings > Advanced.",
                note: "Script buttons are off."
            ),
            .invalidPath: (
                tooltip: "This script's path is not valid.",
                note: "This script's path is not valid. Choose the file again."
            ),
            .appleScript: (
                tooltip: "AppleScript files aren't supported.", note: "AppleScript files aren't supported."
            ),
            .missing: (
                tooltip: "Script not found.", note: "This script is not where it was. Choose it again."
            ),
            .notExecutable: (
                tooltip: "This script can't run.",
                note: "This file can't run. Make it executable or choose another."
            ),
            .tooLarge: (
                tooltip: "This script is too large to check.", note: "This script is too large to check."
            ),
            .notApproved: (tooltip: "Open this button in Settings and press OK to allow it.", note: nil),
            .changed: (
                tooltip: "This script changed. Open the button in Settings and press OK to run it.",
                note: "This script changed since you chose it. Press OK to run the new version."
            ),
            .runnable: (tooltip: nil, note: nil)
        ]
        #expect(words.count == ScriptState.allCases.count, "every state needs its words")
        for state in ScriptState.allCases {
            let expected = words[state]
            #expect(state.tooltip == expected?.tooltip, "the tooltip of \(state)")
            #expect(state.note == expected?.note, "the note of \(state)")
        }
    }
}
