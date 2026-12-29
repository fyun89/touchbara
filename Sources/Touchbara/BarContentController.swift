import AppKit
import CoreGraphics
import TouchbaraCore

/// What one layer of the bar draws: its items, and the words, kept titles and More its buttons read. The app view
/// and a group both draw through it, so a layer reads the words of its own view only.
private struct LayerContent {
    let items: [BarItem]
    let help: [String: String]
    let keptTitles: Set<String>
    /// The id of the More the layer ends with, which only the app view has.
    let moreID: String?

    /// The layer of the app view on screen, which ends with the More of its pages.
    static func appView(_ content: AppViewContent) -> LayerContent {
        LayerContent(
            items: content.items, help: content.help, keptTitles: content.keptTitles,
            moreID: AppViewFit.moreID)
    }

    /// The layer of a group, which has no More.
    static func group(_ drawing: GroupDrawing) -> LayerContent {
        LayerContent(items: drawing.items, help: drawing.help, keptTitles: drawing.keptTitles, moreID: nil)
    }

    /// The layer with no items, which the bar shows when the group on screen is missing.
    static let empty = LayerContent(items: [], help: [:], keptTitles: [], moreID: nil)
}

/// What the bar shows, and when a view it shows goes back to the main one: the group it shows, whether the
/// bar is edited, the pin and the countdown line under it, and the native layer that draws them. The
/// coordinator asks it to rebuild after a group switch, an fn hold, a config change or the end of an edit,
/// and reads what is on screen for the menu.
///
/// The bar shows one view of its view list (`BarViews`): a group of the file, or the app view while an app with
/// a preset is in front. A view that is not the main view the config pins is a temporary one. This type owns the
/// view state (`GroupModeState`), the view list and the second the auto-return runs with (`clock`); the clock
/// itself, with its pauses and its counted presses, belongs to Core. Every call here hands that clock the time
/// and the main view, and acts on the answer it gives back. It owns no service of its own: the config, edit mode
/// and the panel belong to the coordinator. The view list is built from the config and refreshed with it, and
/// nothing else of the config is kept. Main thread only.
final class BarContentController {
    private let config: ConfigService
    /// Edit mode owns the draft of the group being edited. The bar shows that draft while it edits.
    private let edit: EditModeController
    private let panel: BarPanelController
    /// Builds the context the item views read, which is the coordinator's `context`. It is asked
    /// whenever a layer is built, so a config change gives the groups that are loaded then.
    private let makeContext: () -> BarItemContext
    /// Runs when a choice of group is accepted, after the selection and before the bar is rebuilt. The
    /// coordinator gives it `mirror.leave`, so the mirror leaves the Touch Bar on every path that changes the
    /// group, and only when the bar takes the choice.
    private let onSelectAccepted: () -> Void
    /// Whether a script run is held, which draws the running line in place of the return countdown.
    private let isScriptRunning: () -> Bool
    /// The second every call of the auto-return clock is given. System uptime, which a test can replace
    /// with a clock of its own, so no time here is read from a calendar and none ages out.
    private let clock: () -> TimeInterval
    /// Which view the bar shows, and the auto-return clock of the view on screen, which Core holds. Its views
    /// are the ids of `views`, and it starts on the main view the config names.
    private var modeState: GroupModeState
    /// The view list of the bar: the groups of the config, then the app view while an app with a preset is in
    /// front. It is built from the config and the app in front, and `refreshViews()` is the one place it is
    /// brought in step with them.
    private var views: BarViews
    /// The page the app view on screen shows, which the More turns. A change of the view on screen puts it back to the
    /// first page (`AppViewPage`).
    private var appPage = AppViewPage()
    /// The bundle id of the app in front, as the app tracker last reported it, or nil when none is reported.
    private var frontBundleID: String?
    /// The name the running app of `frontBundleID` reports for itself, or nil when it reports none. The pin's words
    /// use it for an app with no preset (`PinRule.appName`).
    private var frontRunningName: String?
    /// The bundle id of Touchbara itself. A report of it changes nothing (`FrontAppChange`).
    private let ownBundleID = Bundle.main.bundleIdentifier
    /// Which lifts of a slider count as a press. The lift of a slider that a view change let go counts as none.
    private var sliderLift = SliderLiftGuard()
    private var nativeLayer: BarLayerView?
    /// The one-row group picker of the switch. It is opened and closed only here, and every close ends the pause the
    /// picker holds on the return clock (`closePicker`).
    private let groupPicker: BarGroupPickerPanel
    /// Whether the edit grid has faded in already in this edit session. The flag follows the edit session and not
    /// the layer, since the bar is rebuilt inside a session: only the first edit layer of a session fades the
    /// grid in. It is put back to false when a layer with no editor is shown, which ends the session.
    private var editGridHasFaded = false
    /// Whether the pointer was on the bar at the last tick. The change of the answer, not every tick, is
    /// what pauses and resumes the return of a temporary view.
    private var pointerOnBar = false
    /// The bar's design width in points: the width its layout is built at, which is the real width of the row over
    /// the scale. The coordinator sets it when the row or the scale changes, and a layer is built with it.
    var barWidth: CGFloat
    /// The bar's design height in points: the height its layout is built at, which is the real height over the
    /// scale. The coordinator sets it with `barWidth`, and a layer is built with it.
    var barHeight: CGFloat
    /// The scale the bar is drawn at. The coordinator sets it with the sizes, and the group picker is drawn at it too.
    var barScale = BarScale.full

    /// The bar starts on the main view the config names, which is the group it returns to: the Default Group, and
    /// the first group when the file names none or names a group it no longer has. The view
    /// on screen is never saved, so the launch state is never a temporary one.
    ///
    /// `clock` is the second the auto-return runs with, system uptime unless the caller gives another.
    init(
        config service: ConfigService, edit: EditModeController, panel: BarPanelController,
        barWidth: CGFloat, barHeight: CGFloat, makeContext: @escaping () -> BarItemContext,
        onSelectAccepted: @escaping () -> Void,
        isScriptRunning: @escaping () -> Bool = { false },
        clock: @escaping () -> TimeInterval = { ProcessInfo.processInfo.systemUptime }
    ) {
        self.config = service
        self.edit = edit
        self.panel = panel
        self.makeContext = makeContext
        self.barWidth = barWidth
        self.barHeight = barHeight
        self.onSelectAccepted = onSelectAccepted
        self.isScriptRunning = isScriptRunning
        self.clock = clock
        groupPicker = BarGroupPickerPanel(clock: clock)
        // Built into a local first: the init runs before the other properties exist, so the views are read straight
        // from the config the launch flow left, and the bar starts on their main view.
        let startViews = BarViews(document: service.config, frontBundleID: nil)
        views = startViews
        modeState = GroupModeState(selected: startViews.main)
    }

    /// The view on screen now: the selected view, or, while fn is held, the view that holding fn
    /// shows: the chosen group, or the next view. It may be the app view.
    var visibleView: GroupID {
        modeState.visible(in: views.ids, choice: views.fnHold)
    }

    /// The group on screen now, which is always a group of the file: the visible view, or the group the Edit Bar works
    /// on while the app view shows. The Edit Bar starts on it, and the bar's items come from it.
    var visibleGroup: GroupID {
        views.group(for: visibleView)
    }

    /// The view the menu marks as chosen: the selected view, or the first view when the selected one left the list.
    /// It may be the app view.
    var selectedGroup: GroupID {
        modeState.effectiveSelected(in: views.ids)
    }

    /// The preset of the app in front, which is the content of the app view, or nil when no app with a preset is in
    /// front.
    var appViewPreset: AppPreset? {
        views.app
    }

    /// Whether the view `id` is on the bar's switch, by the rule of `BarViews.lists(_:)`. The status menu asks the
    /// same rule (`AppCoordinator.selectGroup`), so both places read one rule.
    func lists(_ id: GroupID) -> Bool {
        views.lists(id)
    }

    /// How many items of the layer did not fit the bar, and zero before the first layer is built. An app view drops
    /// none, since its overflow turns into pages (`LiveBarRule.droppedCount`).
    var droppedCount: Int {
        LiveBarRule.droppedCount(
            layerDropped: nativeLayer?.droppedCount ?? 0, drawsAppView: shownAppView != nil)
    }

    /// The items the menu talks about: the draft's items while the bar is edited, the page of the app view while it is
    /// on screen, and the items of the group on screen otherwise, each as the bar draws it.
    var shownItems: [BarItem] {
        shownAppView?.items ?? groupDrawing()?.items ?? []
    }

    /// Builds what the bar shows for the view on screen, at the current width. In edit mode it shows the draft, and an
    /// app view on screen shows its page. The group switch is drawn after the items whenever the bar has two or more
    /// views.
    ///
    /// Edit mode starts and ends through here, so the hover labels follow it: they are off while the bar is edited.
    /// Every rebuild builds a new layer, so no layer keeps the words or the More of another view.
    func rebuildBar() {
        // The views follow the config before anything is drawn, so a config that changed without a refresh (a
        // Functions save, for one) is drawn from the views it has now. A list that did not change does nothing.
        refreshViews()
        // A rebuild follows every adoption of the config, a start or end of Edit Bar, a return and a new row. The
        // picker lists the groups the bar had before, so it closes with the rebuild.
        closePicker()
        // The page follows the view on screen, so a view that is not the one the page was turned on starts on page 1.
        appPage.show(views.key(of: visibleView))
        // No hover labels while the bar is being edited: the overlays take the mouse.
        BarTooltip.shared.isSuppressed = edit.isEditing
        let groupSwitch = liveGroupSwitch()
        if let appView = shownAppView {
            showNativeLayer(.appView(appView), editor: nil, groupSwitch: groupSwitch)
            return
        }
        guard let drawing = groupDrawing() else {
            // The visible group is always one of the config's groups, so this does not happen. It is logged, and
            // the bar shows no items rather than a group that is not there.
            let shown = visibleGroup
            Log.app.error("The bar has no group \(shown.rawValue) to show")
            showNativeLayer(.empty, editor: nil, groupSwitch: groupSwitch)
            return
        }
        let editor: EditBarDelegate? = edit.isEditing ? edit : nil
        showNativeLayer(.group(drawing), editor: editor, groupSwitch: groupSwitch)
    }

    /// A tap on the on-bar group switch shows the view `id`. A tap does nothing while fn is held:
    /// fn already decides the view on screen, so the switch has nothing to add. The guard is here and not
    /// in `select`, so the menu keeps working under fn. A view that is not on the list is ignored: the
    /// app view is on the list while an app with a preset is in front, or while a group of the file holds its id.
    func switchToGroup(_ id: GroupID) {
        guard modeState.acceptsSwitchPress else { return }
        // The app view is on the list while an app with a preset is in front or a group of the file holds its id, so
        // a switch to it with neither goes nowhere: it would otherwise stay selected, and show when that app comes to
        // the front later.
        guard id != GroupID.appView || lists(id) else { return }
        select(id)
    }

    /// Shows the group `id`. While editing, the group changes only in the edit popup, so nothing else
    /// runs: `onSelectAccepted` waits for a choice the bar takes. The auto-return clock follows the new
    /// group, so a switch to another group starts the countdown of the view the bar now shows.
    func select(_ id: GroupID) {
        guard !edit.isEditing else { return }
        modeState.select(id)
        syncReturn()
        onSelectAccepted()
        rebuildBar()
    }

    /// The mirror's switch goes to the first group. The mirror is unreachable, so this is not
    /// reached today.
    func selectFirstGroup() {
        guard let first = views.groupIDs.first else { return }
        select(first)
    }

    /// Holding fn shows the view its choice names. The bar is rebuilt only when the visible view changes, and
    /// the countdown line is refreshed otherwise, since fn holds the return while it is held and starts it
    /// again in full once fn is released.
    func setFnHeld(_ held: Bool) {
        let before = visibleView
        // fn shows its own view, and the picker has nothing to add to that: holding fn closes an open picker.
        if held {
            closePicker()
        }
        modeState.setFnHeld(held, now: clock())
        // While editing, fn only updates the state. The bar keeps the group of the popup until edit
        // mode ends.
        guard !edit.isEditing, visibleView != before else {
            refreshCountdown()
            return
        }
        rebuildBar()
    }

    /// A change of the draft: the bar's views follow the draft in place, so a drag keeps its views. The draft is
    /// drawn the way the bar draws it, so a copy's compact row is the row the Edit Bar's fit checks read
    /// (`GroupDrawing`).
    func repositionToDraft() {
        nativeLayer?.reposition(items: groupDrawing()?.items ?? [], animated: true)
    }

    /// The Edit Bar opens or closes, which holds the return of a temporary view while the user works in
    /// it, and starts it again in full once it is open no longer.
    func setEditing(_ on: Bool) {
        // The Edit Bar takes the bar over, so an open picker closes when editing starts.
        if on {
            closePicker()
        }
        modeState.setEditing(on, now: clock())
    }

    /// Edit mode ended on the group `id`: the bar shows that group, unless fn is held and the
    /// holding-fn choice names another view. That view stays on screen until fn is let go. The
    /// edit pause of the auto-return clock ends before the new group is taken and the clock is
    /// brought in step. The views are brought in step first, so an app change during the edit
    /// takes effect when the edit ends.
    func editEnded(on id: GroupID) {
        modeState.setEditing(false, now: clock())
        refreshViews()
        modeState.show(id, in: views.ids, choice: views.fnHold)
        syncReturn()
        rebuildBar()
    }

    /// Settings wrote the config: the auto-return clock takes the policy the config holds now, and the bar is drawn
    /// again from the config, so the pin shows the main view the config names. This is also right
    /// during Edit Bar, where the editing pause holds the clock, and the end of the edit brings it in step again.
    func settingsChanged() {
        refreshViews()
        syncReturn()
        rebuildBar()
    }

    /// The app in front is now `bundleID`, as the app tracker reports it, and `runningName` is the name that app
    /// reports for itself, or nil when none is reported. The views are rebuilt for it, and the view state follows
    /// them: a view the new list no longer holds goes to its main view, and a kept view stays. While the Edit Bar is
    /// open only the state follows the app, and the draft stays on the bar until the edit ends. The picker closes with
    /// the rebuild, since it lists the groups the bar had before. Touchbara in front changes nothing.
    func frontAppChanged(_ bundleID: String?, runningName: String?) {
        guard FrontAppChange.changesViews(bundleID: bundleID, ownBundleID: ownBundleID) else { return }
        frontBundleID = bundleID
        frontRunningName = runningName
        refreshViews()
        guard !edit.isEditing else { return }
        rebuildBar()
    }

    /// The pin at the right end of the bar: it pins the view on screen for the app in front, which writes config.json
    /// through the owner, the one writer of the file. Every app has its own pin, the app with no preset too. A filled
    /// pin does nothing, since the view on screen is already the main view, and so does a pin with no app known, which
    /// is disabled. A view the app in front may not pin (a copy of another app) is greyed and does nothing either. The
    /// pin is inert while the bar is edited. The decision is `PinRule.allowedPress`, and the pin never writes the whole
    /// bar's main view.
    func pinPressed() {
        guard !edit.isEditing else { return }
        let decision = PinRule.allowedPress(
            shown: visibleView, main: views.main, bundleID: views.appKey, groups: config.config.groups)
        switch decision {
        case .nothing:
            refreshCountdown()
        case .pin(let view, let bundleID):
            logPin(config.pin(view, appKey: bundleID))
            // The pin only replaces the views: the bar goes to the view it pinned, so no view change is due.
            replaceViews(with: freshViews)
            modeState.show(view, in: views.ids, choice: views.fnHold)
            syncReturn()
            rebuildBar()
        }
    }

    /// A press on a view of the bar, which the auto-return counts as the press says. While Edit Bar is open
    /// or fn is held a press counts nothing and nothing returns, and the release of a slider is the one press
    /// that still acts: the finger left the slider whatever else holds the bar, so only the slider pause ends
    /// there and the pause that is left keeps holding the countdown. A press that reaches the click limit
    /// sends the view back to the main one.
    func registerPress(_ press: BarPress) {
        // A press on a slider is a press of its own, so it ends a swallow that a view change left for an earlier drag.
        if case .sliderDown = press {
            sliderLift.sliderPressed()
        }
        guard !edit.isEditing, !modeState.isFnHeld else {
            letGoSlider(on: press)
            return
        }
        // A press on the bar closes an open picker before the press counts, so the return clock sees the picker's
        // pause end first. A mouse press has closed the picker already, at its button down.
        closePicker()
        switch press {
        case .counted:
            redraw(modeState.pressed(counted: true, main: views.main, in: views.ids, now: clock()))
        case .uncounted:
            redraw(modeState.pressed(counted: false, main: views.main, in: views.ids, now: clock()))
        case .sliderDown:
            modeState.sliderPressed(now: clock())
            refreshCountdown()
        case .sliderUp:
            redraw(releaseSlider())
        }
    }

    /// A finger left a slider while fn or the Edit Bar holds the bar: only the slider pause ends, and no press counts.
    private func letGoSlider(on press: BarPress) {
        guard case .sliderUp = press else { return }
        modeState.sliderLetGo(now: clock())
    }

    /// A finger left a slider with the bar free. The lift of a slider that a view change let go counts as no press, so
    /// the finger only ends the drag, and nothing is counted or returned.
    private func releaseSlider() -> ReturnOutcome {
        guard sliderLift.sliderLifted() else { return .stay }
        return modeState.sliderReleased(main: views.main, in: views.ids, now: clock())
    }

    /// The bar is hidden, by a full screen window, sleep or a lock: a temporary view goes back to the main
    /// view at once, with no countdown left to run behind the hidden bar.
    func endTemporaryView() {
        // The picker is a window of its own, so it closes with the bar and never stays on the screen behind it.
        closePicker()
        modeState.returnToMain(main: views.main, in: views.ids)
        rebuildBar()
    }

    /// The hold or the right click on the switch asks for the picker. It opens with three or more groups, with fn up
    /// and the Edit Bar off (`GroupPicker.canOpen`), beside the switch on the display the layer reports. While it is
    /// open it holds the return clock, and the countdown line shows that hold.
    private func openPicker(anchor: CGRect, display: CGRect) {
        let canOpen = GroupPicker.canOpen(
            groupCount: views.groupIDs.count, isFnHeld: modeState.isFnHeld, isEditing: edit.isEditing)
        guard canOpen else { return }
        // The picker lists the groups only, so no row is current while the app view shows.
        let entries = GroupPicker.entries(groups: config.config.groups, current: visibleView)
        let opened = groupPicker.open(
            entries: entries, anchor: anchor, display: display, scale: barScale,
            onChoose: { [weak self] id in self?.chooseFromPicker(id) },
            onDismiss: { [weak self] in self?.pickerDismissed() })
        guard opened else { return }
        modeState.setPickerOpen(true, now: clock())
        refreshCountdown()
    }

    /// A tile of the open picker was chosen: the picker closes, and the bar shows that group as a tap on the switch does.
    private func chooseFromPicker(_ id: GroupID) {
        closePicker()
        makeContext().actions.perform(.switchGroup(id))
    }

    /// The picker closed without a choice: Esc, a press outside it, or five seconds without input.
    private func pickerDismissed() {
        closePicker()
        refreshCountdown()
    }

    /// Takes the picker off the screen if it is open, and ends the pause it holds on the return clock. Every close
    /// path ends here, since a pause that is never ended would hold every later temporary view for ever.
    private func closePicker() {
        groupPicker.close()
        modeState.setPickerOpen(false, now: clock())
    }

    /// The tick every 0.2 s: the pointer on the bar holds the return while it is there and releases it
    /// once it leaves, and a temporary view whose countdown has run out goes back to the main view now.
    func returnTick() {
        let onBar = panel.containsPointer
        if onBar != pointerOnBar {
            pointerOnBar = onBar
            modeState.setPointerOnBar(onBar, now: clock())
            refreshCountdown()
        }
        if modeState.tick(main: views.main, in: views.ids, now: clock()) == .returnToMain {
            rebuildBar()
        }
    }

    /// Twice a second at most: shows the system's current settings in the bar's controls.
    func refreshControls() {
        nativeLayer?.refreshControls()
    }

    /// The view list the config and the app in front give now. `refreshViews()` compares it with the stored one.
    private var freshViews: BarViews {
        BarViews(document: config.config, frontBundleID: frontBundleID)
    }

    /// Brings the stored view list in step with the config and the app in front. The fresh list is always stored, so
    /// its app key follows the app in front, even when the list is equal. Only a changed list moves the view state:
    /// `viewsChanged` sends the view on screen to the new main view when it no longer holds, and a slider that a
    /// finger still holds then has its lift swallowed (`SliderLiftGuard`). A list that did not change keeps the view
    /// state, so a rebuild never lets a held slider go by itself.
    private func refreshViews() {
        let refresh = ViewListRefresh(stored: views, fresh: freshViews)
        let sliderWasHeld = modeState.returnTimer.pauses.contains(.slider)
        let old = replaceViews(with: refresh.next)
        guard refresh.movesViewState else { return }
        modeState.viewsChanged(from: old, to: refresh.next, policy: policy, now: clock())
        sliderLift.viewChanged(sliderWasHeld: sliderWasHeld)
    }

    /// Stores `fresh` as the view list and returns the list it replaced. It moves no view state. A pin uses it alone,
    /// since the pin itself takes the bar to the view it pinned, and `refreshViews` uses it alone for an equal list.
    @discardableResult
    private func replaceViews(with fresh: BarViews) -> BarViews {
        let old = views
        views = fresh
        return old
    }

    /// The auto-return settings the config holds now, `bar.returnSeconds` and `bar.returnClicks`. Read each
    /// time, so a settings change reaches the clock at the next `syncReturn()`.
    private var policy: ReturnPolicy {
        ReturnPolicy(config.config)
    }

    /// Brings the auto-return clock in step with the main view, the config's groups and the policy: a
    /// changed policy acts at once, a temporary view is started, which leaves a run already going on alone,
    /// and the main view ends the run, since it has nothing to return.
    private func syncReturn() {
        modeState.sync(main: views.main, in: views.ids, policy: policy, now: clock())
    }

    /// The group the bar draws now, as the group holds its items. While the bar is edited it is the group the open
    /// session holds, since the popup may show a copy that the config does not hold yet. Otherwise it is the group on
    /// screen. Nil when the config holds no group with the visible id, or when no session is open while editing.
    private var shownGroup: BarGroup? {
        guard edit.isEditing else {
            return config.config.groups.first { $0.id == visibleGroup }
        }
        guard let session = edit.session else { return nil }
        return session.resultingConfig.groups.first { $0.id == session.layer }
    }

    /// What the bar draws of the group on screen, or of the draft while the bar is edited, at the bar's width: the
    /// items, and the words and kept titles of its buttons (`GroupDrawing`). Nil when there is no such group.
    private func groupDrawing() -> GroupDrawing? {
        guard let group = shownGroup else { return nil }
        return GroupDrawing(group: group, width: barWidth)
    }

    /// The app view as the bar draws it now, on its page at the bar's width: nil while the bar is edited, and when the
    /// app view is not on screen.
    private var shownAppView: AppViewContent? {
        AppViewContent.drawn(
            isEditing: edit.isEditing, isAppViewShown: visibleView == GroupID.appView, preset: appViewPreset,
            width: barWidth, page: appPage.page)
    }

    /// The More of the app view was pressed: the next page of the app view. The view is read when the press comes,
    /// not when the More was built, so a press turns the page only while the bar draws the app view, not while it
    /// is edited.
    private func turnPage() {
        guard shownAppView != nil else { return }
        appPage.turn()
        rebuildBar()
    }

    /// The group switch the layer draws. While the Edit Bar is open, a switch the session reserved no room for is not
    /// drawn, so an app view that comes to the front during the edit adds none (`LiveBarRule.allowsSwitch`).
    private func liveGroupSwitch() -> GroupSwitch? {
        guard LiveBarRule.allowsSwitch(isEditing: edit.isEditing, sessionDrawsSwitch: edit.drawsGroupSwitch)
        else {
            return nil
        }
        return nextGroupSwitch()
    }

    /// The switch that leads to the view after the visible one. Nil with one view, where there is nothing to switch
    /// to. The app view's switch names the app in front. A group's target comes from the config's own groups, and a
    /// target that is missing is logged and gets no switch.
    private func nextGroupSwitch() -> GroupSwitch? {
        guard let next = modeState.nextGroup(in: views.ids) else { return nil }
        if next == GroupID.appView {
            return appViewSwitch()
        }
        switch GroupTarget.resolve(next, in: config.config.groups) {
        case .found(let group):
            return GroupSwitch(
                target: group, showsChevron: GroupPicker.isAvailable(groupCount: views.groupIDs.count))
        case .missing(let message):
            Log.app.error("\(message)")
            return nil
        }
    }

    /// The switch that leads to the app view of the app in front: the app's name and icon, with the picker's chevron
    /// where the group switch shows one.
    private func appViewSwitch() -> GroupSwitch? {
        guard let app = appViewPreset else { return nil }
        var appSwitch = GroupSwitch(appName: app.name, bundleID: app.bundleID)
        appSwitch.showsChevron = GroupPicker.isAvailable(groupCount: views.groupIDs.count)
        return appSwitch
    }

    /// Puts a native layer in the bar at the design width and height. With an editor the group is in edit mode, and the
    /// grid fades in on that layer, once per edit session. The context is made here, so each layer's presses come back
    /// to this object. `content` gives the layer its items, and the words, kept titles and More its buttons read.
    private func showNativeLayer(
        _ content: LayerContent, editor: EditBarDelegate?, groupSwitch: GroupSwitch?
    ) {
        // The grid fades in once per edit session, not once per layer: the first edit layer of a session fades
        // the slats in, and a layer built later in the same session shows them at once, so a rebuild in that
        // session does not blink the grid. A layer with no editor ends the session, so the next edit layer of
        // the next session fades in again.
        let fadesInGridSlats = editor != nil && !editGridHasFaded
        var context = makeContext()
        context.onPress = { [weak self] press in self?.registerPress(press) }
        context.onPin = { [weak self] in self?.pinPressed() }
        context.onMore = { [weak self] in self?.turnPage() }
        context.help = content.help
        context.keptTitles = content.keptTitles
        context.moreID = content.moreID
        // The app command buttons read Herdr's keys file and each app once per bar build. Each app command takes its id
        // and symbol from its preset before the layout places the items, which it places by the width each item holds.
        context.appCommands.readForBar()
        let shown = content.items.map(context.appCommands.resolved)
        applyAppCommandWords(shown, to: &context)
        let layer = BarLayerView(
            items: shown, width: barWidth, height: barHeight, context: context,
            editor: editor, groupSwitch: groupSwitch, pin: makePin(groupSwitch: groupSwitch),
            fadesInGridSlats: fadesInGridSlats)
        layer.onOpenPicker = { [weak self] anchor, display in
            self?.openPicker(anchor: anchor, display: display)
        }
        editGridHasFaded = editor != nil
        nativeLayer = layer
        panel.setContent(layer, designSize: CGSize(width: barWidth, height: barHeight))
        layer.showCountdown(countdownLine())
    }

    /// Gives each app command button of the layer its words: its help in its app, which is its tooltip and its Settings
    /// detail, such as "Split side by side in Herdr". The other items keep the words the layer already has.
    private func applyAppCommandWords(_ items: [BarItem], to context: inout BarItemContext) {
        for item in items {
            if let words = context.appCommands.help(for: item) {
                context.help[item.id] = words
            }
        }
    }

    /// The pin of a layer, and nil on a bar with no group switch, where the right end block has no pin.
    /// The pin is on when the view on screen is the main view the bar returns to for the app in front, and says the
    /// name of the view it would pin and of that app. With no app known it is disabled. A view the app in front may not
    /// pin is greyed, and its tooltip says why (`PinRule.restriction`).
    private func makePin(groupSwitch: GroupSwitch?) -> BarPin? {
        guard groupSwitch != nil else { return nil }
        let shown = visibleView
        let appName = PinRule.appName(
            bundleID: views.appKey, preset: views.app, runningName: frontRunningName)
        let name = PinRule.viewName(of: shown, in: config.config.groups, preset: appViewPreset)
        let restriction = PinRule.restriction(shown: shown, in: config.config.groups, bundleID: views.appKey)
        let look = PinLook(
            viewName: name.text, isOn: shown == views.main, appName: appName, isPlural: name.isPlural,
            restriction: restriction)
        return BarPin(look: look)
    }

    /// The script side changed: the switch, an approval, or a run began or ended. The bar is built again, so the dimmed
    /// states, the tooltips and the running line follow at once.
    func scriptsChanged() {
        rebuildBar()
    }

    /// Shows the line in the layer on screen now. While a script runs, it is the full line that does not move.
    /// Otherwise it shows how long is left of the return time, and it is hidden when the clock is not running or the
    /// bar has no pin.
    private func refreshCountdown() {
        nativeLayer?.showCountdown(countdownLine())
    }

    /// The line the bar draws now: the full running line while a run is held, otherwise the return countdown.
    private func countdownLine() -> ReturnCountdown? {
        ScriptButtonLook.countdownLine(
            runHeld: isScriptRunning(), returnCountdown: modeState.returnTimer.countdown(at: clock()))
    }

    /// What a press left on screen: the bar goes back to the main view once the press returned it, and
    /// only the countdown line is refreshed while the view stays.
    private func redraw(_ outcome: ReturnOutcome) {
        if outcome == .returnToMain {
            rebuildBar()
        } else {
            refreshCountdown()
        }
    }

    /// What a pin did, in the log: a pin the owner keeps in memory for this run only says why, and a pin
    /// the owner refused says its reason. A pin that was written, and one that was already the main view,
    /// are silent, since nothing is left for the user to act on.
    private func logPin(_ outcome: ConfigUpdateOutcome) {
        switch outcome {
        case .written, .unchanged:
            break
        case .heldInMemory(let reason):
            Log.app.notice("The pin lasts for this run only: \(self.holdWords(reason), privacy: .public)")
        case .refused(let message):
            Log.app.error("\(message)")
        }
    }

    /// Why a pin was kept in memory, in words: the plain reason a case carries, and one line for each case
    /// that carries none of its own.
    private func holdWords(_ reason: ConfigHoldReason) -> String {
        switch reason {
        case .blocked(let message):
            return message
        case .fileUnusable(let message):
            return message
        case .fileHasWarnings:
            return "the file holds a value a write would drop"
        case .fileChanged:
            return "the file is not what it was when the app started"
        case .unreadable(let message):
            return message
        case .writeFailed(let message):
            return message
        }
    }
}
