/// The look of an edit overlay on the bar, decided by Core: whether the shown group is a locked app tab,
/// which buttons show a resize grip, and the name a swap line gives a button. The app target has no tests, so the
/// rules the overlays read live here, where they are tested.
extension EditSession {
    /// True while the shown group is the locked app tab's copy: its buttons show no X, do not drag and show no grip.
    /// Any other group, and a copy that has changed, is not locked.
    public var isShownGroupLocked: Bool {
        refusesEdits(to: layer)
    }

    /// True when the bar item `id` of the shown group shows a resize grip. A grip shows only on a group that is not
    /// locked, on a button the group holds once (`ResizeGripRule`), and only where the bar draws the button at its
    /// stored width: a button that the compact row of a copy draws as its icon alone has no grip, since a width change
    /// would not show on the bar.
    ///
    /// - Parameter id: the id of the bar item the overlay covers.
    /// - Returns: true when the overlay draws a grip and a press on it resizes the item.
    public func showsResizeGrip(barItemID id: String) -> Bool {
        guard !isShownGroupLocked, ResizeGripRule.showsGrip(barItemID: id, in: items) else {
            return false
        }
        return !isDrawnAsIconAlone(id)
    }

    /// The name a swap line gives the button `id` of the shown group: its title, or else the help the bar gives it.
    ///
    /// - Parameter id: the id of a button of the shown group.
    /// - Returns: the name, or nil when the button has neither a title nor a help.
    public func buttonName(ofItem id: String) -> String? {
        guard let item = items.first(where: { $0.id == id }) else {
            return nil
        }
        if !item.title.isEmpty {
            return item.title
        }
        guard let group = resultingConfig.groups.first(where: { $0.id == layer }),
            let help = GroupDrawing(group: group, width: barWidth).help[id], !help.isEmpty
        else {
            return nil
        }
        return help
    }

    /// True when the compact row of the shown copy draws the button `id` as its icon alone. The row is compact, and
    /// it blanks every button that is not kept, has an icon and is not a spacer (`AppViewFit.row`). A group that is no
    /// copy is never compact, so its buttons keep their widths.
    private func isDrawnAsIconAlone(_ id: String) -> Bool {
        guard let group = resultingConfig.groups.first(where: { $0.id == layer }),
            let preset = AppCopy.preset(of: group),
            let item = group.items.first(where: { $0.id == id }),
            AppCopy.drawn(of: group, width: barWidth).isCompact
        else {
            return false
        }
        return AppViewFit.drawsIconAlone(item, kept: preset.keptTitles.contains(id))
    }
}
