import CoreGraphics

/// The group picker at the bar's scale: whether its names fit the bar, and where it goes on the screen and how big
/// it is there. The picker is designed in bar points and drawn at the bar's scale, as the bar is. The bar's width in
/// design points is its real width over the factor: 1512 on a narrower display, and the display's own width at full
/// size.
public enum GroupPickerScale {
    /// The picker's frame on the screen and the size its host lays out at.
    public struct Layout: Equatable, Sendable {
        /// The picker's rectangle on the screen, in top-left global coordinates.
        public let frame: CGRect
        /// The size the picker's row lays out at, in design points: its width, and its height over the factor.
        public let hostDesignSize: CGSize
    }

    /// Whether the picker's names fit: the row with names, `designRowWidth` design points wide, is no wider than
    /// the bar, which is `displayWidth` on the screen over the factor.
    public static func namesFit(designRowWidth: CGFloat, displayWidth: CGFloat, scale: BarScale) -> Bool {
        designRowWidth <= scale.virtualWidth(real: displayWidth)
    }

    /// The picker's frame beside `anchor`, the switch button, and the size its host lays out at. `designSize` is the
    /// picker's size in design points and `designGap` the space between it and the button, also in design points.
    /// The size and the gap are scaled to the screen; the height rounds to whole points, as the bar's does.
    public static func layout(
        designSize: CGSize, anchor: CGRect, display: CGRect, designGap: CGFloat, scale: BarScale
    ) -> Layout {
        let screenSize = CGSize(
            width: scale.realLength(design: designSize.width),
            height: scale.realHeight(natural: designSize.height))
        let frame = BarGroupPickerPlacement.frame(
            size: screenSize, anchor: anchor, display: display, gap: scale.realLength(design: designGap))
        let hostHeight = scale.virtualHeight(natural: designSize.height)
        return Layout(frame: frame, hostDesignSize: CGSize(width: designSize.width, height: hostHeight))
    }
}
