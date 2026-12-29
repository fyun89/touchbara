/// Keeps the last readable AXFullScreen flag for one tick, so that one unreadable flag does not flip the bar. A flag is
/// unreadable (nil) when its read gave no value, for example because the app timed out. Pure: the caller passes each tick's
/// read and uses the result.
public struct FullScreenFlagCarry {
    /// The flag from the most recent read that gave a value.
    private var lastReadableFlag: Bool?
    /// True while that flag has not yet been carried over an unreadable tick.
    private var canCarry = false

    public init() {}

    /// The flag to use this tick. A readable flag is used as it is. An unreadable one (nil) is replaced by the last readable
    /// flag once, and stays nil after that until the next readable flag.
    public mutating func resolve(_ read: Bool?) -> Bool? {
        guard let read else {
            defer { canCarry = false }
            return canCarry ? lastReadableFlag : nil
        }
        lastReadableFlag = read
        canCarry = true
        return read
    }
}
