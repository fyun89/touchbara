/// Which bar items of the edit draft show a resize grip. A grip resizes by the id of its bar item, and a
/// resize writes the first item of the draft that holds that id. So a grip shows only when exactly one item
/// of the draft resolves to that id and is stored under it. An app command resolves to its preset id, so a
/// copy stored under another id has no grip, and neither does either of two copies of one command. Pure.
public enum ResizeGripRule {
    /// True when the bar item whose id is `id` shows a resize grip: exactly one item of `items` resolves
    /// to `id`, and that item is stored under `id`. Any other count of items, or one item stored under
    /// another id, shows no grip.
    ///
    /// - Parameters:
    ///   - barItemID: the id a resize of the bar item names.
    ///   - items: the items of the group being edited, as the draft stores them.
    public static func showsGrip(barItemID id: String, in items: [BarItem]) -> Bool {
        let resolving = items.filter { AppCommandPresentation.resolved($0).id == id }
        guard resolving.count == 1, let only = resolving.first else { return false }
        return only.id == id
    }
}
