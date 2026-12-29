/// The app buttons a group holds once. A file that names the same app button twice in one group keeps the first
/// copy and skips each later copy, with one warning for each copy skipped. The copy test is
/// `EditRules.holdsAppCommand`, the rule the edit session uses, so a file and an edit agree on what a repeat is.
extension LenientReader {
    /// Each group with its later copies of an app button removed, in group order. An item is a later copy when an
    /// item kept before it in the same group holds the same button, whatever its id or width. Any other item is kept
    /// as it was read, and a button held by another group is not a copy.
    mutating func keepingFirstAppButtons(of groups: [BarGroup]) -> [BarGroup] {
        groups.map { group in
            var kept: [BarItem] = []
            for item in group.items {
                let appButton = AppCommandPresentation.button(of: item)
                if let appButton, EditRules.holdsAppCommand(item, in: kept) {
                    warnSkippedCopy(of: item, button: appButton, in: group)
                } else {
                    kept.append(item)
                }
            }
            return BarGroup(id: group.id, name: group.name, symbol: group.symbol, items: kept, app: group.app)
        }
    }

    /// Records the warning for a later copy of `button` that `group` skips: the group's name, the button and the
    /// item, each cut the way `ConfigDocument.echoed` cuts every echoed text, and that this run keeps the first copy.
    private mutating func warnSkippedCopy(of item: BarItem, button: String, in group: BarGroup) {
        let groupName = ConfigDocument.echoed(group.name)
        let shownButton = ConfigDocument.echoed(button)
        let shownItem = ConfigDocument.echoed(item.id)
        let message =
            "group '\(groupName)' holds the app button '\(shownButton)' more than once. "
            + "The item '\(shownItem)' is not used. This run keeps the first copy."
        warn("groups", message)
    }
}
