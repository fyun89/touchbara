import Foundation

/// An sRGB colour, written `#RRGGBB` in the config file. Its printed form is uppercase.
public struct HexColor: Equatable, Sendable {
    public let red: UInt8
    public let green: UInt8
    public let blue: UInt8

    public init(red: UInt8, green: UInt8, blue: UInt8) {
        self.red = red
        self.green = green
        self.blue = blue
    }

    /// Reads exactly `#` and six hexadecimal digits, in either case. Nil for any other text.
    public init?(hex text: String) {
        let bytes = Array(text.utf8)
        guard bytes.count == 7, bytes[0] == UInt8(ascii: "#") else { return nil }
        let digits = bytes.dropFirst().compactMap(Self.digitValue)
        guard digits.count == 6 else { return nil }
        self.init(
            red: (digits[0] << 4) | digits[1],
            green: (digits[2] << 4) | digits[3],
            blue: (digits[4] << 4) | digits[5])
    }

    /// The colour as `#RRGGBB`, in uppercase.
    public var hex: String {
        "#" + [red, green, blue].map(Self.twoDigits).joined()
    }

    /// True when white text on this colour would have less than 3 to 1 contrast, so the colour is light.
    public var isLight: Bool {
        1.05 / (relativeLuminance + 0.05) < Self.lightContrastLimit
    }

    /// The WCAG contrast ratio between this colour and `background`, from 1 (no difference) to 21 (black on white).
    /// The order of the two colours does not change the ratio.
    public func contrast(on background: HexColor) -> Double {
        let lighter = max(relativeLuminance, background.relativeLuminance)
        let darker = min(relativeLuminance, background.relativeLuminance)
        return (lighter + 0.05) / (darker + 0.05)
    }

    /// Below this contrast against white, a colour counts as light.
    private static let lightContrastLimit = 3.0

    /// The WCAG relative luminance of the colour, from its sRGB channels.
    private var relativeLuminance: Double {
        0.2126 * Self.linear(red) + 0.7152 * Self.linear(green) + 0.0722 * Self.linear(blue)
    }

    /// One sRGB channel with its gamma removed (IEC 61966-2-1).
    private static func linear(_ channel: UInt8) -> Double {
        let value = Double(channel) / 255
        return value <= 0.04045 ? value / 12.92 : pow((value + 0.055) / 1.055, 2.4)
    }

    /// The value of one hexadecimal digit, given as its ASCII byte. Nil when the byte is not a hexadecimal digit.
    private static func digitValue(_ byte: UInt8) -> UInt8? {
        switch byte {
        case UInt8(ascii: "0")...UInt8(ascii: "9"):
            return byte - UInt8(ascii: "0")
        case UInt8(ascii: "A")...UInt8(ascii: "F"):
            return byte - UInt8(ascii: "A") + 10
        case UInt8(ascii: "a")...UInt8(ascii: "f"):
            return byte - UInt8(ascii: "a") + 10
        default:
            return nil
        }
    }

    /// Two uppercase hexadecimal digits for one channel.
    private static func twoDigits(_ channel: UInt8) -> String {
        let text = String(channel, radix: 16, uppercase: true)
        return text.count == 1 ? "0" + text : text
    }
}
