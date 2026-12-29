import Foundation
import TouchbaraCore
import TouchbaraSystem

/// A view that reads its value again when the bar refreshes its controls.
protocol BarRefreshable: AnyObject {
    func refresh()
}

extension BarButton: BarRefreshable {}

/// A press on the bar, as the auto-return counts it.
enum BarPress {
    /// A press that acts on the view on screen, so the auto-return counts it: every button except one that only
    /// switches group and the More of an app view, and every toggle.
    case counted
    /// A press that leaves the view on screen alone, so the auto-return does not count it: the group switch, the
    /// pin, the More of an app view, and a button that only switches to another group.
    case uncounted
    /// A finger or the pointer went down on a slider.
    case sliderDown
    /// A finger or the pointer was released off a slider.
    case sliderUp
}

/// What the item views need from the app. The same context goes to every factory.
struct BarItemContext {
    let actions: ActionDispatcher
    let settings: SettingsService
    /// The groups of the config, so that a button can tell that the group it goes to is missing.
    let groups: [BarGroup]
    /// Whether the buttons show their title. False hides the title of a button that has a symbol the system
    /// knows, which then names itself for VoiceOver and on a hover (`BarItemLabel.hiddenTitle`). It never
    /// changes a width: an item keeps its own width with the labels on or off.
    let labelsOn: Bool
    /// The colour of the bar's ground for the applied look (`GroundColour`). The edit grid's slats take their ink from
    /// it, so a light ground gets black slats whichever look the bar has.
    let groundColour: HexColor
    /// The script side of the script buttons: their looks, their presses and their running lines.
    let scripts: ScriptButtons
    /// The app command buttons, which the actions hold: what each one shows, and the press that runs its command.
    var appCommands: AppCommandButtons { actions.appCommands }
    /// The picture files the buttons draw, read once for each file name. A context made without one reads its
    /// own, so a picture is read again only when the bar is built again.
    var pictures = ItemPictures()
    /// Called after each press on a view of the bar: a button, a toggle, the switch, the pin or the More. `.uncounted`
    /// for the switch, the pin and the More, and for buttons that only switch to another group. `.counted` for every
    /// other button and for toggles. `.sliderDown` when a finger or the pointer goes down on a slider, and `.sliderUp`
    /// when it is released.
    var onPress: (BarPress) -> Void = { _ in }
    /// Called when the pin is pressed.
    var onPin: () -> Void = {}
    /// Called when the More button of an app view is pressed, which shows the next page of the app view. It reads the
    /// view on screen when it is called, and does nothing unless the bar draws the app view.
    var onMore: () -> Void = {}
    /// The words of each button by its item id: the preset help, and for a compact button with no preset help its full
    /// title (`GroupDrawing`, `AppViewContent`). It wins over the hidden title as the tooltip and the accessible name
    /// of the button (`ButtonWords`). A group also holds the words of its app command buttons.
    var help: [String: String] = [:]
    /// The ids of the buttons that keep their title with the labels off or in a compact row: the buttons that type
    /// a word.
    var keptTitles: Set<String> = []
    /// The id of the More item of an app view. An item with this id is drawn as the More button, before its kind's
    /// factory. Nil for a group, so no item of a group is read as a More. A view of one page has no such item.
    var moreID: String?
    // The press target of each button is not kept here: a preset button's target is its preset's app, in any layer, so
    // the factory reads it per item (`AppCopy.pressTarget`).
}

/// The app command buttons, on the main thread. The bar reads what each button shows when it builds the bar, and reads
/// the apps again at each launch and quit, so a refresh never asks the system. A press reads everything again and runs
/// the button's command through the app's tool. The decisions are the tested rules of `TouchbaraCore` and
/// `TouchbaraSystem`; this class reads the Mac and passes each answer in.
final class AppCommandButtons {
    /// The runner of the command tool, or nil when the account's environment cannot be read. Then no button runs, and
    /// each one is dimmed as if its tool were missing.
    private let runner: AppCommandRunner?
    private let presence: AppPresence
    /// The home folder that the keys file and the tool's path are read from: the runner's own home when it can be read.
    private let home: String
    /// What each button's app reads as, by the button's id. Read at each bar build and at each launch and quit.
    private var readings: [String: AppCommandReading] = [:]
    /// What each button's key says, by the button's id. Read at each bar build, and again at each press.
    private var keys: [String: HerdrKeyAnswer] = [:]

    private init(runner: AppCommandRunner?, presence: AppPresence, home: String) {
        self.runner = runner
        self.presence = presence
        self.home = home
    }

    /// The buttons of this Mac: the runner of the command tool and the presence of the apps. Nothing is read here. The
    /// bar reads the keys and the apps each time it builds, and a press reads them again.
    static func live() -> AppCommandButtons {
        let environment = ScriptEnvironmentBuilder.current()
        let runner = environment.map { env in
            MainActor.assumeIsolated {
                AppCommandRunner(verifier: AppToolVerifier(), spawner: PosixScriptSpawner(), environment: env)
            }
        }
        return AppCommandButtons(
            runner: runner, presence: AppPresence(source: WorkspaceAppPresenceSource()),
            home: environment?.home ?? NSHomeDirectory())
    }

    /// Reads what the bar shows for the app command buttons: Herdr's keys file and each app's state. The bar calls it
    /// at each build, so the keys file is read at each bar build and at each press, and nowhere else.
    func readForBar() {
        let text = keysText()
        keys = Dictionary(
            uniqueKeysWithValues: AppCommandTable.rows.map { row in
                (row.buttonID, HerdrKeyMap.lookup(keyName: row.shippedKey, in: text))
            })
        readApps()
    }

    /// Reads each app's state again: whether it is on this Mac with its tool, and whether it runs. Called at each bar
    /// build, and at each launch and quit of any app.
    func readApps() {
        readings = Dictionary(
            uniqueKeysWithValues: AppCommandTable.rows.map { ($0.buttonID, reading(of: $0)) })
    }

    /// The tiles of the app in front for the Edit Bar: the command buttons that the table offers for `frontBundleID`,
    /// which the `shown` items do not hold. The keys are read as a bar build reads them, so the tiles agree with the
    /// bar.
    func editTiles(frontBundleID: String?, shown: [BarItem]) -> [BarItem] {
        readForBar()
        return AppCommandOffers.offers(
            frontBundleID: frontBundleID, shown: shown, table: AppCommandTable.rows
        ) { row in
            keys[row.buttonID] ?? .shippedDefault
        }
    }

    /// The item as the bar draws it. An app command takes its id and symbol from its preset, so a hand edit of the
    /// config cannot change them. Its width is the one the config sets. Any other item is returned as it is.
    func resolved(_ item: BarItem) -> BarItem {
        AppCommandPresentation.resolved(item)
    }

    /// The words that name an app command button in its tooltip and its Settings detail, such as "Split side by side in
    /// Herdr". Nil for any other item. The words are decided in `TouchbaraCore`.
    func help(for item: BarItem) -> String? {
        AppCommandPresentation.help(for: item)
    }

    /// The reason the button of `item` does nothing on the bar, as its tooltip says, or nil when it works. It reads the
    /// state of the last bar build and of the last launch or quit, not the system, so a refresh stays cheap. A busy
    /// button still works, since its press is ignored and is not a reason to dim it.
    func blockedMessage(for item: BarItem) -> String? {
        guard let button = AppCommandPresentation.button(of: item) else { return nil }
        return AppCommandPresentation.blockedSentence(
            for: item, key: keys[button] ?? .shippedDefault, reading: readings[button] ?? .missing)
    }

    /// Presses the button of `action`. Returns true when its run started, which is when the press counts. Returns false
    /// when the press did nothing: a refusal, or a press while the button's run is going. `report` gets the change
    /// that the run makes to the status menu's problem line once the run ends. It is not called for a press that did
    /// nothing.
    func press(_ action: BarAction, report: @escaping (AppCommandProblemChange) -> Void) -> Bool {
        guard case .appCommand(let button) = action else { return false }
        let row = AppCommandTable.rows.first { $0.buttonID == button }
        let key = row.map { HerdrKeyMap.lookup(keyName: $0.shippedKey, in: keysText()) } ?? .shippedDefault
        let reading = row.map { reading(of: $0) } ?? .missing
        let busy = MainActor.assumeIsolated { runner?.isRunning(id: button) ?? false }
        let decision = AppCommandPresentation.decision(for: action, key: key, reading: reading, busy: busy)
        guard case .run(let route) = decision, let runner,
            let app = AppPresets.preset(holdingButton: button)?.name
        else {
            Self.logRefusal(decision)
            return false
        }
        // A started run claims its button, and a press the runner refuses for its key frees the button at once. So the
        // button tells whether this press started a run, which is the only press the bar counts.
        return MainActor.assumeIsolated {
            runner.press(route, key: key) { outcome in report(outcome.problemChange(app: app)) }
            return runner.isRunning(id: button)
        }
    }

    /// The reading of the app of `row` as it is now: whether it is on this Mac, whether its command tool is at its
    /// path, and whether it runs.
    private func reading(of row: AppCommandRow) -> AppCommandReading {
        let status = presence.status(bundleID: row.bundleID)
        let toolFound =
            runner != nil && FileManager.default.fileExists(atPath: row.expandedToolPath(home: home))
        return AppCommandReading.reading(
            appInstalled: status.installed, running: status.running, toolFound: toolFound)
    }

    /// The text of Herdr's keys file in the home folder, or nil when the file cannot be read. Touchbara only reads it.
    private func keysText() -> String? {
        HerdrKeysFile(homeDirectory: URL(fileURLWithPath: home, isDirectory: true)).text()
    }

    /// Logs a press that did nothing, with the rule that stopped it. The log holds no key, no path and no app name.
    private static func logRefusal(_ decision: AppCommandPressDecision) {
        guard case .refused(let refusal) = decision else { return }
        Log.app.notice("An app command press did nothing: \(String(describing: refusal))")
    }
}
