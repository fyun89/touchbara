/// What the pin button shows and says: whether the view on screen is the main view the bar returns to for the app in
/// front, whether the pin is enabled or greyed, the tooltip, and the words VoiceOver reads. Pure data, like
/// `GroupSwitchLook`: the app draws the button from these values and measures no text of its own.
public struct PinLook: Equatable, Sendable {
    /// True when the view on screen is the main view, which is what makes the pin button on.
    public let isOn: Bool
    /// False when no app is known, or when the view may not be pinned for the app in front. A disabled pin does
    /// nothing when it is pressed, and the app draws it dimmed.
    public let isEnabled: Bool
    /// True when the pin is greyed because the view on screen may not be pinned for the app in front, such as a copy
    /// of another app. The tooltip then gives the reason. A pin with no app known is disabled but not greyed.
    public let isGreyed: Bool
    /// The tooltip. With an app: the view on screen and the words for its pin, with the app's name, or the reason the
    /// pin is greyed. With no app: where the Default Group is set, since the pin cannot act without an app.
    public let tooltip: String
    /// The name VoiceOver reads for the button. Always "Pin", since the button pins the view on screen.
    public let accessibilityLabel: String
    /// The state VoiceOver reads for the button: "on" when the view on screen is the main view, and "off" otherwise.
    public let accessibilityValue: String

    /// The tooltip of a disabled pin, which says where the Default Group is set.
    private static let noAppTooltip = "Set the Default Group in Settings > General."

    /// Collects the words of the pin button for `viewName`, the view on screen, `isOn`, which is true when that view is
    /// the main view, and `appName`, the name of the app in front that the pin is for, or nil when no app is known.
    ///
    /// - Parameters:
    ///   - viewName: the name of the view on screen, as the pin's words give it.
    ///   - isOn: true when that view is the main view the bar returns to for the app.
    ///   - appName: the name of the app the pin is for, or nil when no app is known, which disables the pin.
    ///   - isPlural: true when `viewName` is plural, such as "Chrome buttons", so the on words say "are" and not "is".
    ///   - restriction: the words that say why the view may not be pinned for the app, such as "Used only with
    ///     Chrome", or nil when it may. With an app in front they grey the pin and give its tooltip.
    public init(
        viewName: String, isOn: Bool, appName: String? = nil, isPlural: Bool = false,
        restriction: String? = nil
    ) {
        self.isOn = isOn
        accessibilityLabel = "Pin"
        accessibilityValue = isOn ? "on" : "off"
        guard let appName else {
            isEnabled = false
            isGreyed = false
            tooltip = Self.noAppTooltip
            return
        }
        if let restriction {
            isEnabled = false
            isGreyed = true
            tooltip = restriction
            return
        }
        isEnabled = true
        isGreyed = false
        let verb = isPlural ? "are" : "is"
        tooltip = isOn ? "\(viewName) \(verb) pinned for \(appName)" : "Pin \(viewName) for \(appName)"
    }
}
