/// Sets the Dock's reserved rect. The system layer implements it with the private SkyLight call. Throws when the Dock
/// refuses the write, or when the call is not available on this Mac.
public protocol DockRectProviding: AnyObject {
    func setRect(_ value: DockRect) throws
}
