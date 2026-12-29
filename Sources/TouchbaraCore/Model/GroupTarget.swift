/// Where a `switchGroup` button goes: the group it names, or a message when the config has no group with that id.
/// A missing target is not an error in the file. The bar draws the button with the message, so it can say why it does
/// nothing.
public enum GroupTarget: Equatable, Sendable {
    /// The group the button names.
    case found(BarGroup)
    /// No group has the id. `message` names it, in the words the bar shows.
    case missing(message: String)

    /// Looks up `target` among `groups`. Pure: the drawing of a missing target is the bar's job.
    public static func resolve(_ target: GroupID, in groups: [BarGroup]) -> GroupTarget {
        guard let group = groups.first(where: { $0.id == target }) else {
            let name = ConfigDocument.echoed(target.rawValue)
            return .missing(message: "This button goes to the group '\(name)', which does not exist.")
        }
        return .found(group)
    }
}
