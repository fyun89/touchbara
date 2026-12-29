import AppKit
import TouchbaraCore

/// The launch questions about an old-format config file, shown as system alerts. Every word, and how loud
/// the alert is, comes from Core's `StartupAlerts`, so the wording has one home and the app only shows it.
/// The app is an accessory app, so every alert activates the app before it opens: without that, an alert
/// sits behind the windows of the app that is active. Every alert runs modally on the main thread, and every
/// response code goes through one small mapping function, which answers safely with a code that the alert
/// cannot return. Every question gives its answer back to the flow. Every alert keeps Return on its first
/// button, so that button answers on Return. Main thread only.
final class AlertStartupAsker: ConfigStartupAsker {
    /// The old settings are kept in a backup and the defaults are used. The user keeps the backup, and the
    /// flow sets the old file aside, or quits and fixes the file by hand. Quit changes nothing, so it is the
    /// safe answer for any code that is not the first button. The first button is the default and keeps
    /// Return.
    func oldFileFound() -> OldFileFoundAnswer {
        let alert = makeAlert(StartupAlerts.oldFileFound())
        return oldFileFoundAnswer(run(alert))
    }

    /// The old file is still at its path and could not be set aside. The user continues with the new
    /// settings, replaces the old file (the confirmation alert follows), or quits and fixes it. Nothing here
    /// is destructive, so Escape answers none of the three buttons and the user has to click one of them.
    func backupFailed(reason: String) -> BackupFailedAnswer {
        let alert = makeAlert(StartupAlerts.backupFailed(reason: reason))
        return backupFailedAnswer(run(alert))
    }

    /// The old settings are kept at a backup and config.json is not at its path. Replace is not offered,
    /// since there is nothing to replace, so the user continues with the new settings or quits. Nothing here
    /// is destructive, so Escape answers neither button and the user has to click one of them.
    func oldSettingsKept(reason: String, backupName: String) -> OldSettingsKeptAnswer {
        let alert = makeAlert(StartupAlerts.oldSettingsKept(reason: reason, backupName: backupName))
        return oldSettingsKeptAnswer(run(alert))
    }

    /// The confirmation before Replace writes the defaults over the old file. Cancel is the first button.
    /// NSAlert gives a button titled Cancel the Escape key by itself and leaves Return unbound, so no button would
    /// answer Return and Cancel would not be the default button. Its key equivalent is therefore set to Return
    /// explicitly, which makes Cancel the default button; Escape answers nothing and the user has to click one of
    /// the buttons. Replace keeps an empty key equivalent, so Return and Escape never reach it and only a click
    /// does. Replace is marked as a destructive action.
    func confirmReplace() -> Bool {
        let content = StartupAlerts.confirmReplace()
        guard content.buttons.count == 2 else {
            preconditionFailure("The replace confirmation has \(content.buttons.count) buttons, not two")
        }
        // The keys of this alert are set by hand below, so makeAlert adds no buttons of its own.
        let alert = makeAlert(content, addsButtons: false)
        let cancel = alert.addButton(withTitle: content.buttons[0])
        cancel.keyEquivalent = "\r"
        let replace = alert.addButton(withTitle: content.buttons[1])
        replace.keyEquivalent = ""
        replace.hasDestructiveAction = true
        return replaceConfirmed(run(alert))
    }

    /// The answer to the old-file-found alert for one response code. Only the first button keeps the backup,
    /// so every other code, an unknown one included, is Quit: it changes no file and loses nothing.
    private func oldFileFoundAnswer(_ response: NSApplication.ModalResponse) -> OldFileFoundAnswer {
        switch response {
        case .alertFirstButtonReturn:
            return .keepBackup
        default:
            return .quit
        }
    }

    /// The answer to the backup-failed alert for one response code. The first button continues, the second
    /// replaces, the third quits. Any other code is no code this alert can return, and Quit is the safe
    /// answer for it: it changes no file and loses nothing.
    private func backupFailedAnswer(_ response: NSApplication.ModalResponse) -> BackupFailedAnswer {
        switch response {
        case .alertFirstButtonReturn:
            return .continueWithNewSettings
        case .alertSecondButtonReturn:
            return .replace
        case .alertThirdButtonReturn:
            return .quit
        default:
            return .quit
        }
    }

    /// The answer to the old-settings-kept alert for one response code. The first button continues, the
    /// second quits. Any other code is no code this alert can return, and Quit is the safe answer for it: it
    /// changes no file and loses nothing.
    private func oldSettingsKeptAnswer(_ response: NSApplication.ModalResponse) -> OldSettingsKeptAnswer {
        switch response {
        case .alertFirstButtonReturn:
            return .continueWithNewSettings
        case .alertSecondButtonReturn:
            return .quit
        default:
            return .quit
        }
    }

    /// Replace for one response code of the replace confirmation. Only the second button of that alert
    /// answers Replace, so every other code, Escape included, is Cancel and the old settings stay.
    private func replaceConfirmed(_ response: NSApplication.ModalResponse) -> Bool {
        response == .alertSecondButtonReturn
    }

    /// One alert from the words Core gives: its style, its title as the headline, its body as the rest, and
    /// its buttons in order. With `addsButtons` false no button is added, so a caller that gives a button its
    /// own key equivalent adds the buttons itself.
    private func makeAlert(_ content: StartupAlertContent, addsButtons: Bool = true) -> NSAlert {
        let alert = NSAlert()
        switch content.style {
        case .informational:
            alert.alertStyle = .informational
        case .warning:
            alert.alertStyle = .warning
        case .critical:
            alert.alertStyle = .critical
        }
        alert.messageText = content.title
        alert.informativeText = content.body
        if addsButtons {
            addButtons(to: alert, titles: content.buttons)
        }
        return alert
    }

    /// Runs one alert on the main thread and gives back its response code. The app is activated first: an accessory
    /// app opens its alerts behind the windows of the app that is active otherwise. Every alert answers through its
    /// own mapping function, so no call here drops the response code.
    private func run(_ alert: NSAlert) -> NSApplication.ModalResponse {
        NSApp.activate()
        return alert.runModal()
    }

    /// Adds the buttons of an alert in the given order and gives back nothing. The first button added is the default
    /// button, and it keeps the key equivalent NSAlert gives it, so it answers on Return. Every later button gets an
    /// empty key equivalent, so that Escape answers nothing and the user has to click one of them.
    private func addButtons(to alert: NSAlert, titles: [String]) {
        for (position, title) in titles.enumerated() {
            let button = alert.addButton(withTitle: title)
            if position > 0 {
                button.keyEquivalent = ""
            }
        }
    }
}
