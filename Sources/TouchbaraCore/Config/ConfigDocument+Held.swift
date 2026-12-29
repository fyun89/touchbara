/// The carry of the fields the config owner holds in memory onto a document another part made, such as the
/// draft of an Edit Bar session. The owner is the one writer of config.json, so the fields it holds are the
/// fields the bar would otherwise lose at a save of the edit session.
extension ConfigDocument {
    /// `self` with every field the owner holds in memory put on it: for each of the nine fields below, the
    /// value `current` holds while `synced` still agrees with the file, which is the value the owner changed
    /// since it last wrote. Every other field of `self`, the groups, the unused items, the bar height and
    /// the kept keys, stays as it is, since those are the ones the other part made.
    ///
    /// A field that differs from the file only because another hand wrote it is not held: it is the same in
    /// `current` and in `synced`, so it is never carried and the hand edit stays.
    ///
    /// `barHeight` is left out on purpose: the bar was sized with the launch height and `adopting` keeps it,
    /// and no part changes it. `kept` is a `let` and never changes. A field added to `ConfigDocument` later
    /// that Edit Bar does not edit must be added to the list of fields below, or it is not carried.
    func carrying(held current: ConfigDocument, since synced: ConfigDocument) -> ConfigDocument {
        var merged = self
        carried(\.appearance, in: &merged, from: current, since: synced)
        carried(\.integrations, in: &merged, from: current, since: synced)
        carried(\.mainView, in: &merged, from: current, since: synced)
        carried(\.secondaryGroup, in: &merged, from: current, since: synced)
        carried(\.appMainViews, in: &merged, from: current, since: synced)
        carried(\.appViewsTakeOver, in: &merged, from: current, since: synced)
        carried(\.returnSeconds, in: &merged, from: current, since: synced)
        carried(\.returnClicks, in: &merged, from: current, since: synced)
        carried(\.fnHold, in: &merged, from: current, since: synced)
        return merged
    }

    /// Puts the value of `current` at `keyPath` on `merged` when the owner changed that field since `synced`,
    /// and leaves `merged` alone otherwise. The comparison is against `synced`, not against `self`, so a
    /// value the file already held is not put back.
    private func carried<T: Equatable>(
        _ keyPath: WritableKeyPath<ConfigDocument, T>, in merged: inout ConfigDocument,
        from current: ConfigDocument, since synced: ConfigDocument
    ) {
        guard current[keyPath: keyPath] != synced[keyPath: keyPath] else { return }
        merged[keyPath: keyPath] = current[keyPath: keyPath]
    }
}
