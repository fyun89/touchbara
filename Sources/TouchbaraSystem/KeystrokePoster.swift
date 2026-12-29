import CoreGraphics
import TouchbaraCore

/// Presses a key with optional modifiers: a key down and a key up, posted through CGEvent. Function keys also get the
/// fn flag, so they arrive as F1 to F20 and not as the laptop's media functions.
public enum KeystrokePoster {
    /// Virtual key codes of F1 to F20 (HIToolbox Events.h).
    static let functionKeyCodes: Set<UInt16> = [
        122, 120, 99, 118, 96, 97, 98, 100, 101, 109, 103, 111, 105, 107, 113, 106, 64, 79, 80, 90
    ]

    public static func press(keyCode: UInt16, modifiers: Set<KeyModifier>) throws {
        var flags = flags(for: modifiers)
        if functionKeyCodes.contains(keyCode) {
            flags.insert(.maskSecondaryFn)
        }
        for keyDown in [true, false] {
            guard let event = CGEvent(keyboardEventSource: nil, virtualKey: keyCode, keyDown: keyDown) else {
                throw SystemError.failed("Creating a key event")
            }
            event.flags = flags
            event.post(tap: .cghidEventTap)
        }
    }

    static func flags(for modifiers: Set<KeyModifier>) -> CGEventFlags {
        var flags = CGEventFlags()
        for modifier in modifiers {
            flags.insert(flag(for: modifier))
        }
        return flags
    }

    private static func flag(for modifier: KeyModifier) -> CGEventFlags {
        switch modifier {
        case .command:
            return .maskCommand
        case .option:
            return .maskAlternate
        case .control:
            return .maskControl
        case .shift:
            return .maskShift
        }
    }
}
