/// The words of the Dock setup: the launch prompt, its failure alert, and the Settings row.
/// Each value is the exact text the user reads, so a change of wording happens here and nowhere else.
public enum DockWords {
    /// The launch prompt's title.
    public static let promptTitle = "Touchbara works best with the Dock hidden at the bottom."

    /// The launch prompt's text.
    public static let promptText =
        "Change your Dock settings now? The Dock will restart, so it blinks briefly. "
        + "You can undo this in System Settings > Desktop & Dock."

    /// The launch prompt's checkbox, which stops the prompt from showing again.
    public static let dontRemindMe = "Don't remind me"

    /// The button that makes the change, in the launch prompt and in Settings.
    public static let changeDock = "Change Dock"

    /// The launch prompt's button that changes nothing.
    public static let notNow = "Not Now"

    /// The failure alert's title.
    public static let failureTitle = "Touchbara could not change the Dock."

    /// The failure alert's text: the two settings to set by hand.
    public static let failureText =
        "Turn on \"Automatically hide and show the Dock\" and set Position on screen to Bottom "
        + "in System Settings > Desktop & Dock."

    /// The failure alert's button that opens Desktop & Dock settings.
    public static let openDesktopSettings = "Open Desktop & Dock"

    /// The failure alert's button that closes it.
    public static let okButton = "OK"

    /// The Settings row's label, in the names column.
    public static let rowLabel = "Dock"

    /// The Settings caption while the Dock is not set.
    public static let notSetCaption =
        "Hides the Dock at the bottom of the screen. The Dock restarts, so it blinks briefly."

    /// The Settings caption once the Dock is hidden at the bottom.
    public static let doneCaption = "The Dock is hidden at the bottom."

    /// The accessibility label of the spinner while the Dock changes.
    public static let changingLabel = "Changing the Dock"
}
