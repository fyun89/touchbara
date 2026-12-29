import CoreGraphics

/// The edit popup at the bar's scale: where it goes beside the bar and how big it is on the screen, and the size its
/// view lays out at. The rules of the place are `EditPopupPlacement`. This adds the scale to them, so the app takes
/// the frame and the sizes from here and does no arithmetic of its own.
public enum EditPopupScale {
    /// The popup's design sizes in design points: the bar's natural height, the popup's own rows and the gap between
    /// the bar and the popup. The popup's natural height is the bar's height plus the rows.
    public struct Sizes: Equatable, Sendable {
        /// The bar's natural height in design points.
        public let barNaturalHeight: CGFloat
        /// The popup's own rows in design points, which the bar's height is added to for the natural height.
        public let chromeHeight: CGFloat
        /// The design gap between the bar and the popup, before the group tab strip.
        public let popupGap: CGFloat

        /// Creates the sizes from their parts.
        public init(barNaturalHeight: CGFloat, chromeHeight: CGFloat, popupGap: CGFloat) {
            self.barNaturalHeight = barNaturalHeight
            self.chromeHeight = chromeHeight
            self.popupGap = popupGap
        }
    }

    /// The popup's frame on the screen, whether it sits below the bar, and the sizes its view lays out at.
    public struct Layout: Equatable, Sendable {
        /// The popup's rectangle on the screen, in top-left global coordinates.
        public let frame: CGRect
        /// True when the popup sits below the bar, so the group tab strip hangs from the bar's bottom edge.
        public let isBelowBar: Bool
        /// The size the popup's view lays out at, in design points: the bar's width over the factor, and the
        /// popup's natural height over the factor.
        public let hostDesignSize: CGSize
        /// The design height of the bar's tile row, in design points: the bar's natural height over the factor.
        public let tileRowDesignHeight: CGFloat
    }

    /// The popup beside `row`, the bar's row in top-left global coordinates, on the bar's `display`. `stripShown` adds
    /// the group tab strip's height between the bar and the popup, and `sizes` gives the design sizes.
    public static func layout(
        row: CGRect, display: CGRect, sizes: Sizes, stripShown: Bool, scale: BarScale
    ) -> Layout {
        let naturalHeight = sizes.barNaturalHeight + sizes.chromeHeight
        let popupHeight = scale.realHeight(natural: naturalHeight)
        let stripHeight = stripShown ? GroupTabScale.stripHeight(scale: scale) : 0
        let position = EditPopupPlacement.position(
            barRow: row, display: display, popupHeight: popupHeight,
            gap: scale.realLength(design: sizes.popupGap), stripHeight: stripHeight)
        let frame = CGRect(x: row.minX, y: position.top, width: row.width, height: popupHeight)
        let hostSize = CGSize(
            width: scale.virtualWidth(real: row.width), height: scale.virtualHeight(natural: naturalHeight))
        return Layout(
            frame: frame, isBelowBar: position.isBelowBar, hostDesignSize: hostSize,
            tileRowDesignHeight: scale.virtualHeight(natural: sizes.barNaturalHeight))
    }
}
