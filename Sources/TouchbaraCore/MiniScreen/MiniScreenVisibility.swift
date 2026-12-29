/// What the mini screen shows on the bar's display: the panel, the notch, or nothing.
public enum MiniScreenVisibility: Equatable, Sendable {
    /// The panel, shown above the bar.
    case panel
    /// The notch, shown at the screen edge while the user has the panel hidden.
    case notch
    /// Nothing: the mini screen is turned off, or the bar is hidden.
    case nothing

    /// The visibility from the three inputs. A mini screen that is turned off, or a bar that is hidden (full screen, lid
    /// closed, mirrored), shows nothing. Otherwise the user's shown or hidden choice picks the panel or the notch.
    public static func resolve(isEnabled: Bool, isShown: Bool, isBarHidden: Bool) -> MiniScreenVisibility {
        guard isEnabled, !isBarHidden else { return .nothing }
        return isShown ? .panel : .notch
    }
}
