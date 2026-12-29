/// What the Appearance tab does with the answer of `ConfigOwner.update` after Apply: whether the bar takes
/// the new look, and the one plain line to show under the buttons. A line is nil when there is nothing to
/// say, and no line holds an em-dash, because the lines are plain sentences of the app.
public struct AppearanceApplyReport: Equatable, Sendable {
    /// Whether the bar takes the new look. False only when the change was refused.
    public let looksApplied: Bool
    /// The line under the buttons, or nil when there is nothing to say.
    public let line: String?

    /// The report of what Apply did, read from the answer of `ConfigOwner.update`.
    ///
    /// A written or an unchanged change reaches the bar and says nothing. A change held in memory reaches the
    /// bar too, because the owner keeps it and a later successful save writes it, and the line says that the
    /// file was not changed. A refused change does not reach the bar, and its line is the plain reason.
    public init(outcome: ConfigUpdateOutcome) {
        switch outcome {
        case .written, .unchanged:
            looksApplied = true
            line = nil
        case .heldInMemory(let reason):
            looksApplied = true
            line = ConfigHoldWords.heldLine(reason, subject: Self.subject, ending: Self.heldEnding)
        case .refused(let message):
            looksApplied = false
            line = ConfigHoldWords.couldNotSave(subject: Self.subject, message: message)
        }
    }

    /// What the tab changes, as the words of its lines name it.
    private static let subject = "the appearance"
    /// The ending of the line of a held change: the look is used until the app quits.
    private static let heldEnding = "The new look is used until you quit."
}
