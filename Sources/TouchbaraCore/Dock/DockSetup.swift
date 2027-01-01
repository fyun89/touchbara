/// The Dock setup decisions: whether the Dock is set for the bar, and whether the launch prompt shows.
public enum DockSetup {
    /// The user defaults key that holds the "Don't remind me" choice. The choice lives in user defaults, not in the
    /// config file.
    public static let suppressionKey = "dockPromptSuppressed"

    /// True when the Dock is on the bottom edge and hidden: the state the bar works best in.
    public static func isSet(edge: DockEdge, autohide: Bool) -> Bool {
        edge == .bottom && autohide
    }

    /// True when the launch prompt should show: the Dock is not set, the user has not chosen "Don't remind me", the
    /// bar is on screen, and no old-config question was shown this launch, so the two prompts never stack.
    public static func shouldPrompt(
        isSet: Bool, suppressed: Bool, barOnScreen: Bool, startupAsked: Bool
    ) -> Bool {
        !isSet && !suppressed && barOnScreen && !startupAsked
    }
}
