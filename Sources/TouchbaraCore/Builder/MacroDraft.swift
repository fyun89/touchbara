import Foundation

/// The Type Text and Run Steps entries of a button draft: the text with its Return flag, the Works in list and the
/// steps. Both entries stay while the sheet lives, so a change of kind keeps what was typed.
public struct MacroDraft: Equatable, Sendable {
    /// The text a Type Text button types, as typed.
    public var text = ""
    /// True when Return is pressed after the text.
    public var pressReturn = false
    /// The apps the button works in, in the order they were chosen. Empty means any app.
    public var worksIn: [String] = []
    /// The steps of a Run Steps button, in order.
    public var steps: [StepDraft] = []

    /// The Type Text action, or nil while the text cannot be typed.
    public var typeTextAction: BarAction? {
        BarAction.typeTextProblem(text) == nil ? .typeText(text, pressReturn: pressReturn) : nil
    }

    /// The Run Steps action, or nil while a step is missing its entry or the steps cannot run.
    public var stepsAction: BarAction? {
        let made = steps.compactMap(\.step)
        guard made.count == steps.count, MacroRule.stepsProblem(made) == nil else { return nil }
        return .steps(made)
    }

    /// The note of the Type Text entry: why the text cannot be typed, or nil while the text is empty.
    public var typeNote: String? {
        text.isEmpty ? nil : BarAction.typeTextProblem(text)
    }

    /// The note of the Run Steps entry: the first step's note, named by its number, else the reason the steps as a
    /// whole cannot run. Nil while there are no steps, and while a step still misses its entry.
    public var stepsNote: String? {
        guard !steps.isEmpty else { return nil }
        for (index, step) in steps.enumerated() {
            if let note = step.note {
                return MacroWords.stepNote(number: index + 1, note: note)
            }
        }
        let made = steps.compactMap(\.step)
        guard made.count == steps.count else { return nil }
        return MacroRule.stepsProblem(made)
    }

    /// The title a Type Text button takes until the user types one: the first characters of the text, trimmed.
    public var typeFillInTitle: String {
        String(text.prefix(MacroWords.fillInCut)).trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// The title a Run Steps button takes until the user types one: the first step's summary without its verb,
    /// cut at `MacroWords.fillInCut` characters. Empty while there are no steps.
    public var stepsFillInTitle: String {
        guard let first = steps.first else { return "" }
        let object = first.summary.drop { $0 != " " }.trimmingCharacters(in: .whitespaces)
        return String(object.prefix(MacroWords.fillInCut))
    }
}
