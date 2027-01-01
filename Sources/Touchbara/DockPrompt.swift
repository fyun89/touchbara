import AppKit
import Foundation
import TouchbaraCore
import TouchbaraSystem

/// The launch offer to hide the Dock at the bottom, and the failure alert for a Dock change that did not take. The
/// words come from Core's `DockWords`, and the decision to show the offer from `DockSetup`. The app is an accessory
/// app, so each alert activates the app before it opens. Main thread only.
final class DockPrompt {
    /// The key equivalent that Escape gives a button. NSAlert binds Escape only to a button titled Cancel, so the
    /// buttons that must answer Escape get it set here.
    private static let escapeKey = "\u{1B}"
    /// Desktop & Dock in System Settings, which the failure alert opens.
    private static let desktopSettingsAddress =
        "x-apple.systempreferences:com.apple.Desktop-Settings.extension"
    /// The time between two looks at the modal window, in seconds, while another app modal window is open.
    private static let modalRetryInterval: TimeInterval = 0.5

    private let changer: DockChanger
    private let defaults: UserDefaults
    private let scheduler: any DelayScheduling = MainQueueScheduling()

    init(changer: DockChanger, defaults: UserDefaults) {
        self.changer = changer
        self.defaults = defaults
    }

    /// Shows the launch offer when `DockSetup` says so: the Dock is not hidden at the bottom, "Don't remind me" is not
    /// set, the bar is on screen, and no old-config question was shown this launch. The Dock and the bar are read on
    /// every look, not once. While another app modal window is open, the offer waits and looks again; if a full-screen
    /// app covers the bar by then, the offer does not open, and it never opens on top of an alert.
    func showIfNeeded(barOnScreen: @escaping () -> Bool, startupAsked: Bool) {
        let preferences = DockPreferences.current()
        let shouldShow = DockSetup.shouldPrompt(
            isSet: DockSetup.isSet(edge: preferences.edge, autohide: preferences.autohide),
            suppressed: defaults.bool(forKey: DockSetup.suppressionKey),
            barOnScreen: barOnScreen(), startupAsked: startupAsked)
        guard shouldShow else { return }
        guard NSApp.modalWindow == nil else {
            scheduler.runAfter(Self.modalRetryInterval) { [weak self] in
                self?.showIfNeeded(barOnScreen: barOnScreen, startupAsked: startupAsked)
            }
            return
        }
        present()
    }

    /// Shows the failure alert for a Dock change that did not take. On a window it is a sheet on that window, as from
    /// Settings. Without one it is an app-modal alert, as from the launch offer. Its first button opens Desktop & Dock.
    func showFailure(on window: NSWindow?) {
        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = DockWords.failureTitle
        alert.informativeText = DockWords.failureText
        alert.addButton(withTitle: DockWords.openDesktopSettings)
        let okButton = alert.addButton(withTitle: DockWords.okButton)
        okButton.keyEquivalent = Self.escapeKey
        guard let window else {
            NSApp.activate()
            openDesktopSettingsIfChosen(alert.runModal())
            return
        }
        alert.beginSheetModal(for: window) { [weak self] response in
            self?.openDesktopSettingsIfChosen(response)
        }
    }

    /// Shows the launch offer. "Change Dock" is the first button and answers Return, and "Not Now" answers Escape. The
    /// suppression box is read after either button, so it counts whichever one closed the offer. A chosen change runs
    /// through the changer, and a change that does not take shows the failure alert.
    private func present() {
        NSApp.activate()
        let alert = NSAlert()
        alert.alertStyle = .informational
        alert.messageText = DockWords.promptTitle
        alert.informativeText = DockWords.promptText
        alert.showsSuppressionButton = true
        alert.suppressionButton?.title = DockWords.dontRemindMe
        alert.addButton(withTitle: DockWords.changeDock)
        let notNow = alert.addButton(withTitle: DockWords.notNow)
        notNow.keyEquivalent = Self.escapeKey
        let response = alert.runModal()
        if alert.suppressionButton?.state == .on {
            defaults.set(true, forKey: DockSetup.suppressionKey)
        }
        guard changeChosen(response) else { return }
        changer.change { [weak self] succeeded in
            if !succeeded {
                self?.showFailure(on: nil)
            }
        }
    }

    /// Whether a response code is the first button, "Change Dock". Every other code, "Not Now" included, changes
    /// nothing.
    private func changeChosen(_ response: NSApplication.ModalResponse) -> Bool {
        response == .alertFirstButtonReturn
    }

    /// Opens Desktop & Dock when the response is the first button of the failure alert. A link that does not open is
    /// logged, and the user sees nothing more.
    private func openDesktopSettingsIfChosen(_ response: NSApplication.ModalResponse) {
        guard response == .alertFirstButtonReturn else { return }
        guard let url = URL(string: Self.desktopSettingsAddress) else {
            Log.app.error("The Desktop & Dock address is not a link")
            return
        }
        if !NSWorkspace.shared.open(url) {
            Log.app.error("The system did not open Desktop & Dock")
        }
    }
}
