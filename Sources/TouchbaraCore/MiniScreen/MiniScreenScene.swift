import CoreGraphics

/// What the mini screen shows at one moment, in top-left global points: whether the panel, the notch or nothing
/// is visible, the side, the panel's frame (parked just off the display's edge unless the panel is the
/// visible one), the notch's frames when the notch is visible, the projection of the map on the display, and
/// the two opacities the settings give: the alpha of the map's ground and the alpha of the fill of each
/// window's outline. The view draws the panel from the scene, so it reads the settings in every case,
/// whether the panel, the notch or nothing is visible.
public struct MiniScreenScene: Equatable, Sendable {
    public let visibility: MiniScreenVisibility
    public let side: MiniScreenSide
    public let panelFrame: CGRect?
    public let notchFrames: MiniScreenNotchFrames?
    public let projection: MiniScreenProjection?
    /// The alpha the map's ground is drawn at, from the map opacity setting.
    public let mapOpacity: Double
    /// The alpha the fill of each window's outline is drawn at, from the window opacity setting.
    public let windowOpacity: Double

    public init(
        visibility: MiniScreenVisibility, side: MiniScreenSide, panelFrame: CGRect?,
        notchFrames: MiniScreenNotchFrames?,
        projection: MiniScreenProjection?,
        mapOpacity: Double = MiniScreenOpacity.defaultMap,
        windowOpacity: Double = MiniScreenOpacity.defaultWindow
    ) {
        self.visibility = visibility
        self.side = side
        self.panelFrame = panelFrame
        self.notchFrames = notchFrames
        self.projection = projection
        self.mapOpacity = mapOpacity
        self.windowOpacity = windowOpacity
    }

    /// The scene for `preferences` on `bar`, with the panel `gap` points above the bar's row. With no bar, or
    /// with a display that cannot carry a map, nothing is shown and nothing is laid out, and the two
    /// opacities are carried all the same. The width is clamped to the limits of the display first.
    public static func make(preferences: MiniScreenPreferences, bar: MiniScreenBar?, gap: CGFloat)
        -> MiniScreenScene
    {
        let nothing = MiniScreenScene(
            visibility: .nothing, side: preferences.side, panelFrame: nil, notchFrames: nil, projection: nil,
            mapOpacity: preferences.mapOpacity, windowOpacity: preferences.windowOpacity)
        guard let bar else { return nothing }
        let width = MiniScreenSizing.clampedWidth(preferences.width, displayWidth: bar.display.width)
        guard let projection = MiniScreenProjection(display: bar.display, mapWidth: width) else {
            return nothing
        }
        let shown = MiniScreenLayout.panelFrame(
            side: preferences.side, display: bar.display, barRow: bar.row, gap: gap, mapWidth: width)
        let parked = MiniScreenLayout.hiddenFrame(side: preferences.side, panel: shown, display: bar.display)
        let visibility = MiniScreenVisibility.resolve(
            isEnabled: preferences.isEnabled, isShown: preferences.isShown, isBarHidden: false)
        let notch =
            visibility == .notch
            ? MiniScreenLayout.notch(side: preferences.side, display: bar.display, barRow: bar.row, gap: gap)
            : nil
        return MiniScreenScene(
            visibility: visibility, side: preferences.side,
            panelFrame: visibility == .panel ? shown : parked, notchFrames: notch, projection: projection,
            mapOpacity: preferences.mapOpacity, windowOpacity: preferences.windowOpacity)
    }
}
