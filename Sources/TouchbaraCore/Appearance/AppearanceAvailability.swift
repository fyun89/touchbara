/// Whether the Appearance controls can be used at all. With a config file the app cannot read, every
/// Appearance control is disabled and the menu's "Config: <reason>" line is the only signal, so
/// the tab asks this instead of testing the config itself.
public struct AppearanceAvailability: Equatable, Sendable {
    /// True when every Appearance control can be used, which is only when there is no config problem.
    public let controlsEnabled: Bool
    /// The plain line to show, or nil when there is nothing to say.
    public let line: String?

    /// The availability of the Appearance controls for the state of the config file: `fileProblem` is the
    /// reason the config cannot be used, or nil when it can.
    ///
    /// An empty `fileProblem` is still a problem: it disables the controls and keeps the prefix, because
    /// empty text is not read as no problem at all.
    public init(fileProblem: String?) {
        guard let problem = fileProblem else {
            controlsEnabled = true
            line = nil
            return
        }
        controlsEnabled = false
        line = Self.problemPrefix + problem
    }

    /// The opening of the menu line that names a config problem, the same words the menu shows.
    private static let problemPrefix = "Config: "
}
