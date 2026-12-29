import Foundation

/// The script runs held on the bar, one per button id, each held by the press that started it. The
/// running line of a button shows while its run is held, and an exit clears the line only when its own
/// token is the one held. A late exit of an older run therefore never hides the line of a newer run.
public struct ScriptRunLedger: Equatable, Sendable {
    private var tokens: [String: UUID] = [:]

    public init() {}

    /// Holds a run for the button `id` under `token`. A newer run for the same id replaces the token held before it.
    public mutating func begin(_ id: String, token: UUID) {
        tokens[id] = token
    }

    /// Clears the run of `id` when `token` is the one held for it, and reports whether it did. Any other token, or an
    /// id with no run held, clears nothing.
    @discardableResult
    public mutating func end(_ id: String, token: UUID) -> Bool {
        guard tokens[id] == token else { return false }
        tokens[id] = nil
        return true
    }

    /// True while a run of the button `id` is held.
    public func isRunning(_ id: String) -> Bool {
        tokens[id] != nil
    }

    /// True while any run is held. The bar shows one running line while this is true.
    public var isAnyRunning: Bool {
        !tokens.isEmpty
    }
}
