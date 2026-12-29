/// The mini screen's two opacity settings, in one place: the alpha of the map's ground and the alpha of the fill
/// of each window's outline. Both are fractions on `OpacityScale`'s steps, and both have the value the panel
/// is drawn with before the sliders exist as their default, so a user who has never moved a slider sees the
/// panel exactly as before. Pure.
public enum MiniScreenOpacity {
    /// The map ground's opacity a new install starts with: 0.85, the alpha the ground is drawn at today.
    public static let defaultMap: Double = 0.85

    /// The window fill's opacity a new install starts with: full opacity, as every outline fill is today.
    public static let defaultWindow: Double = 1

    /// The map ground's opacity to draw at: the stored value on the nearest allowed step of `OpacityScale`,
    /// or `defaultMap` when nothing is stored. A stored value that is not a number gives `defaultMap` too, so
    /// a broken reading never reaches the drawing.
    public static func map(stored: Double?) -> Double {
        stored.map { OpacityScale.stepped($0, fallback: defaultMap) } ?? defaultMap
    }

    /// The window fill's opacity to draw at: the stored value on the nearest allowed step of `OpacityScale`,
    /// or `defaultWindow` when nothing is stored. A stored value that is not a number gives `defaultWindow`
    /// too, so a broken reading never reaches the drawing.
    public static func window(stored: Double?) -> Double {
        stored.map { OpacityScale.stepped($0, fallback: defaultWindow) } ?? defaultWindow
    }
}
