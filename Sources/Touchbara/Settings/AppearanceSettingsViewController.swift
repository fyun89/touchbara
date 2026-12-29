import AppKit
import TouchbaraCore

/// The Appearance tab: the look of the bar, edited as a draft. Every control reads and writes `draft`, the
/// preview draws the draft, and the bar takes a change only when Apply is pressed, so Revert can throw
/// a change away and Restore Defaults can put the defaults in without writing anything. The tab reads the
/// state of the config file again when the window becomes key and before every Apply, so a file that broke
/// while the tab was open switches every control off at once. Main thread only.
final class AppearanceSettingsViewController: NSViewController {
    /// What the tab takes from the app: the look the bar shows, why the config file cannot be used, and the
    /// way to apply a look. The tab never touches the config owner.
    private let host: AppearanceSettingsHost

    /// The look the tab edits: the look the bar shows, the look the controls hold, and whether the two
    /// differ. Nothing reaches the bar until Apply.
    private(set) var draft: AppearanceDraft

    /// The tint the tint well holds while the draft has no tint, so lifting "No tint" brings the tint back
    /// instead of losing it. It starts at the tint of the draft, or at the tint the tab offers when the look
    /// has none.
    private var lastTint: HexColor

    /// The line to show under the buttons after an Apply, or nil when there is nothing to say. Every change
    /// of the draft clears it, since it speaks of an Apply and not of the draft that is edited now.
    private var applyLine: String?

    /// The observer of the window becoming key, held here and taken off when the view goes away.
    private var keyWindowObserver: NSObjectProtocol?

    /// The tint the tab offers when the look has none: a blue of the app's own, so the same tint shows in a
    /// light window and in a dark one.
    private static let offeredTint = HexColor(red: 0x5B, green: 0x8D, blue: 0xEF)

    /// "Classic Bar": the radio of the solid colour style. Its own controls are on only while it is the
    /// chosen style, and both style branches are kept, so the values of the other style come back with it.
    let classicRadio = NSButton(radioButtonWithTitle: "Classic Bar", target: nil, action: nil)

    /// The Classic colour: a colour well in the minimal style, 44 by 24, which the colour panel edits.
    let classicWell = NSColorWell(frame: .zero)

    /// The Classic opacity: a slider from 0.3 to 1 with a tick on every five percent step and only tick
    /// values, so the value only ever lands on a step.
    let opacitySlider = NSSlider(frame: .zero)

    /// The value of the opacity as "85 %": 52 pt wide, right aligned and in monospaced digits, so the number
    /// does not push the row as it changes.
    let opacityValueLabel = NSTextField(labelWithString: "")

    /// "Liquid Glass *": the radio of the glass style. The asterisk names the footnote at the bottom
    /// of the tab.
    let glassRadio = NSButton(radioButtonWithTitle: "Liquid Glass *", target: nil, action: nil)

    /// The tint of the glass: a colour well in the minimal style, off while "No tint" is ticked.
    let tintWell = NSColorWell(frame: .zero)

    /// "No tint": glass without a tint. Ticked, the draft holds no tint and the tint well is off.
    let noTintCheck = NSButton(checkboxWithTitle: "No tint", target: nil, action: nil)

    /// "Show labels": the button labels of the bar, which say what "off" does beside them.
    let labelsCheck = NSButton(checkboxWithTitle: "Show labels", target: nil, action: nil)

    /// The preview of the draft: the bar's own ground and the bar's own buttons over a sample wallpaper. It
    /// is the only feedback while the bar is hidden, and it shows the draft, not the look of the bar.
    let previewView = AppearancePreviewView()

    /// "Restore Defaults": puts the defaults into the draft, which still needs Apply like any change.
    /// It takes no confirmation, since Revert undoes it.
    let restoreButton = NSButton(title: "Restore Defaults", target: nil, action: nil)

    /// "Revert": puts the draft back to the look of the bar. On only while the two differ.
    let revertButton = NSButton(title: "Revert", target: nil, action: nil)

    /// "Apply": writes the draft through the host and gives the bar the new look. It is the default
    /// button on Return, and on only while the draft differs from the look of the bar.
    let applyButton = NSButton(title: "Apply", target: nil, action: nil)

    /// "Open Config Folder": the button of the config line, opening the folder that holds the config file.
    let openFolderButton = NSButton(title: "Open Config Folder", target: nil, action: nil)

    /// The note under the Classic colour, with a triangle, which shows only while the chosen colour is light.
    /// The whole row is hidden, so it takes no room while it says nothing.
    let lightNoteRow = NSStackView()

    /// The line at the top of the tab, which shows only while the config file cannot be used.
    let configRow = NSStackView()

    /// The reason the config file cannot be used, in the system red, the same words the menu shows.
    let configLineLabel = NSTextField(labelWithString: "")

    /// The line under the buttons after an Apply, which shows only while there is a line to say.
    let applyRow = NSStackView()

    /// The words of `AppearanceApplyReport`, in the secondary colour, allowed to wrap at the width of the
    /// rows.
    let applyLineLabel = NSTextField(labelWithString: "")

    /// Builds the tab for `host`: a draft of the look the bar shows, so nothing is edited until a control is
    /// touched, and the tint the tab offers when that look has none.
    init(host: AppearanceSettingsHost) {
        self.host = host
        draft = AppearanceDraft(applied: host.appliedAppearance)
        lastTint = draft.current.glassTint ?? Self.offeredTint
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) {
        fatalError("AppearanceSettingsViewController is created in code only")
    }

    /// Builds the views of the tab, asks the colour panel to leave its own opacity out, so the tab has one
    /// control for the opacity only, and writes the draft into the controls before the first draw.
    override func loadView() {
        NSColorPanel.shared.showsAlpha = false
        buildLayout()
        refresh()
    }

    /// Shows the look the host holds while the draft is clean: a look applied by another route shows here
    /// now. A dirty draft is kept, since it holds a change of the user that Apply has not taken yet.
    override func viewWillAppear() {
        super.viewWillAppear()
        guard !draft.isDirty else { return }
        draft = AppearanceDraft(applied: host.appliedAppearance)
        refresh()
    }

    /// Watches the window from here on: the config file can be edited while the tab is open, so the tab reads
    /// its state again whenever the window comes back to the front.
    override func viewDidAppear() {
        super.viewDidAppear()
        watchKeyWindow()
    }

    /// Stops watching the window, so a window that closed is never asked to refresh.
    override func viewWillDisappear() {
        super.viewWillDisappear()
        removeKeyWindowObserver()
    }

    /// Gives every control its action: each names this class as its target, so a press runs an action of this
    /// tab. The targets are set here and not where the controls are declared, since a property of a class
    /// cannot reach `self` before its initialiser has run.
    func wireActions() {
        classicRadio.target = self
        classicRadio.action = #selector(styleChanged(_:))
        glassRadio.target = self
        glassRadio.action = #selector(styleChanged(_:))
        classicWell.target = self
        classicWell.action = #selector(colourChanged(_:))
        opacitySlider.target = self
        opacitySlider.action = #selector(opacityChanged(_:))
        tintWell.target = self
        tintWell.action = #selector(tintChanged(_:))
        noTintCheck.target = self
        noTintCheck.action = #selector(noTintChanged(_:))
        labelsCheck.target = self
        labelsCheck.action = #selector(labelsChanged(_:))
        restoreButton.target = self
        restoreButton.action = #selector(restoreDefaults(_:))
        revertButton.target = self
        revertButton.action = #selector(revert(_:))
        applyButton.target = self
        applyButton.action = #selector(apply(_:))
        openFolderButton.target = self
        openFolderButton.action = #selector(openConfigFolder(_:))
    }

    /// Writes the draft into every control and then sets what is enabled, the apply line and the config line.
    /// Every control takes its state from the draft and never from the controls, so a refresh runs no action
    /// and can run twice without harm.
    func refresh() {
        writeDraftIntoControls()
        writeEnabledStates()
        writeApplyLine()
        refreshAvailability()
    }

    /// True while the draft differs from the look of the bar, so leaving the tab or closing the window has to
    /// ask what to do with the change. The leave question reads this, on a switch to another tab and when the
    /// window is closed (`SettingsTabViewController+Leaving.swift`).
    var hasUnappliedDraft: Bool {
        draft.isDirty
    }

    /// The line the tab showed under its buttons after the last apply, or nil when there is nothing to say.
    /// After an apply that left the draft dirty, it is the reason the app refused the change, and the app can
    /// read it back to say why it did not go on (a refused apply on the way out).
    var lastApplyLine: String? {
        applyLine
    }

    /// Applies the draft the way the Apply button does, and answers true when the draft is clean afterwards.
    /// A change that was refused leaves the draft dirty, so the answer is false and the question stays up.
    func applyDraft() -> Bool {
        performApply()
        return !draft.isDirty
    }

    /// Throws the pending change away: the draft is back to the look of the bar and clean again.
    func discardDraft() {
        draft.revert()
        refresh()
    }

    /// Watches the window of the tab for becoming key. The observer is held here, and `viewWillDisappear`
    /// takes it off again, so nothing is left watching a window that is gone.
    private func watchKeyWindow() {
        removeKeyWindowObserver()
        guard let window = view.window else { return }
        keyWindowObserver = NotificationCenter.default.addObserver(
            forName: NSWindow.didBecomeKeyNotification, object: window, queue: nil
        ) { [weak self] _ in
            self?.refresh()
        }
    }

    /// Stops watching the window: the observer is taken off the centre and let go.
    private func removeKeyWindowObserver() {
        guard let keyWindowObserver else { return }
        NotificationCenter.default.removeObserver(keyWindowObserver)
        self.keyWindowObserver = nil
    }

    /// Writes the look of the draft into the controls: the two radios, the Classic colour, the tint, "No
    /// tint", the opacity and its text, the words VoiceOver reads for the slider, "Show labels", the
    /// light-colour note and the preview. Setting a control here runs no action, so no change comes back from
    /// a control.
    private func writeDraftIntoControls() {
        let look = draft.current
        classicRadio.state = look.style == .classic ? .on : .off
        glassRadio.state = look.style == .glass ? .on : .off
        classicWell.color = NSColor(hexColor: look.classicColor)
        tintWell.color = NSColor(hexColor: look.glassTint ?? lastTint)
        noTintCheck.state = look.glassTint == nil ? .on : .off
        labelsCheck.state = look.labels ? .on : .off
        writeOpacity(look.classicOpacity)
        lightNoteRow.isHidden = !AppearanceRules.showsLightColourNote(look)
        previewView.show(look)
    }

    /// Writes the opacity: the slider, the text under it and the words VoiceOver reads for the slider, so all
    /// three say the same number in percent.
    private func writeOpacity(_ opacity: Double) {
        opacitySlider.doubleValue = opacity
        opacityValueLabel.stringValue = AppearanceRules.opacityText(opacity)
        opacitySlider.setAccessibilityValueDescription(OpacityScale.spokenText(opacity))
    }

    /// Sets what each control may do: the Classic controls only for the Classic style, the glass controls
    /// only for Liquid Glass, the tint well only while "No tint" is off, and Apply and Revert only while the
    /// draft differs from the look of the bar.
    private func writeEnabledStates() {
        let style = draft.current.style
        classicRadio.isEnabled = true
        glassRadio.isEnabled = true
        classicWell.isEnabled = style == .classic
        opacitySlider.isEnabled = style == .classic
        tintWell.isEnabled = AppearanceRules.tintWellEnabled(draft.current)
        noTintCheck.isEnabled = style == .glass
        labelsCheck.isEnabled = true
        restoreButton.isEnabled = true
        revertButton.isEnabled = draft.canRevert
        applyButton.isEnabled = draft.canApply
    }

    /// Shows the apply line: the words of the last Apply with a triangle, or nothing while there is nothing
    /// to say. A hidden row takes no room, so the footnote sits right under the buttons while there is no
    /// line.
    private func writeApplyLine() {
        applyLineLabel.stringValue = applyLine ?? ""
        applyRow.isHidden = applyLine == nil
    }

    /// Reads the state of the config file again and sets the controls and the config line to it: with a
    /// file that cannot be used every control is off, and the line with "Open Config Folder" is all the tab
    /// says. Only switching controls off happens here. What each control may do is the work of
    /// `writeEnabledStates`, which runs just before this and gives the Classic controls to the Classic style and
    /// Apply and Revert to the draft, and a refresh that switched every control on again would take that away.
    private func refreshAvailability() {
        let availability = AppearanceAvailability(fileProblem: host.fileProblem)
        if !availability.controlsEnabled {
            for control in controls {
                control.isEnabled = false
            }
        }
        configLineLabel.stringValue = availability.line ?? ""
        configRow.isHidden = availability.controlsEnabled
    }

    /// Every control of the tab, in the order the tab reaches them with the Tab key. A config problem
    /// switches all of them off, so they are listed here once and not in every place that disables them.
    private var controls: [NSControl] {
        [
            classicRadio, classicWell, opacitySlider, glassRadio, tintWell, noTintCheck, labelsCheck,
            restoreButton, revertButton, applyButton
        ]
    }

    /// The Classic or the Liquid Glass radio was pressed: the draft takes that style. Both branches are kept,
    /// so the values of the other style come back with it.
    @objc func styleChanged(_ sender: NSButton) {
        applyLine = nil
        draft.setStyle(sender === classicRadio ? .classic : .glass)
        refresh()
    }

    /// The Classic colour changed: the draft takes it. A colour with no sRGB reading is ignored, so the draft
    /// keeps the colour it had rather than losing it.
    @objc func colourChanged(_ sender: NSColorWell) {
        applyLine = nil
        if let colour = sender.color.hexColor {
            draft.setClassicColor(colour)
        }
        refresh()
    }

    /// The opacity slider moved: the draft takes the value on its step, and the slider is written back from
    /// the draft afterwards, so the value only ever lands on a five percent step.
    @objc func opacityChanged(_ sender: NSSlider) {
        applyLine = nil
        draft.setClassicOpacity(sender.doubleValue)
        refresh()
    }

    /// The tint changed: the well keeps the tint it was given, and the draft takes it while "No tint" is off,
    /// so an untinted glass keeps the tint for the day "No tint" is lifted.
    @objc func tintChanged(_ sender: NSColorWell) {
        applyLine = nil
        if let tint = sender.color.hexColor {
            lastTint = tint
        }
        if noTintCheck.state != .on {
            draft.setGlassTint(lastTint)
        }
        refresh()
    }

    /// "No tint" was ticked or lifted: ticked, the draft holds no tint at all; lifted, it takes the tint the
    /// well holds again.
    @objc func noTintChanged(_ sender: NSButton) {
        applyLine = nil
        draft.setGlassTint(noTintCheck.state == .on ? nil : lastTint)
        refresh()
    }

    /// "Show labels" was ticked or lifted: the button labels of the bar follow it.
    @objc func labelsChanged(_ sender: NSButton) {
        applyLine = nil
        draft.setLabels(labelsCheck.state == .on)
        refresh()
    }

    /// "Restore Defaults": the defaults go into the draft and nothing is written, so it still needs Apply.
    /// The apply line goes with them, since it spoke of an Apply that is now behind the defaults.
    @objc func restoreDefaults(_ sender: NSButton) {
        applyLine = nil
        draft.restoreDefaults()
        refresh()
    }

    /// "Revert": the draft goes back to the look of the bar, and the apply line goes with it.
    @objc func revert(_ sender: NSButton) {
        applyLine = nil
        draft.revert()
        refresh()
    }

    /// "Apply": the draft is written through the host and the bar takes the look.
    @objc func apply(_ sender: Any?) {
        performApply()
    }

    /// "Open Config Folder": the folder that holds the config file opens.
    @objc func openConfigFolder(_ sender: Any?) {
        host.openConfigFolder()
    }

    /// The way Apply and the leave question both go: the state of the config file is read again first, since
    /// it can have changed while the tab was open. With controls off nothing is written, and a clean
    /// draft has nothing to write. A change the bar takes makes the draft clean, and a change that is
    /// refused leaves it dirty, so Apply stays on. The line of the report is shown under the buttons
    /// afterwards.
    private func performApply() {
        let availability = AppearanceAvailability(fileProblem: host.fileProblem)
        guard availability.controlsEnabled else {
            refresh()
            return
        }
        guard let value = draft.valueToApply() else {
            refresh()
            return
        }
        let report = host.applyAppearance(value)
        if report.looksApplied {
            draft.didApply()
        }
        applyLine = report.line
        refresh()
    }
}
