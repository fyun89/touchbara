import CoreGraphics

/// How much the bar is drawn smaller than its design size, so that it fits a narrow display. The bar is designed
/// for a display 1512 points wide. A display that wide or wider draws the bar at full size, and a narrower one draws
/// it at its width's share of that: the factor is the display's width over 1512, capped at 1. Every size of the bar
/// is drawn at this factor, so the bar shows the same buttons at every width and only its size changes.
///
/// Two kinds of size are kept apart. A real size is the one on the screen, in points. A virtual size is the design
/// size the bar lays out at: the real size over the factor. The layout works in virtual sizes and the screen shows
/// real ones, so the bar's x and y scale alike. Pure: the caller reads the display and passes its width.
public struct BarScale: Equatable, Sendable {
    /// The display width, in points, that the bar is designed for: the built-in panel of a 14 inch MacBook Pro.
    public static let designWidth: CGFloat = 1512

    /// The bar at full size: what a display `designWidth` points wide or wider draws.
    public static let full = BarScale(factor: 1)

    /// The factor, above 0 and at most 1: one design point is `factor` points on the screen.
    public let factor: CGFloat

    /// TEMP-SCALE: the two test values the temporary setting may force. Any other value is ignored.
    private static let testFactors: [CGFloat] = [0.75, 0.85]

    private init(factor: CGFloat) {
        self.factor = factor
    }

    /// The scale for a display `displayWidth` points wide. With no bar display (nil) or a width that is not
    /// positive, the scale is `last`, so the bar keeps its size while the lid is closed. TEMP-SCALE: a `testValue`
    /// that is one of `testFactors` caps the scale, and any other value is ignored.
    public static func choose(
        displayWidth: CGFloat?, testValue: Double?, keeping last: BarScale
    ) -> BarScale {
        guard let displayWidth, displayWidth > 0 else { return last }
        var factor = min(1, displayWidth / designWidth)
        if let forced = forcedFactor(testValue) {
            factor = min(factor, forced)
        }
        return BarScale(factor: factor)
    }

    /// The real height of a bar, or of the edit popup, whose design height is `natural` points. At full
    /// size it is `natural` as configured, so a fractional height is kept. A narrower display draws it
    /// at `natural` times the factor, rounded to whole points.
    public func realHeight(natural: CGFloat) -> CGFloat {
        factor == 1 ? natural : (natural * factor).rounded()
    }

    /// The design height the layout uses for a bar or popup of `natural` points. It is the real height over the
    /// factor, so the real height is this height times the factor on both axes.
    public func virtualHeight(natural: CGFloat) -> CGFloat {
        realHeight(natural: natural) / factor
    }

    /// The design width the layout uses for a bar `real` points wide on the screen: the real width over the factor.
    public func virtualWidth(real: CGFloat) -> CGFloat {
        real / factor
    }

    /// TEMP-SCALE: the factor a test value forces, when it is one of `testFactors` within a float's rounding (a value
    /// that `defaults write -float` stores reads back as 0.8500000238, not 0.85), or nil when it is none of them.
    private static func forcedFactor(_ testValue: Double?) -> CGFloat? {
        guard let testValue else { return nil }
        return testFactors.first { abs(CGFloat(testValue) - $0) < 0.001 }
    }
}
