import Foundation
import TouchbaraCore

/// The Touch Bar status saved before the mirror started, kept in `touchbar-status.json`. Implements Core's
/// `MirrorStatusStoring`. Same contract as the reservation store: nil only for a missing file, a throw for a file that
/// is corrupt or unreadable, so the mirror is not entered.
public final class TouchBarStatusFileStore: MirrorStatusStoring {
    private struct Saved: Codable {
        let status: Int
    }

    private let file: JSONFileStore<Saved>

    public init(url: URL = AppSupportPaths.touchBarStatusFile) {
        file = JSONFileStore(url: url)
    }

    /// A damaged file throws `unreadableTouchBarStatus`, so the message names the mirror, not the Dock's reservation.
    public func load() throws -> Int? {
        do {
            return try file.load()?.status
        } catch SystemError.unreadable(let path) {
            throw SystemError.unreadableTouchBarStatus(path)
        }
    }

    public func save(_ status: Int) throws {
        try file.save(Saved(status: status))
    }

    public func clear() throws {
        try file.clear()
    }
}
