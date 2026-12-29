import CoreGraphics
import Foundation
import Testing

@testable import TouchbaraCore

/// Decodes `json` into `type` with a plain JSON decoder.
func decodeJSON<T: Decodable>(_ type: T.Type, _ json: String) throws -> T {
    try JSONDecoder().decode(type, from: Data(json.utf8))
}

/// Encodes `value` with sorted keys so that tests can compare the text.
func encodeJSON<T: Encodable>(_ value: T) throws -> String {
    let encoder = JSONEncoder()
    encoder.outputFormatting = [.sortedKeys]
    return String(decoding: try encoder.encode(value), as: UTF8.self)
}

/// Returns why `json` does not decode into `type`, or nil when it decodes.
func decodingProblem<T: Decodable>(_ type: T.Type, _ json: String) -> String? {
    do {
        _ = try decodeJSON(type, json)
        return nil
    } catch {
        return CodingHelpers.message(for: error)
    }
}

/// Runs `body` in a fresh folder under the system temporary directory. Afterwards the folder is made writable again,
/// since a test may have made it read-only, and then removed. A failed step is recorded as an issue, never hidden.
func withTemporaryDirectory(_ body: (URL) throws -> Void) throws {
    let folder = FileManager.default.temporaryDirectory
        .appending(path: "touchbara-tests-\(UUID().uuidString)", directoryHint: .isDirectory)
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    defer { removeTemporaryDirectory(folder) }
    try body(folder)
}

/// Makes the folder writable and removes it. Each step records its own failure.
private func removeTemporaryDirectory(_ folder: URL) {
    do {
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: folder.path)
    } catch {
        Issue.record("could not make \(folder.path) writable for cleanup: \(error)")
    }
    do {
        try FileManager.default.removeItem(at: folder)
    } catch {
        Issue.record("could not remove \(folder.path): \(error)")
    }
}

/// The errors the fakes throw when a test asks them to refuse.
enum FakeError: Error, Equatable {
    case saveRefused
    case loadRefused
    case clearRefused
    case setRefused
}

/// Records writes in the order they happen, so tests can check that a save comes before a set.
final class EventLog {
    private(set) var events: [String] = []

    func record(_ event: String) {
        events.append(event)
    }
}

/// The screen, Dock rects and Dock environments that the reservation tests share.
enum ReservationFixtures {
    static let screen = CGRect(x: 0, y: 0, width: 1736, height: 1133)
    static let original = DockRect(rect: CGRect(x: 192, y: 1070, width: 1352, height: 63), reason: 5)
    static let applied = DockRect(rect: CGRect(x: 192, y: 1030, width: 1352, height: 103), reason: 5)
    static let savedRecord = ReservationRecord(original: original, applied: applied)
    static let bottom = environment(edge: .bottom)
    static let left = environment(edge: .left)
    /// The Dock's rect while it is auto-hidden on the bottom edge of a 1736 by 1133 screen: no height, at the bottom.
    static let hiddenOriginal = DockRect(rect: CGRect(x: 417, y: 1133, width: 902, height: 0), reason: 5)
    /// The full-width strip for a 40 point bar, which the Dock shows while it is auto-hidden.
    static let hiddenStrip = DockRect(rect: CGRect(x: 0, y: 1093, width: 1736, height: 40), reason: 5)
    /// The full-width strip for a 60 point bar.
    static let hiddenStrip60 = DockRect(rect: CGRect(x: 0, y: 1073, width: 1736, height: 60), reason: 5)
    /// The Dock's rect when it is revealed over the strip: 60 points tall and 902 wide, so not the full width.
    static let revealed = DockRect(rect: CGRect(x: 417, y: 1073, width: 902, height: 60), reason: 5)
    static let hiddenRecord = ReservationRecord(original: hiddenOriginal, applied: hiddenStrip)
    static let hiddenRecord60 = ReservationRecord(original: hiddenOriginal, applied: hiddenStrip60)
    /// The record when auto-hide was switched on while the Dock was revealed, so the original is the revealed rect.
    static let revealedOriginalRecord = ReservationRecord(original: revealed, applied: hiddenStrip)

    static func environment(
        edge: DockEdge = .bottom, autohide: Bool = false, onMainScreen: Bool = true
    ) -> DockEnvironment {
        DockEnvironment(edge: edge, autohide: autohide, isOnMainScreen: onMainScreen, screenFrame: screen)
    }
}
