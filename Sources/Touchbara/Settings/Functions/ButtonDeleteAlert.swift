import AppKit
import TouchbaraCore

/// The confirmation before a button is deleted: a warning alert on the window it is shown from, with
/// Cancel as the default button, which Return and Esc press, and Delete as the destructive one. The same alert serves
/// the button sheet and the right-click entry of a row. Main thread only.
enum ButtonDeleteAlert {
    /// Shows the alert for the button `title` on `window`, and calls `onDelete` only when Delete is pressed. Cancel,
    /// Esc and a closed alert change nothing.
    static func present(for title: String, on window: NSWindow, onDelete: @escaping () -> Void) {
        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = ButtonSheetWords.deleteQuestion(title: title)
        alert.informativeText = ButtonSheetWords.deleteBody
        alert.addButton(withTitle: ButtonSheetWords.cancelTitle)
        alert.addButton(withTitle: ButtonSheetWords.deleteConfirmTitle).hasDestructiveAction = true
        alert.beginSheetModal(for: window) { response in
            if response == .alertSecondButtonReturn {
                onDelete()
            }
        }
    }
}
