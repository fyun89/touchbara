import TouchbaraCore

extension FunctionsDraft {
    /// Sets the width of the item `id` of the shown group to `units` grid units, or back to Auto when `units` is nil.
    /// The draft applies it through `EditSession.resize`, the rule of the `EditSession` the Edit Bar shows, so the
    /// width the tab writes is the width the bar draws. A number is clamped into the kind's range and is always
    /// written as an explicit width. A width the bar has no room for is refused with the bar-full note, and an id
    /// the shown group does not hold, such as the group switch or the pin, is refused with the unknown item note.
    /// Returns false, and changes nothing, while no draft is loaded.
    ///
    /// - Parameters:
    ///   - id: the id of the item on the shown group.
    ///   - units: the units to resize to, or nil for Auto.
    @discardableResult
    public func resize(_ id: String, units: Int?) -> Bool {
        apply { $0.resize(id, units: units) }
    }
}
