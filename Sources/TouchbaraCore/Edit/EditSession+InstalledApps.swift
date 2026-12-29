extension EditSession {
    /// Shows `app` on the shown group after the item `selected`, or at the end when `selected` is not one of
    /// its items. The app becomes an Open App button with the app's icon. Its id is free across
    /// every group and unused, so no two buttons share an id. A bar with no room refuses it and keeps the draft as it
    /// was, and the app stays in Hidden.
    public mutating func showInstalledApp(
        _ app: InstalledAppEntry, after selected: String?, width: ButtonWidth
    ) -> EditOutcome {
        showInstalledApp(app, at: insertionIndex(after: selected), width: width)
    }

    /// Shows `app` on the shown group at place `index` among the items, as a drop at a place does.
    /// This is the one way the app's button is made, so a drop and Show give the same button, and a bar with no room
    /// refuses it and keeps the draft as it was.
    public mutating func showInstalledApp(
        _ app: InstalledAppEntry, at index: Int, width: ButtonWidth
    ) -> EditOutcome {
        insert(installedAppButton(for: app, width: width), at: index)
    }

    /// The id the Open App button of `app` takes when it is shown at `width`. No id that a group or unused holds is
    /// taken by it, so `insert` keeps this id as it is, and the draft reports it so that the tab selects the row of the
    /// button.
    public func installedAppButtonID(for app: InstalledAppEntry, width: ButtonWidth) -> String {
        installedAppButton(for: app, width: width).id
    }

    /// The Open App button of `app` at `width`, with an id that no item of any group or of unused holds.
    private func installedAppButton(for app: InstalledAppEntry, width: ButtonWidth) -> BarItem {
        let taken = Set(resultingConfig.allItems.map(\.id))
        return InstalledAppButton.item(for: app, takenIDs: taken, fitting: width)
    }
}
