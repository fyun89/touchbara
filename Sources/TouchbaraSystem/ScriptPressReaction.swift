/// What a press on a script button does to the bar: whether the bar redraws, and the status line to write, if any.
public struct ScriptPressEffect: Equatable, Sendable {
    public let redrawsBar: Bool
    public let problem: String?

    public init(redrawsBar: Bool, problem: String?) {
        self.redrawsBar = redrawsBar
        self.problem = problem
    }
}

/// The bar's reaction to each outcome of a script press. A busy press is silent. A press
/// that starts nothing redraws the bar, and writes a status line only when the bar does not already show the reason.
public enum ScriptPressReaction {
    /// The effect of `outcome` for the button titled `title`. The status line names that button, so it is said for the
    /// press that caused it.
    public static func effect(for outcome: ScriptPressOutcome, title: String) -> ScriptPressEffect {
        switch outcome {
        case .alreadyRunning:
            return ScriptPressEffect(redrawsBar: false, problem: nil)
        case .refused, .started, .openedInTerminal:
            return ScriptPressEffect(redrawsBar: true, problem: nil)
        case .unreadable:
            let problem = "\u{201C}\(title)\u{201D} could not be read, so it did not run."
            return ScriptPressEffect(redrawsBar: true, problem: problem)
        case .refusedWithoutShell:
            let problem = "\u{201C}\(title)\u{201D} needs a #! line at the top, so it did not run."
            return ScriptPressEffect(redrawsBar: true, problem: problem)
        }
    }

    /// The status line for a Terminal fallback whose file could not be opened, for the script titled
    /// `title`. Nothing ran, and the line says so, so a failed open never looks like a started run.
    public static func terminalFailure(title: String) -> String {
        "\u{201C}\(title)\u{201D} could not open in Terminal, so it did not run."
    }
}
