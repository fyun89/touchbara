import CoreGraphics
import TouchbaraCore

/// Types a text into the app in front as typed characters, the way the keyboard does: each piece of the
/// text becomes one key down and one key up, posted through CGEvent. Every event is built before any is
/// posted, so a text that cannot be typed types nothing at all.
public enum TextPoster {
    /// The events that type `text`: a key down and a key up for each piece of it, where the pieces are cut by
    /// `TypedPieces`. Throws when the text cannot be typed or when an event cannot be made, and then no event of
    /// the text is returned.
    static func events(for text: String) throws -> [CGEvent] {
        if let problem = BarAction.typeTextProblem(text) {
            throw SystemError.failed("Typing the text: \(problem)")
        }
        var events: [CGEvent] = []
        for piece in TypedPieces.cut(text) {
            for keyDown in [true, false] {
                events.append(try event(of: piece, keyDown: keyDown))
            }
        }
        return events
    }

    /// Types `text` into the app in front, without pressing Return.
    ///
    /// This never asks for Accessibility permission: `SystemActionBridge` asks and refuses without it,
    /// so this must not be called from anything else.
    ///
    /// - Throws: `SystemError.failed` when the text cannot be typed or a key event cannot be made.
    /// Nothing is typed in that case.
    public static func type(_ text: String) throws {
        let events = try events(for: text)
        for event in events {
            event.post(tap: .cghidEventTap)
        }
    }

    /// The event that types `units`: a key down or a key up with no modifier flag, so a held modifier does
    /// not leak into the typed text. Virtual key 0 is what a unicode keyboard event carries.
    private static func event(of units: [UniChar], keyDown: Bool) throws -> CGEvent {
        guard let event = CGEvent(keyboardEventSource: nil, virtualKey: 0, keyDown: keyDown) else {
            throw SystemError.failed("Creating a key event")
        }
        event.flags = []
        units.withUnsafeBufferPointer { buffer in
            event.keyboardSetUnicodeString(stringLength: units.count, unicodeString: buffer.baseAddress)
        }
        return event
    }
}
