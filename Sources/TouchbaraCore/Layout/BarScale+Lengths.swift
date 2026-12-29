import CoreGraphics

/// The screen length of a design length, such as a padding, a gap or a corner radius. A length is not rounded.
/// It is the design length times the factor, so 6 points at 0.85 is 5.1. A height rounds to whole points instead,
/// as `BarScale.realHeight` does.
extension BarScale {
    /// The screen length of a design length at `factor`, which is the design length times the factor.
    public static func realLength(design: CGFloat, factor: CGFloat) -> CGFloat {
        design * factor
    }

    /// The screen length of a design length at this scale, which is the design length times `factor`.
    public func realLength(design: CGFloat) -> CGFloat {
        Self.realLength(design: design, factor: factor)
    }
}
