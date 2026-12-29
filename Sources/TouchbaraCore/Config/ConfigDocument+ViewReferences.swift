/// The four fields of a config document that name groups: `mainView`, the group the bar opens as its main
/// view, `secondaryGroup`, the Secondary Group, `appMainViews`, the view each app opens from the bar, and
/// `fnHold`, the group that holding fn shows. Taking a group out of the config leaves a view that named it
/// pointing at a group the config no longer holds, so a removal drops those views. This is the one place that
/// drops them, so a removal loses no other view of the file.
extension ConfigDocument {
    /// Drops the views `ids` names, and nothing else. `mainView` and `secondaryGroup` become nil when one of
    /// them is one of `ids`, and `fnHold` goes back to `defaultFnHold` when the group it chooses is one of `ids`.
    /// Every `appMainViews` entry whose value is the raw value of one of `ids` leaves the map, while every other
    /// pin stays where it is. The groups, the unused items and every other field of the document stay as they
    /// are, since the four views are the only fields that name a group.
    ///
    /// A pin to `GroupID.appView` is never dropped, even when the app view is one of `ids`: the app view is no
    /// group of the config and is never removed. An empty set of ids names no view, so the
    /// document comes out of the call equal to the one it went in as.
    mutating func dropViewReferences(to ids: Set<GroupID>) {
        if let named = mainView, ids.contains(named) {
            mainView = nil
        }
        if let secondary = secondaryGroup, ids.contains(secondary) {
            secondaryGroup = nil
        }
        if case .group(let chosen) = fnHold, ids.contains(chosen) {
            fnHold = ConfigDocument.defaultFnHold
        }
        let dropped = droppableViewValues(of: ids)
        appMainViews = appMainViews.filter { !dropped.contains($0.value) }
    }

    /// The raw values of the views of `ids` a pin may be dropped for: the raw value of every id of `ids`, with
    /// the app view left out, since a pin to the app view is never dropped (`GroupID.appView`).
    private func droppableViewValues(of ids: Set<GroupID>) -> Set<String> {
        let appView = GroupID.appView.rawValue
        return Set(ids.map(\.rawValue)).filter { $0 != appView }
    }
}
