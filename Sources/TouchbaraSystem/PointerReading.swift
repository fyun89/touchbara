import CoreGraphics

/// Reads the pointer and the mouse buttons, so a coast can tell when the mouse is in use. Locations are in the
/// top-left global space of scroll and pointer events, the same space as a spot.
public protocol PointerReading {
    /// Where the pointer is now, in the top-left global space.
    var location: CGPoint { get }
    /// True while the left, right or center mouse button is held down.
    var isButtonDown: Bool { get }
}

/// The app's pointer reader: the live pointer, and the mouse buttons as the combined session state reports them.
public struct CGPointerReader: PointerReading {
    public init() {}

    public var location: CGPoint {
        // A pointer that cannot be read gives a location that is not a number. The session counts that as moved.
        CGEvent(source: nil)?.location ?? CGPoint(x: CGFloat.nan, y: CGFloat.nan)
    }

    public var isButtonDown: Bool {
        CGEventSource.buttonState(.combinedSessionState, button: .left)
            || CGEventSource.buttonState(.combinedSessionState, button: .right)
            || CGEventSource.buttonState(.combinedSessionState, button: .center)
    }
}
