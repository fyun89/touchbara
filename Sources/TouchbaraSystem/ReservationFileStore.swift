import Foundation
import TouchbaraCore

/// Keeps the reservation record in `reservation.json`. Implements Core's `ReservationStoring`.
///
/// `load` returns nil only when the file does not exist. A corrupt or unreadable file throws `unreadable`, and then the
/// app reserves nothing and says why, so a damaged record can never lead to a second row being stacked.
public final class ReservationFileStore: ReservationStoring {
    private let file: JSONFileStore<ReservationRecord>

    public init(url: URL = AppSupportPaths.reservationFile) {
        file = JSONFileStore(url: url)
    }

    public func load() throws -> ReservationRecord? {
        try file.load()
    }

    public func save(_ record: ReservationRecord) throws {
        try file.save(record)
    }

    public func clear() throws {
        try file.clear()
    }
}
