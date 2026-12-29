/// The Edit Bar tiles of the app in front: its command buttons that the table offers, whose key is a command, and that
/// the shown group does not hold. Pure: the front app and each key answer are passed in.
public enum AppCommandOffers {
    /// The tiles for the app in front, in the order of the table. Each tile is an app command button with the title,
    /// symbol and width of its preset button.
    ///
    /// - Parameters:
    ///   - frontBundleID: the bundle id of the app in front, or nil when no app that has command buttons is in front.
    ///   - placedIDs: the ids of the buttons the shown group already holds. A row with one of them is not offered.
    ///   - table: the command table.
    ///   - keyAnswer: what Herdr's keys file says each row's key does. A key that is not a command leaves its row out.
    public static func offers(
        frontBundleID: String?, placedIDs: Set<String>, table: [AppCommandRow],
        keyAnswer: (AppCommandRow) -> HerdrKeyAnswer
    ) -> [BarItem] {
        guard let frontBundleID else { return [] }
        return table.compactMap { row in
            guard row.bundleID == frontBundleID, !placedIDs.contains(row.buttonID),
                row.isOffered(by: keyAnswer(row)), let preset = AppPresets.button(id: row.buttonID)
            else { return nil }
            return BarItem(
                id: row.buttonID, kind: .button(.appCommand(button: row.buttonID)),
                title: preset.item.title, symbol: preset.item.symbol, width: preset.item.explicitWidth)
        }
    }

    /// The tiles for the app in front, for a shown group that holds the items `shown`. A tile is left out when the
    /// group holds its button, whatever id or width the group's copy has, by the rule of `EditRules.holdsAppCommand`.
    /// The other rules are those of `offers(frontBundleID:placedIDs:table:keyAnswer:)`, which this calls with nothing
    /// placed and then filters.
    ///
    /// - Parameters:
    ///   - frontBundleID: the bundle id of the app in front, or nil when no app that has command buttons is in front.
    ///   - shown: the items of the group the popup shows.
    ///   - table: the command table.
    ///   - keyAnswer: what Herdr's keys file says each row's key does. A key that is not a command leaves its row out.
    public static func offers(
        frontBundleID: String?, shown: [BarItem], table: [AppCommandRow],
        keyAnswer: (AppCommandRow) -> HerdrKeyAnswer
    ) -> [BarItem] {
        offers(frontBundleID: frontBundleID, placedIDs: [], table: table, keyAnswer: keyAnswer)
            .filter { !EditRules.holdsAppCommand($0, in: shown) }
    }
}
