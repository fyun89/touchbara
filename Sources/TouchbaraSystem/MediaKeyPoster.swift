import AppKit
import TouchbaraCore

/// Presses a media key (play or pause, next, previous) the way the keyboard does: a system-defined event with
/// subtype 8, posted as a key down followed by a key up.
public enum MediaKeyPoster {
    /// The system key code of a media key (IOKit hidsystem NX keys).
    static func systemKeyCode(for key: MediaKey) -> Int {
        switch key {
        case .playPause:
            return 16
        case .next:
            return 17
        case .previous:
            return 18
        }
    }

    public static func press(_ key: MediaKey) throws {
        let code = systemKeyCode(for: key)
        try post(code: code, keyDown: true)
        try post(code: code, keyDown: false)
    }

    private static func post(code: Int, keyDown: Bool) throws {
        let state = keyDown ? 0xA : 0xB
        let data1 = (code << 16) | (state << 8)
        let flags = NSEvent.ModifierFlags(rawValue: keyDown ? 0xA00 : 0xB00)
        guard
            let event = NSEvent.otherEvent(
                with: .systemDefined, location: .zero, modifierFlags: flags, timestamp: 0, windowNumber: 0,
                context: nil, subtype: 8, data1: data1, data2: -1),
            let cgEvent = event.cgEvent
        else {
            throw SystemError.failed("Creating a media key event")
        }
        cgEvent.post(tap: .cghidEventTap)
    }
}
