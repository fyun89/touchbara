/// Keeps the status saved before the mirror started, on disk, so that a crash can be recovered from.
public protocol MirrorStatusStoring: AnyObject {
    func load() throws -> Int?
    func save(_ status: Int) throws
    func clear() throws
}
