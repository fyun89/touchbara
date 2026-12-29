import AppKit

/// What the user chose in the sheet that asks about changes the bar has not got yet: Save writes the draft, Discard
/// puts the draft back to the file, and Keep Editing stays where the user was and changes nothing.
enum FunctionsLeaveAnswer {
    /// Write the draft to the bar. The caller goes on only when the draft is clean afterwards.
    case save
    /// Put the draft back to what the config file holds. The caller goes on.
    case discard
    /// Stay on the tab; the draft is left exactly as it is.
    case keepEditing
}

/// The words of the questions about changes that have not reached the bar. The leave sheets and the quit
/// alerts say the same words about the same questions, so the words are written here once and every question
/// takes them from here, which keeps one place from drifting away from the wording of another.
enum LeaveAlertWords {
    /// The headline of the question about a bar's changes, whichever bar holds them.
    static let barTitle = "Save changes to the bar?"
    /// The line below the headline when the Functions tab holds the changes.
    static let functionsBody = "The Functions tab has changes that are not on the bar yet."
    /// The line below the headline when Edit Bar holds the changes.
    static let editBarBody = "Edit Bar has changes that are not saved."
    /// The headline of the question about a look that was changed but not applied.
    static let appearanceTitle = "Apply the appearance changes?"
    /// The line below the headline of the question about a look that was changed but not applied.
    static let appearanceBody = "Your changes to the look of the bar have not been applied."
    /// The headline of the question about the apps list, when the list holds changes that Save has not written.
    static let appChoicesTitle = "Save changes to the apps list?"
    /// The line below the headline of the apps list question. The wording is a proposal the user has not decided.
    static let appChoicesBody = "Your changes to the apps list have not been saved."
}

/// Builds the three-button question every change question uses, so the Functions sheet, the Appearance
/// sheet and the quit alerts all ask with the same look. Main thread only, like NSAlert.
enum LeaveAlertBuilder {
    /// An informational alert with `title` as the headline and `body` as the line below it, and three
    /// buttons in this order: `firstButton`, which is the alert's default button and so answers Return;
    /// "Discard", whose key equivalent is "" so only a click chooses it; and "Keep Editing", whose key
    /// equivalent is Esc, the key that stays where the user was.
    static func make(title: String, body: String, firstButton: String) -> NSAlert {
        let alert = NSAlert()
        alert.alertStyle = .informational
        alert.messageText = title
        alert.informativeText = body
        _ = alert.addButton(withTitle: firstButton)
        let discard = alert.addButton(withTitle: "Discard")
        discard.keyEquivalent = ""
        let keepEditing = alert.addButton(withTitle: "Keep Editing")
        keepEditing.keyEquivalent = "\u{1b}"
        return alert
    }
}

/// The sheet "Save changes to the bar?" that the Settings window shows before it leaves the Functions tab with
/// changes the bar has not got. It is one system alert on the window, so it follows light and
/// dark by itself: Save is the default button and answers Return, Discard has no key of its own, and Keep
/// Editing takes Esc. The words and the buttons
/// come from the shared builder, so this question looks like every other question about changes. The
/// caller writes, discards and closes, since this type holds no session and knows nothing of the
/// window's reason. Main thread only.
enum FunctionsLeaveSheet {
    /// Shows the sheet on `window` and calls `completion` once with the answer, on the main thread. The answer is
    /// only handed back: the sheet itself writes no file and drops no change.
    static func present(on window: NSWindow, completion: @escaping (FunctionsLeaveAnswer) -> Void) {
        let alert = makeAlert()
        alert.beginSheetModal(for: window) { response in
            completion(answer(for: response))
        }
    }

    /// The question as one alert, built by the shared builder with the shared words: the headline, the
    /// line below it, and the three buttons in the order they are asked. Save is the first button, so it
    /// stays the default button that answers Return; Discard and Keep Editing take their keys from it.
    private static func makeAlert() -> NSAlert {
        LeaveAlertBuilder.make(
            title: LeaveAlertWords.barTitle, body: LeaveAlertWords.functionsBody,
            firstButton: "Save"
        )
    }

    /// The answer of one response code of the sheet. Save is the first button and Discard the second, and every other
    /// code, the sheet's own cancel path included, is Keep Editing: the one answer that neither writes a file nor
    /// drops a change.
    private static func answer(for response: NSApplication.ModalResponse) -> FunctionsLeaveAnswer {
        switch response {
        case .alertFirstButtonReturn:
            return .save
        case .alertSecondButtonReturn:
            return .discard
        default:
            return .keepEditing
        }
    }
}
