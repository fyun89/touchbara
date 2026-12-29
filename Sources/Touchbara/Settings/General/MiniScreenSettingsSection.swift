import AppKit
import TouchbaraCore
import TouchbaraSystem

/// The Mini screen row of the General tab, in two lines: the checkbox "Show mini screen", the caption "Side" and the
/// pop-up that chooses where the map sits, and below them the two opacity sliders, the map's ground and the
/// fill of each window outline, each with its caption and the percent it reads as. The pop-up and both
/// sliders are dimmed while the box is off, since there is then no map to place on a side and no map to fade.
/// The row reads and writes the mini screen store itself, as `NudgerPreference` reads the user defaults, and
/// posts `.miniScreenSettingChanged` after every change, which the mini screen controller observes and shows, and
/// which this row observes as well, so a change takes effect at once with no Apply and the row shows what the
/// status menu did while the tab is open. A control keeps its target only weakly, so the tab holds this
/// object for the life of the tab. Main thread only.
final class MiniScreenSettingsSection: NSObject, SettingsSection {
    /// The words of the row: the title of the checkbox, which is also the name VoiceOver reads for it, the
    /// captions in front of the pop-up and of the two sliders, and the names of the settings the pop-up and
    /// the two sliders change, since a control reads as the value it shows alone.
    private enum Words {
        static let checkboxTitle = "Show mini screen"
        static let sideCaption = "Side"
        static let sidePopUpLabel = "Mini screen side"
        static let mapCaption = "Map opacity"
        static let windowCaption = "Window opacity"
        static let mapSliderLabel = "Mini screen map opacity"
        static let windowSliderLabel = "Mini screen window opacity"
    }

    /// The sides the pop-up lists, in the order it shows them: Right, then Left. `MiniScreenSide` keeps no order
    /// of its own, so the row names them. The raw text of a side is the title of its item and the text the
    /// store holds.
    private static let sides: [MiniScreenSide] = [MiniScreenSide.right, MiniScreenSide.left]

    /// The space between the controls of the row and between its two lines: 8 pt, as the General form keeps
    /// between a control and the words beside it.
    private static let gap: CGFloat = 8

    /// The space the pop-up keeps after itself, added to the gap: 20 pt in all stand between the pop-up and
    /// the two captions, so the sliders and their captions read as one block of their own.
    private static let opacityGap: CGFloat = 12

    /// The width of each opacity slider, in points: the same 200 pt the Classic opacity slider of the
    /// Appearance tab is drawn at, since the two offer the same steps.
    private static let sliderWidth: CGFloat = 200

    /// The width and the point size of each value text: 52 pt, as wide as "100 %" and no wider, in monospaced
    /// digits, so the number never pushes the row as it changes.
    private static let valueWidth: CGFloat = 52
    private static let valuePointSize: CGFloat = 13

    /// The saved mini screen settings the row reads before every change and writes back after it. The row keeps
    /// no copy of them, since the panel grip and the status menu change the width and the shown state while
    /// the tab is open.
    private let store: any MiniScreenPreferenceStore

    /// The row's view: the two lines of controls in one grid, added in this order, which is the tab order:
    /// the checkbox, the caption, the pop-up, the map caption, the map slider and its value on the first
    /// line, and the window caption, the window slider and its value on the second, under the same columns.
    let view: NSView

    /// The checkbox that turns the mini screen on and off.
    private let showBox = NSButton(checkboxWithTitle: Words.checkboxTitle, target: nil, action: nil)
    /// The caption in front of the pop-up. It is not an accessible element, since the pop-up names the
    /// setting itself.
    private let sideCaption = NSTextField(labelWithString: Words.sideCaption)
    /// The pop-up that chooses the side the map sits on. It is dimmed while the mini screen is off.
    private let sidePopUp = NSPopUpButton(frame: .zero, pullsDown: false)
    /// The caption in front of the map opacity slider. It is not an accessible element, since the slider
    /// names the setting itself and says its value in words.
    private let mapCaption = NSTextField(labelWithString: Words.mapCaption)
    /// The caption in front of the window opacity slider, and out of the VoiceOver order as the others are.
    private let windowCaption = NSTextField(labelWithString: Words.windowCaption)
    /// The slider of the map's ground opacity, on `OpacityScale`'s range with a tick on every step and only
    /// tick values. It is dimmed while the mini screen is off.
    private let mapSlider = NSSlider(frame: .zero)
    /// The slider of the window outline fill's opacity, on the same scale and dimmed with the map slider.
    private let windowSlider = NSSlider(frame: .zero)
    /// The percent the map opacity slider reads as, right aligned in monospaced digits, so the number never
    /// pushes the row. It is not an accessible element, since the slider says the same value in words.
    private let mapValue = NSTextField(labelWithString: "")
    /// The percent the window opacity slider reads as, drawn like the map's.
    private let windowValue = NSTextField(labelWithString: "")

    /// The token of the observer that shows a saved setting at once: the row calls `reload()` when
    /// `.miniScreenSettingChanged` is posted, which the status menu posts when it turns the mini screen on or off
    /// and which `reportChange()` posts after a change of this row. A change of this row comes back to the
    /// row that way, which is harmless, since every handler saves before it posts and `reload()` only reads
    /// the store and sets control state, and setting a control sends no action, so the reload ends and no
    /// change comes back out of it. The observer is removed in `deinit`.
    private var settingObserver: NSObjectProtocol?

    /// Builds the row over `store`, which by default is the store of the app's user defaults, the one the
    /// status menu and the mini screen read and write. The controls are wired, the pop-up is filled, the row
    /// shows what the store holds right away, so it is right before its first display and not only when the
    /// tab appears, and the row watches the settings centre for a later change.
    init(store: any MiniScreenPreferenceStore = UserDefaultsMiniScreenStore(defaults: UserDefaults.standard))
    {
        self.store = store
        let firstLine: [NSView] = [showBox, sideCaption, sidePopUp, mapCaption, mapSlider, mapValue]
        let secondLine: [NSView] = [
            NSGridCell.emptyContentView, NSGridCell.emptyContentView, NSGridCell.emptyContentView,
            windowCaption, windowSlider, windowValue
        ]
        let grid = NSGridView(views: [firstLine, secondLine])
        grid.columnSpacing = Self.gap
        grid.rowSpacing = Self.gap
        view = grid
        super.init()
        placeCells(grid)
        configureControls()
        addSideItems()
        reload()
        settingObserver = NotificationCenter.default.addObserver(
            forName: .miniScreenSettingChanged, object: nil, queue: .main
        ) { [weak self] _ in
            self?.reload()
        }
    }

    /// Stops watching the settings centre: the observer is taken off it and let go.
    deinit {
        if let settingObserver {
            NotificationCenter.default.removeObserver(settingObserver)
        }
    }

    /// Places the cells of `grid`: both lines centred on each other, each caption and each slider leading in
    /// its column, so the two sliders and the two values line up under each other and no extra constraint is
    /// needed, and each value trailing in its own column. The two captions share the caption column, which is
    /// what makes the two lines line up.
    private func placeCells(_ grid: NSGridView) {
        for line in 0..<2 {
            grid.row(at: line).yPlacement = NSGridCell.Placement.center
        }
        grid.column(at: 2).trailingPadding = Self.opacityGap
        grid.column(at: 3).xPlacement = NSGridCell.Placement.leading
        grid.column(at: 4).xPlacement = NSGridCell.Placement.leading
        grid.column(at: 5).xPlacement = NSGridCell.Placement.trailing
    }

    /// Shows what the store holds: the checkbox ticked or unticked with the saved setting, the pop-up on the
    /// saved side, and both sliders on their saved opacity with the percent and the spoken value beside each
    /// of them, with the three controls dimmed while the box is off. The row calls it when
    /// `.miniScreenSettingChanged` is posted, which the status menu posts when it turns the mini screen on or off
    /// and which the row posts after a change of its own, so the row is never stale while the tab is open.
    /// The tab calls it when it appears too. Nothing is written here, and a value set in a control sends no
    /// action.
    func reload() {
        let preferences = store.load()
        showBox.state = preferences.isEnabled ? .on : .off
        selectSide(preferences.side)
        showOpacity(preferences.mapOpacity, on: mapSlider, as: mapValue)
        showOpacity(preferences.windowOpacity, on: windowSlider, as: windowValue)
        setControlsEnabled(preferences.isEnabled)
    }

    /// Wires the controls to their answers, gives the captions and the two value texts the look of words that
    /// are read and not reached, names the controls for VoiceOver, and sizes the two sliders and the two
    /// value texts.
    private func configureControls() {
        showBox.target = self
        showBox.action = #selector(showBoxChanged)
        showBox.setAccessibilityLabel(Words.checkboxTitle)
        sidePopUp.target = self
        sidePopUp.action = #selector(sidePicked(_:))
        sidePopUp.setAccessibilityLabel(Words.sidePopUpLabel)
        for caption in [sideCaption, mapCaption, windowCaption] {
            configureCaption(caption)
        }
        configureSlider(mapSlider, name: Words.mapSliderLabel, action: #selector(mapSliderChanged(_:)))
        configureSlider(
            windowSlider, name: Words.windowSliderLabel, action: #selector(windowSliderChanged(_:)))
        configureValue(mapValue)
        configureValue(windowValue)
    }

    /// The items of the pop-up: one for each side, in the order `sides` lists them, titled with the text of
    /// the side, which is the text the store saves.
    private func addSideItems() {
        for side in Self.sides {
            sidePopUp.addItem(withTitle: side.rawValue)
        }
    }

    /// The box was ticked or unticked: the store is read, its on or off setting alone is changed and saved,
    /// and the pop-up and both sliders are lit or dimmed with the box. The side, the width, the shown state
    /// and the two opacities come from the store, so they are saved as they are.
    @objc private func showBoxChanged() {
        var preferences = store.load()
        preferences.isEnabled = showBox.state == .on
        store.save(preferences)
        setControlsEnabled(preferences.isEnabled)
        reportChange()
    }

    /// A side picked in the pop-up: the store is read, its side alone is changed and saved, and the change is
    /// reported, so the map moves to the side that was picked.
    @objc private func sidePicked(_ popUp: NSPopUpButton) {
        let shown = popUp.titleOfSelectedItem ?? "nothing"
        guard let side = MiniScreenSide(rawValue: shown) else {
            Log.app.error("The side pop-up shows \(shown), which is no side of the map")
            return
        }
        var preferences = store.load()
        preferences.side = side
        store.save(preferences)
        reportChange()
    }

    /// The map opacity slider moved: the store is read, the map opacity alone is changed to the nearest step
    /// under the value the slider holds and saved, the number beside the slider is set, and the change is
    /// reported, so the ground of the map fades to what was just set while every other setting is saved as it
    /// was.
    @objc private func mapSliderChanged(_ sender: NSSlider) {
        writeOpacity(
            sender.doubleValue, to: \.mapOpacity, fallback: MiniScreenOpacity.defaultMap, on: mapSlider,
            as: mapValue)
    }

    /// The window opacity slider moved: the store is read, the window opacity alone is changed and saved, the
    /// number beside the slider is set, and the change is reported, so the fill of each outline fades to what
    /// was just set while every other setting is saved as it was.
    @objc private func windowSliderChanged(_ sender: NSSlider) {
        writeOpacity(
            sender.doubleValue, to: \.windowOpacity, fallback: MiniScreenOpacity.defaultWindow,
            on: windowSlider,
            as: windowValue)
    }

    /// Writes one opacity setting: the store is read, the setting at `path` takes the nearest step of
    /// `OpacityScale` under the value the slider holds and is saved, the number and the spoken value of
    /// `slider` are set from what was saved, and the change is reported, so the panel shows it at once.
    /// `fallback` stands in for a value that is not a number. Each handler changes only its own setting,
    /// since the store is read before every change, so the row keeps no copy of the saved preferences.
    private func writeOpacity(
        _ opacity: Double, to path: WritableKeyPath<MiniScreenPreferences, Double>, fallback: Double,
        on slider: NSSlider, as value: NSTextField
    ) {
        var preferences = store.load()
        preferences[keyPath: path] = OpacityScale.stepped(opacity, fallback: fallback)
        store.save(preferences)
        showNumber(preferences[keyPath: path], of: slider, as: value)
        reportChange()
    }

    /// Lights or dims the three controls that act on the map: the side pop-up and both opacity sliders
    /// together, since a mini screen that is off has no side to place on a screen and no ground to fade. The
    /// captions and the two numbers keep their look while the controls are dimmed.
    private func setControlsEnabled(_ enabled: Bool) {
        sidePopUp.isEnabled = enabled
        mapSlider.isEnabled = enabled
        windowSlider.isEnabled = enabled
    }

    /// Sets one opacity control to `opacity`: the slider on its value, and the number and the spoken value
    /// beside it. Nothing is written to the store, and setting a control sends no action.
    private func showOpacity(_ opacity: Double, on slider: NSSlider, as value: NSTextField) {
        slider.doubleValue = opacity
        showNumber(opacity, of: slider, as: value)
    }

    /// The number beside a slider: the percent as text in its value text, and the same value in words as the
    /// value VoiceOver reads for the slider, since a spoken percent sign is read as noise.
    private func showNumber(_ opacity: Double, of slider: NSSlider, as value: NSTextField) {
        value.stringValue = OpacityScale.text(opacity)
        slider.setAccessibilityValueDescription(OpacityScale.spokenText(opacity))
    }

    /// Shows `side` in the pop-up: the item whose title is the text the store holds for it. A side with no
    /// item is reported as an error rather than passed over, since it would leave the row showing no saved
    /// setting.
    private func selectSide(_ side: MiniScreenSide) {
        guard let index = sidePopUp.itemArray.firstIndex(where: { $0.title == side.rawValue }) else {
            Log.app.error("The side pop-up holds no item for the side \(side.rawValue)")
            return
        }
        sidePopUp.selectItem(at: index)
    }

    /// Tells the app that a saved setting changed: the notification the mini screen controller and this row
    /// observe, which read the store again and show what it holds.
    private func reportChange() {
        NotificationCenter.default.post(name: .miniScreenSettingChanged, object: nil)
    }

    /// One caption of the row, in the secondary colour and out of the VoiceOver order, since the control
    /// beside it names the setting itself and says its value.
    private func configureCaption(_ caption: NSTextField) {
        caption.textColor = .secondaryLabelColor
        caption.setAccessibilityElement(false)
    }

    /// One opacity slider: `OpacityScale`'s range from end to end, a tick on every step and only tick values,
    /// so its value only ever lands on a step, continuous while it is dragged, 200 pt wide, wired to
    /// `action`, and named for VoiceOver by `name`.
    private func configureSlider(_ slider: NSSlider, name: String, action: Selector) {
        slider.minValue = OpacityScale.range.lowerBound
        slider.maxValue = OpacityScale.range.upperBound
        slider.numberOfTickMarks = OpacityScale.tickCount
        slider.allowsTickMarkValuesOnly = true
        slider.isContinuous = true
        slider.target = self
        slider.action = action
        slider.setAccessibilityLabel(name)
        slider.widthAnchor.constraint(equalToConstant: Self.sliderWidth).isActive = true
    }

    /// One value text: right aligned, in monospaced digits so the number never pushes the row as it changes,
    /// 52 pt wide, in the label colour, and out of the VoiceOver order, since the slider says the same value
    /// in words.
    private func configureValue(_ value: NSTextField) {
        value.alignment = .right
        value.font = NSFont.monospacedDigitSystemFont(ofSize: Self.valuePointSize, weight: .regular)
        value.widthAnchor.constraint(equalToConstant: Self.valueWidth).isActive = true
        value.textColor = .labelColor
        value.setAccessibilityElement(false)
    }
}
