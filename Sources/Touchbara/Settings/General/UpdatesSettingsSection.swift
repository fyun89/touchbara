import AppKit
import TouchbaraCore

/// The Updates row of the General tab, in one line: the button "Check for Updates…", and 8 pt after it the box
/// "Enable Automatic Check". The button is enabled while the updater can check, as the updater reports it, so it dims
/// while a check or an update window is open. The box shows its setting and writes it at once, with no
/// Apply, as the Mini screen box does. A source build has no updater to check with or to change, so its button stays
/// dimmed, and the caption that says why takes the box's place. A control keeps its target only weakly, so the tab
/// holds this object for the life of the tab. Main thread only.
final class UpdatesSettingsSection: NSObject, SettingsSection {
    /// The space between the button and the box or the caption: 8 pt, as the General form keeps between a control and
    /// the words beside it.
    private static let gap: CGFloat = 8

    /// The updater that the button starts, and that the box reads and writes: the one the app started at launch.
    private let updates: UpdateControlling

    /// The row's view: the button, then the box in a release build or the caption in a source build, in one line.
    let view: NSView

    /// The button that starts a check. It is named by the approved title, and the updater enables it.
    private let checkButton = NSButton(title: UpdateWords.checkTitle, target: nil, action: nil)
    /// The box that turns the automatic checks on and off. A source build has no box.
    private let automaticBox = NSButton(
        checkboxWithTitle: UpdateWords.automaticTitle, target: nil, action: nil)
    /// The caption a source build shows where the box would be. It is not an accessible element: the button's spoken
    /// label carries the caption for VoiceOver.
    private let sourceBuildCaption = NSTextField(labelWithString: UpdateWords.sourceBuildCaption)

    /// Builds the row over `updates`: the button, then the box in a release build or the caption in a source build.
    /// The box shows the saved setting at once, and the button follows the updater through `observeCanCheck`. The
    /// window is built on the first show, after the updater started at launch, so the updater is there to watch.
    init(updates: UpdateControlling) {
        self.updates = updates
        let second: NSView = updates.availability == .release ? automaticBox : sourceBuildCaption
        let line = NSStackView(views: [checkButton, second])
        line.orientation = .horizontal
        line.alignment = .centerY
        line.spacing = Self.gap
        view = line
        super.init()
        configureControls()
        reload()
        updates.observeCanCheck { [weak self] canCheck in
            self?.checkButton.isEnabled = canCheck
        }
    }

    /// Wires the controls to their answers and names them for VoiceOver. The button's spoken label is its title in a
    /// release build, and its title with the caption as written in a source build.
    private func configureControls() {
        checkButton.bezelStyle = .rounded
        checkButton.target = self
        checkButton.action = #selector(checkPressed(_:))
        let checkLabel =
            updates.availability == .release ? UpdateWords.checkTitle : UpdateWords.sourceBuildSpokenLabel
        checkButton.setAccessibilityLabel(checkLabel)
        automaticBox.target = self
        automaticBox.action = #selector(automaticChanged(_:))
        automaticBox.setAccessibilityLabel(UpdateWords.automaticTitle)
        sourceBuildCaption.textColor = .secondaryLabelColor
        sourceBuildCaption.setAccessibilityElement(false)
    }

    /// Shows the setting that the updater holds, in the box, and sends no action. The button is not set
    /// here, since the updater reports whether a check can run through `observeCanCheck`. The tab calls this when it
    /// appears.
    func reload() {
        automaticBox.state = updates.automaticChecks ? .on : .off
    }

    /// The button was pressed: the updater checks, and the app comes to the front with its update window.
    @objc private func checkPressed(_ sender: NSButton) {
        updates.checkForUpdates()
    }

    /// The box was ticked or unticked: the setting takes the box's state at once, with no Apply.
    @objc private func automaticChanged(_ sender: NSButton) {
        updates.automaticChecks = sender.state == .on
    }
}
