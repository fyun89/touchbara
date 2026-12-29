import Foundation

/// The words of the macro buttons, in one home: the cut lengths of a typed text, the step summaries and notes, the
/// detail and tooltip a button shows, the counts and captions of the sheet, and the sentences of the bar. The Functions
/// rows, the sheet and the bar read the same words, so each sentence is written here once.
public enum MacroWords {
    /// The most characters of a typed text in a fill-in title and in a step summary.
    public static let fillInCut = 24
    /// The most characters of a typed text in a Functions row.
    public static let detailCut = 30
    /// The most characters of a typed text in a bar tooltip.
    public static let tooltipTextCut = 60
    /// The most characters of the step list in a Run Steps tooltip.
    public static let tooltipStepsCut = 80

    /// The text cut to `limit` characters, with an ellipsis only when characters are removed.
    public static func cut(_ text: String, to limit: Int) -> String {
        text.count > limit ? String(text.prefix(limit)) + "…" : text
    }

    /// A count with a comma before each group of three digits, so 2000 reads "2,000" whatever the locale of the Mac.
    public static func characterCount(_ count: Int) -> String {
        let digits = String(count)
        var grouped = ""
        for (index, digit) in digits.enumerated() {
            if index > 0, (digits.count - index) % 3 == 0 {
                grouped.append(",")
            }
            grouped.append(digit)
        }
        return grouped
    }

    /// The words that name one step in the steps list: "Press ⇧⌘P", "Type “Run tests”", "Open Safari", "Open
    /// github.com" or "Wait 0.3 s". A typed text is cut to `fillInCut` characters.
    public static func stepSummary(_ step: MacroStep) -> String {
        switch step {
        case .keystroke(let keyCode, let modifiers):
            return "Press " + ShortcutText.text(keyCode: keyCode, modifiers: modifiers)
        case .typeText(let text):
            return "Type “" + cut(text, to: fillInCut) + "”"
        case .openURL(let url):
            return openSummary(url)
        case .wait(let milliseconds):
            return "Wait " + String(format: "%.1f s", Double(milliseconds) / 1_000)
        }
    }

    /// "Open" and the app's name for an app bundle, or "Open" and the host for a web address.
    private static func openSummary(_ url: URL) -> String {
        MacroRule.opensAnApp(url) ? "Open " + ButtonNames.app(url) : "Open " + ButtonNames.website(url)
    }

    /// The note of a step, named by its place in the list: "Step 2: " and the note.
    public static func stepNote(number: Int, note: String) -> String {
        "Step \(number): \(note)"
    }

    /// The Functions row detail of a Type Text button: "Types “<first 30 characters>…”".
    public static func typedDetail(_ text: String) -> String {
        "Types “" + cut(text, to: detailCut) + "”"
    }

    /// The Functions row detail of a Run Steps button: "Runs 1 step" or "Runs 4 steps".
    public static func stepsDetail(count: Int) -> String {
        "Runs \(count) " + (count == 1 ? "step" : "steps")
    }

    /// The tooltip of a Type Text button: "Types “<first 60 characters>…”", with " and presses Return" when Return
    /// is set.
    public static func typedTooltip(_ text: String, pressReturn: Bool) -> String {
        let typed = "Types “" + cut(text, to: tooltipTextCut) + "”"
        return pressReturn ? typed + " and presses Return" : typed
    }

    /// The tooltip of a Run Steps button: "Runs 2 steps: " and the step summaries, cut at `tooltipStepsCut` characters.
    public static func stepsTooltip(_ steps: [MacroStep]) -> String {
        let list = steps.map(stepSummary).joined(separator: ", ")
        return stepsDetail(count: steps.count) + ": " + cut(list, to: tooltipStepsCut)
    }

    /// The count of a typed text against its limit: "86 of 2,000".
    public static func typedCount(_ count: Int) -> String {
        "\(count) of " + characterCount(BarAction.typeTextLimit)
    }

    /// The count of steps against the most a Run Steps button holds: "4 of 20".
    public static func stepCount(_ count: Int) -> String {
        "\(count) of \(MacroRule.stepCountRange.upperBound)"
    }

    /// The note when a typed text is longer than the limit. The limit comes from `BarAction.typeTextLimit`.
    public static let typedLimitNote =
        "The text holds at most " + characterCount(BarAction.typeTextLimit) + " characters."

    /// The note when a typed text holds a character that cannot be typed.
    public static let untypableNote = "The text holds a character that can't be typed."

    /// The caption under a Type Text entry in the sheet.
    public static let typedCaption = "Typed into the app in front, as if you typed it."
    /// The caption under a text kept as plain text in the config file.
    public static let plainTextCaption = "Saved as plain text in config.json. Don't save passwords."
    /// The caption under the steps of a Run Steps button.
    public static let stepsCaption = "Runs the steps in order in the app in front."
    /// The caption that says when a run stops.
    public static let stopsCaption = "Stops if another app comes to the front."
    /// The one row of a Run Steps list that has no steps yet.
    public static let noStepsLine = "Add a step with +."

    /// The tooltip of a press that would type into Touchbara itself.
    public static let touchbaraInFront = "Not typed: Touchbara is in front."
    /// The tooltip of a press that would type into a password field, or while Secure Keyboard Entry is on.
    public static let secureInputRefusal = "Not typed: a password field or Secure Keyboard Entry is on."
    /// The tooltip of a press when the app in front cannot be named, so typing into it cannot be checked.
    public static let unknownAppRefusal = "Not typed: the app in front can't be named."
    /// The tooltip of a press that finds another macro running.
    public static let anotherMacroRunning = "Another macro is running."
    /// The refusal of a Run Steps button that is performed from anywhere but the bar.
    public static let runsOnlyFromBar = "Macros run only from the bar"
    /// The tooltip of a macro that the user has not yet approved in Settings.
    public static let notApproved = "Open this button in Settings and press OK to allow it."

    /// "Works only in Safari, Chrome." for the names of the apps a button works in, in the order they were chosen.
    public static func worksOnly(in names: [String]) -> String {
        "Works only in " + names.joined(separator: ", ") + "."
    }

    /// The accessible value of a run in progress: "Running, step 2 of 4".
    public static func running(step: Int, of total: Int) -> String {
        "Running, step \(step) of \(total)"
    }

    /// The status line of a run that stopped because another app came to the front.
    public static func stoppedByApp(title: String) -> String {
        "“\(title)” stopped: another app came to the front."
    }

    /// The status line of a run that stopped because a password field became active.
    public static func stoppedByPasswordField(title: String) -> String {
        "“\(title)” stopped: a password field is active."
    }

    /// The status line of a run whose Open App step waited for an app that did not open.
    public static func stoppedAppDidNotOpen(title: String, app: String) -> String {
        "“\(title)” stopped: \(app) did not open."
    }

    /// The status line of a run that the user stopped by pressing the button again.
    public static func stoppedByPress(title: String) -> String {
        "“\(title)” stopped."
    }
}
