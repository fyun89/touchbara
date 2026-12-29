import CoreGraphics

/// The mini screen's six saved settings: whether it is on, whether its panel is shown, the side it sits on, the
/// map's width in points, the opacity of the map's ground and the opacity of the fill of each outline.
public struct MiniScreenPreferences: Equatable, Sendable {
    /// The width a new install starts with, in points.
    public static let defaultWidth: CGFloat = 260

    /// Whether the mini screen is on. It is on until the user turns it off.
    public var isEnabled: Bool
    /// Whether the panel is shown. A hidden panel leaves the notch in its place. It is shown until the user hides it.
    public var isShown: Bool
    /// The screen edge the mini screen sits on.
    public var side: MiniScreenSide
    /// The map's width in points, as saved. The layout holds it to the limits when it places the panel.
    public var width: CGFloat
    /// The opacity of the map's ground, as saved: a fraction on the steps of `OpacityScale`. The map is drawn
    /// at it.
    public var mapOpacity: Double
    /// The opacity of the fill of each window's outline, as saved. The fill is drawn at it, and the lines,
    /// the icons and the names stay solid whatever it holds.
    public var windowOpacity: Double

    public init(
        isEnabled: Bool = true,
        side: MiniScreenSide = .right,
        width: CGFloat = MiniScreenPreferences.defaultWidth,
        isShown: Bool = true,
        mapOpacity: Double = MiniScreenOpacity.defaultMap,
        windowOpacity: Double = MiniScreenOpacity.defaultWindow
    ) {
        self.isEnabled = isEnabled
        self.side = side
        self.width = width
        self.isShown = isShown
        self.mapOpacity = mapOpacity
        self.windowOpacity = windowOpacity
    }

    /// The preferences read from stored values. A value that is not stored takes its default. Side text that
    /// is not a side reads as the default side, Right. Each opacity is read through `MiniScreenOpacity`, so a
    /// hand-edited fraction reads as the nearest step instead of one the sliders never offer.
    public static func decoded(
        storedEnabled: Bool?, storedSide: String?, storedWidth: Double?, storedShown: Bool? = nil,
        storedMapOpacity: Double? = nil, storedWindowOpacity: Double? = nil
    ) -> MiniScreenPreferences {
        let defaults = MiniScreenPreferences()
        return MiniScreenPreferences(
            isEnabled: storedEnabled ?? defaults.isEnabled,
            side: storedSide.flatMap(MiniScreenSide.init(rawValue:)) ?? defaults.side,
            width: storedWidth.map { CGFloat($0) } ?? defaults.width,
            isShown: storedShown ?? defaults.isShown,
            mapOpacity: MiniScreenOpacity.map(stored: storedMapOpacity),
            windowOpacity: MiniScreenOpacity.window(stored: storedWindowOpacity))
    }
}

/// Loads and saves the mini screen preferences. The app's store keeps them in the user defaults.
public protocol MiniScreenPreferenceStore: AnyObject {
    /// The saved preferences, with the defaults for anything that is not saved.
    func load() -> MiniScreenPreferences
    /// Saves `preferences`, replacing the saved values.
    func save(_ preferences: MiniScreenPreferences)
}
