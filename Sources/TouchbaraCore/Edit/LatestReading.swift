/// Only the latest reading of the Applications folders may land. Each reading takes a number when it
/// begins, and its result is accepted only while no later reading has begun, so a result that comes late never replaces
/// the apps of a newer reading. The caller keeps the gate and the readings' numbers; the rule is pure.
public struct LatestReading: Equatable, Sendable {
    /// The number of the latest reading begun, or 0 before any has begun.
    public private(set) var number = 0

    /// A gate with no reading begun.
    public init() {}

    /// Begins a reading and returns its number, which the reading checks its result against.
    public mutating func begin() -> Int {
        number += 1
        return number
    }

    /// Whether the result of the reading numbered `reading` may land: it must be a number some reading took, and no
    /// later reading may have begun since.
    public func accepts(_ reading: Int) -> Bool {
        reading > 0 && reading == number
    }
}
