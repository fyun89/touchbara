import AppKit
import TouchbaraCore

/// The Advanced tab: the script switch in a "Script buttons" row, with the checkbox "Let buttons run script
/// files you choose". The box is off until the user turns it on. Turning it on asks first, and Cancel
/// leaves it unticked. Turning it off acts at once. A config file can never turn it on. Main thread only.
final class AdvancedSettingsViewController: NSViewController {
    /// The words of the Advanced tab.
    private enum Words {
        static let scriptsLabel = "Script buttons"
        static let scriptsCheckbox = "Let buttons run script files you choose"
    }

    /// The script side that holds the switch.
    private let scripts: ScriptSettingsHost
    /// The checkbox of the Script buttons row, which shows the switch.
    private let scriptsBox = NSButton(checkboxWithTitle: Words.scriptsCheckbox, target: nil, action: nil)

    /// Builds the tab over the script side `scripts`, which holds the switch.
    init(scripts: ScriptSettingsHost) {
        self.scripts = scripts
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) {
        fatalError("AdvancedSettingsViewController is created in code only")
    }

    /// Builds the tab's view: the Script buttons row at the top left, in the size every tab shares.
    override func loadView() {
        let label = NSTextField(labelWithString: Words.scriptsLabel)
        label.alignment = .right
        label.setContentHuggingPriority(.required, for: .horizontal)
        scriptsBox.target = self
        scriptsBox.action = #selector(scriptsBoxPressed)
        let row = NSStackView(views: [label, scriptsBox])
        row.orientation = .horizontal
        row.alignment = .firstBaseline
        row.spacing = 8
        row.translatesAutoresizingMaskIntoConstraints = false
        let root = NSView()
        root.addSubview(row)
        NSLayoutConstraint.activate([
            row.topAnchor.constraint(equalTo: root.topAnchor, constant: 20),
            row.leadingAnchor.constraint(equalTo: root.leadingAnchor, constant: 20),
            row.trailingAnchor.constraint(lessThanOrEqualTo: root.trailingAnchor, constant: -20)
        ])
        view = root
        preferredContentSize = SettingsTabViewController.contentSize
    }

    /// Shows the switch as it is now, since it may have changed on the sheet since the tab last showed.
    override func viewWillAppear() {
        super.viewWillAppear()
        scriptsBox.state = scripts.isSwitchOn ? .on : .off
    }

    /// The box was ticked or unticked. Turning on asks first, and turning off acts at once.
    @objc private func scriptsBoxPressed() {
        let proposed = scriptsBox.state == .on
        guard ScriptSwitchAlert.asksFirst(current: scripts.isSwitchOn, proposed: proposed) else {
            scripts.setSwitch(proposed)
            return
        }
        // The box stays unticked until Turn On is chosen, so Cancel leaves it as it was.
        scriptsBox.state = .off
        ScriptSwitchPrompt.ask(over: view.window) { [weak self] answer in
            guard let self else { return }
            let isOn = ScriptSwitchAlert.switchAfter(answer, current: self.scripts.isSwitchOn)
            self.scripts.setSwitch(isOn)
            self.scriptsBox.state = isOn ? .on : .off
        }
    }
}

/// The alert that asks before script buttons turn on, shown as a sheet over `window` when there is one. Its
/// words and its buttons are `ScriptSwitchAlert`'s: Cancel is listed first, so it is the default answer
/// (Return and Esc).
enum ScriptSwitchPrompt {
    /// Asks, and reports the answer once, on the main thread.
    static func ask(over window: NSWindow?, completion: @escaping (ScriptSwitchAnswer) -> Void) {
        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = ScriptSwitchAlert.messageText
        alert.informativeText = ScriptSwitchAlert.informativeText
        for answer in ScriptSwitchAlert.buttons {
            alert.addButton(withTitle: ScriptSwitchAlert.title(for: answer))
        }
        let report: (NSApplication.ModalResponse) -> Void = { response in
            let index = response.rawValue - NSApplication.ModalResponse.alertFirstButtonReturn.rawValue
            let answers = ScriptSwitchAlert.buttons
            completion(answers.indices.contains(index) ? answers[index] : ScriptSwitchAlert.defaultAnswer)
        }
        if let window {
            alert.beginSheetModal(for: window, completionHandler: report)
        } else {
            report(alert.runModal())
        }
    }
}
