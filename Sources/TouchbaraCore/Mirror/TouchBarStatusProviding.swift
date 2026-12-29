/// Reads and sets the system Touch Bar status. The mirror turns the status to its own value and gives back the
/// saved one. The system layer implements it with the private DFR calls.
public protocol TouchBarStatusProviding: AnyObject {
    func readStatus() -> Int
    func setStatus(_ value: Int)
}
