import CoreGraphics

/// Whether the fn key is held, read from the keyboard state of key code 63. The fn modifier flag is not used,
/// because the arrow keys set that flag too.
public enum FnKeyReader {
    static let fnKeyCode: CGKeyCode = 63

    public static var isHeld: Bool {
        CGEventSource.keyState(.combinedSessionState, key: fnKeyCode)
    }
}
