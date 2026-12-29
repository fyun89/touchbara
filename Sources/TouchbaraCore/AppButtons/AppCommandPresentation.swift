/// What the bar shows for an app command button: the preset values it is drawn with, its tooltip, the reason it is
/// dimmed, and the press decision. The app reads the Mac and passes each answer in, and draws what these return. Pure.
public enum AppCommandPresentation {
    /// The button id of an app command item, such as "app.herdr.split-right", or nil for any other item.
    public static func button(of item: BarItem) -> String? {
        guard case .button(.appCommand(let button)) = item.kind else { return nil }
        return button
    }

    /// The item as the bar draws it. An app command takes its id and symbol from its preset, so a hand edit of the
    /// config cannot change them. Its width is the one the config sets, which a resize writes, and Auto stays Auto.
    /// Its kind, title, symbol colour, picture and Works in list are kept. Any other item, and an app command whose
    /// preset is not known, is returned as it is.
    public static func resolved(_ item: BarItem) -> BarItem {
        guard let button = button(of: item), let preset = AppPresets.button(id: button) else {
            return item
        }
        return BarItem(
            id: preset.item.id, kind: item.kind, title: item.title, symbol: preset.item.symbol,
            symbolColor: item.symbolColor, image: item.image, width: item.explicitWidth,
            worksIn: item.worksIn)
    }

    /// The words that name an app command button in its tooltip and its Settings detail: its help in its app, such as
    /// "Split side by side in Herdr". Nil for any other item, or for an app command whose preset is not known.
    public static func help(for item: BarItem) -> String? {
        guard let button = button(of: item), let preset = AppPresets.button(id: button),
            let app = AppPresets.preset(holdingButton: button)?.name
        else {
            return nil
        }
        return AppCommandWords.detail(help: preset.help, app: app)
    }

    /// The tooltip words of each app command button among `items`, keyed by the item's id, which is how the bar looks
    /// up a button's words. The Edit Bar popup gives its tiles the same words, so a tile and a button say the same
    /// thing. An item with no words from `help(for:)` has no entry, so the words it already has stay as they are.
    public static func words(for items: [BarItem]) -> [String: String] {
        items.reduce(into: [String: String]()) { words, item in
            if let text = help(for: item) {
                words[item.id] = text
            }
        }
    }

    /// The name VoiceOver reads for an app command button: its help and its app, such as "Split side by side, Herdr".
    /// Nil for any other item, and for an app command whose preset is not known, where the button's own title names it.
    public static func accessibleName(for item: BarItem) -> String? {
        guard let button = button(of: item), let preset = AppPresets.button(id: button),
            let app = AppPresets.preset(holdingButton: button)?.name
        else {
            return nil
        }
        return AppCommandWords.accessibleName(help: preset.help, app: app)
    }

    /// The bundle id of the app whose icon is the badge of an app command button, such as "dev.herdr.app" for Herdr.
    /// Every such button shows its badge, so this names the one app the badge is drawn from. Nil for any other item,
    /// and for an app command whose preset is not known, which draws no badge.
    public static func badgeBundleID(for item: BarItem) -> String? {
        guard let button = button(of: item) else { return nil }
        return AppPresets.preset(holdingButton: button)?.bundleID
    }

    /// The press decision of the button of `action`, from the answers given: its key, its app's reading, and whether
    /// its run is going. The route is the row of `rows` for the button, or none if no offered row holds it. `rows` is
    /// the shipped table unless a test passes one, as `AppCommandRoute.of` takes its rows.
    public static func decision(
        for action: BarAction, key: HerdrKeyAnswer, reading: AppCommandReading, busy: Bool,
        rows: [AppCommandRow] = AppCommandTable.rows
    ) -> AppCommandPressDecision {
        AppCommandPressRule.decide(
            route: AppCommandRoute.of(action, in: rows), key: key,
            installation: reading.installation, running: reading.running, busy: busy)
    }

    /// The tooltip that says why the button of `item` is dimmed, or nil when it works or `item` is not an app command.
    /// A busy button still works: its press is ignored and is no reason to dim it, so busy is never passed in.
    public static func blockedSentence(
        for item: BarItem, key: HerdrKeyAnswer, reading: AppCommandReading,
        rows: [AppCommandRow] = AppCommandTable.rows
    ) -> String? {
        guard let button = button(of: item), let app = AppPresets.preset(holdingButton: button)?.name,
            case .button(let action) = item.kind
        else {
            return nil
        }
        let pressDecision = decision(for: action, key: key, reading: reading, busy: false, rows: rows)
        guard case .refused(let refusal) = pressDecision else { return nil }
        return AppCommandWords.sentence(for: refusal, app: app)
    }
}
