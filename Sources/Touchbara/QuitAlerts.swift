import AppKit
import TouchbaraSystem

/// The alerts a quit shows, and the answers they give back. This type builds an alert and reads the
/// response code of one it has run; it never runs an alert itself, so the caller keeps the choice of how
/// a question reaches the screen and this type holds only the words and the reading of an answer. Every
/// question is built by the shared builder with the shared words, so a quit and the Settings sheets say
/// the same thing about the same changes. Main thread only, like NSAlert.
enum QuitAlerts {
    /// The headline of the follow-up alert for a quit that did not happen: a save or an apply refused,
    /// the app is still running, and the reason says what went wrong.
    static let didNotQuitTitle = "Touchbara did not quit."

    /// The alert for `question`: the question of that holder in the words every question about changes
    /// uses, with the answer that puts the changes in place as its first button, "Save" for a bar and
    /// "Apply" for the appearance. Discard and Keep Editing come from the shared builder, so a quit asks
    /// with the same look as the sheets of the Settings window.
    static func makeQuestion(_ question: QuitQuestion) -> NSAlert {
        switch question {
        case .bar(let source):
            let alert = LeaveAlertBuilder.make(
                title: LeaveAlertWords.barTitle, body: barBody(source), firstButton: "Save"
            )
            return letsTheDelegateDecide(alert)
        case .appearance:
            let alert = LeaveAlertBuilder.make(
                title: LeaveAlertWords.appearanceTitle,
                body: LeaveAlertWords.appearanceBody,
                firstButton: "Apply"
            )
            return letsTheDelegateDecide(alert)
        }
    }

    /// The question about the apps list: the words of the list's question, with "Save" as the first button, which
    /// writes the held changes. Discard and Keep Editing come from the shared builder, like the other questions.
    static func makeAppChoicesQuestion() -> NSAlert {
        let alert = LeaveAlertBuilder.make(
            title: LeaveAlertWords.appChoicesTitle, body: LeaveAlertWords.appChoicesBody, firstButton: "Save"
        )
        return letsTheDelegateDecide(alert)
    }

    /// The alert of a quit that did not happen: informational, the headline `didNotQuitTitle`, `reason`
    /// as the line below it and one button, "OK". It asks nothing, since there is nothing left to
    /// decide: the quit is over without changes made, and the user only reads why and closes it. The
    /// first button is the default and answers Return, so a keyboard closes the alert without a mouse.
    static func makeDidNotQuit(reason: String) -> NSAlert {
        let alert = NSAlert()
        alert.alertStyle = .informational
        alert.messageText = didNotQuitTitle
        alert.informativeText = reason
        _ = alert.addButton(withTitle: "OK")
        return letsTheDelegateDecide(alert)
    }

    /// What the response of a question means. The first button puts the changes in place, the second
    /// throws them away, and `.abort`, which is an alert closed from outside, as a signal closes one, says
    /// nothing about the changes, so the quit gives up instead of saving or discarding. Every other
    /// code, Keep Editing and Esc included, stays in the app and changes nothing.
    static func answer(for response: NSApplication.ModalResponse) -> QuitAnswer {
        switch response {
        case .alertFirstButtonReturn:
            return .proceed
        case .alertSecondButtonReturn:
            return .discard
        case .abort:
            return .aborted
        default:
            return .keepEditing
        }
    }

    /// The line below the headline of a bar question: the words of the bar `source` gives, so one
    /// headline covers both bars and the body names the one that holds the changes.
    private static func barBody(_ source: QuitBarSource) -> String {
        switch source {
        case .editBar:
            return LeaveAlertWords.editBarBody
        case .functions:
            return LeaveAlertWords.functionsBody
        }
    }

    /// Gives back `alert` with its window free to let the app delegate answer a termination. AppKit never
    /// asks the app delegate about a quit while a modal alert whose window still carries the default
    /// `true` of `preventsApplicationTerminationWhenModal` is up, so a signal's terminate, or a logout
    /// request that arrives while a question is open, would be dropped without the quit code ever seeing it.
    /// With `false` the delegate is consulted and decides, which leaves a quit that is already asking in
    /// charge of how it ends. Reading `alert.window` builds the window that carries the flag.
    private static func letsTheDelegateDecide(_ alert: NSAlert) -> NSAlert {
        alert.window.preventsApplicationTerminationWhenModal = false
        return alert
    }
}
