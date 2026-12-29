/// What the live bar draws beside an app view while an Edit Bar session may be open, and what the bar reports as
/// dropped. Pure: the caller says whether the Edit Bar is open, what its session reserved and what the layer dropped.
public enum LiveBarRule {
    /// Whether the live bar may draw the group switch and the pin. Outside an edit the bar draws the switch of the
    /// views on screen. During an edit it draws the switch only when the session reserved room for one. The session
    /// reserves its room once, when the edit starts, so a switch that a focus change adds later (an app view that comes
    /// to the front) is not drawn over the items the editor placed.
    ///
    /// - Parameters:
    ///   - isEditing: true while the Edit Bar is open.
    ///   - sessionDrawsSwitch: whether the open session draws the group switch (`EditSession.drawsGroupSwitch`).
    /// - Returns: true when the live bar may draw the switch, and false when it must draw none.
    public static func allowsSwitch(isEditing: Bool, sessionDrawsSwitch: Bool) -> Bool {
        !isEditing || sessionDrawsSwitch
    }

    /// The number of items the bar reports as dropped. A group reports what its layer dropped. An app view reports
    /// none, since its overflow turns into pages that the More turns, so none of its items is dropped.
    ///
    /// - Parameters:
    ///   - layerDropped: the items the layer's layout dropped.
    ///   - drawsAppView: true when the layer draws an app view.
    /// - Returns: the count the bar reports.
    public static func droppedCount(layerDropped: Int, drawsAppView: Bool) -> Int {
        drawsAppView ? 0 : layerDropped
    }
}
