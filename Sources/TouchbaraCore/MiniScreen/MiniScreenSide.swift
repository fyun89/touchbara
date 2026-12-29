/// The screen edge the mini screen sits on. The raw text is what the preferences store, and it is the name the Settings
/// pop-up shows.
public enum MiniScreenSide: String, Equatable, Sendable {
    /// The panel sits at the right edge, with its strip on the left of the map.
    case right = "Right"
    /// The panel sits at the left edge, with its strip on the right of the map.
    case left = "Left"
}
