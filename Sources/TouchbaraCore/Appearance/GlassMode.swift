/// Which look the glass part of the bar shows: real Liquid Glass, a flat translucent tinted fill when the
/// glass effect is not available, or the classic bar. Pure, so the app has one answer to draw from and logs
/// its one line about the fallback instead of deciding twice.
public enum GlassMode: Equatable, Sendable {
    /// Liquid Glass, with the tint the user picked.
    case glass
    /// The glass effect is not available, so the bar shows a translucent tinted fill instead. The app logs
    /// one line about the fallback.
    case flatTint
    /// The classic bar: a solid colour at its opacity.
    case classic

    /// The look for a bar of `style`, given whether the glass tint selector can be offered on this system.
    ///
    /// A classic bar is `.classic` whatever the selector does, because the selector is about glass. A glass
    /// bar shows `.glass` when the selector is available and `.flatTint` when it is not.
    public static func resolve(style: Appearance.Style, selectorAvailable: Bool) -> GlassMode {
        switch style {
        case .classic:
            return .classic
        case .glass:
            return selectorAvailable ? .glass : .flatTint
        }
    }
}
