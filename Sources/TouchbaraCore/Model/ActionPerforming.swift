/// Performs button actions. The system layer implements it (keystrokes, media keys, opening URLs). Group switches
/// belong to the app, so the system layer refuses them.
public protocol ActionPerforming: AnyObject {
    func perform(_ action: BarAction) throws
}
