import AppKit
import TouchbaraCore

/// The two ways of writing one colour: the config file holds an `HexColor`, three sRGB bytes, and an
/// `NSColorWell` holds an `NSColor`. Both turns live here and nowhere else, so no control reads or writes a
/// channel of its own. sRGB only, since that is the space of `HexColor`: a colour that has no sRGB reading
/// has no place in the config file and gives nil back.
extension NSColor {
    /// The colour of `colour`: its three sRGB channels as fractions of 255 and full opacity. The alpha is
    /// always 1, since the tab has the opacity slider as its one control for opacity and the colour
    /// panel is asked to leave its own opacity out.
    convenience init(hexColor: HexColor) {
        self.init(
            srgbRed: Self.channel(hexColor.red), green: Self.channel(hexColor.green),
            blue: Self.channel(hexColor.blue), alpha: 1)
    }

    /// The config colour of this colour, or nil when it has no sRGB reading, which a colour in a space that
    /// cannot be converted has. The channels are rounded to bytes and kept inside 0 to 255, so a channel that
    /// is a hair over one whole does not become 256, which would trap.
    var hexColor: HexColor? {
        guard let srgb = usingColorSpace(.sRGB) else { return nil }
        return HexColor(
            red: Self.byte(srgb.redComponent), green: Self.byte(srgb.greenComponent),
            blue: Self.byte(srgb.blueComponent))
    }

    /// One channel of a config colour as the fraction of 255 an `NSColor` channel holds.
    private static func channel(_ value: UInt8) -> CGFloat {
        CGFloat(value) / 255
    }

    /// One channel of an `NSColor` as the byte the config file holds: rounded to a whole number and clamped
    /// to the byte, since a fraction outside 0 to 1 has no byte and would trap on the way to one.
    private static func byte(_ value: CGFloat) -> UInt8 {
        UInt8(min(max((value * 255).rounded(), 0), 255))
    }
}
