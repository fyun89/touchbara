/// Keeps the reservation record across launches, so that a crash can be recovered from.
public protocol ReservationStoring: AnyObject {
    func load() throws -> ReservationRecord?
    func save(_ record: ReservationRecord) throws
    func clear() throws
}
