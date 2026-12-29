import Foundation
import TouchbaraCore
import TouchbaraSystem

/// Runs a button's action. A press that the press guard refuses does nothing and is logged. A group switch changes the
/// group the bar shows, an app command runs through its app's tool, and every other action goes to the system bridge.
/// A failure is kept for the menu and logged. Main thread only.
final class ActionDispatcher {
    /// Called with the group that a switch button asks for.
    var onSwitchGroup: ((GroupID) -> Void)?
    /// The last failed action, for the menu. Nil after a successful action.
    private(set) var problem: String?
    private let system: any ActionPerforming
    /// Reads the app in front now, or nil when the system names none. The press guard reads it for every press.
    private let frontmost: () -> FrontApp?
    /// The process id of Touchbara itself, which typed text never reaches.
    private let ownProcessID: Int32
    /// The app command buttons: what each one shows, and the press that runs its command through the app's tool. The
    /// bar reads them when it builds. A run that fails is reported to `problem` when it ends.
    let appCommands: AppCommandButtons

    /// `system` performs the actions that belong to the system, and `frontmost` reads the app in front. The app passes
    /// the system bridge and the front app watcher's read. `appCommands` is made here unless a caller passes one.
    init(
        system: any ActionPerforming = SystemActionBridge(),
        frontmost: @escaping () -> FrontApp?,
        appCommands: AppCommandButtons = AppCommandButtons.live(),
        ownProcessID: Int32 = ProcessInfo.processInfo.processIdentifier
    ) {
        self.system = system
        self.frontmost = frontmost
        self.appCommands = appCommands
        self.ownProcessID = ownProcessID
    }

    /// Runs `action` unless the press guard refuses it. `target` is the bundle id of the app the button is for, or nil
    /// when the button has no target. Returns false when the press guard refused the press: nothing ran, and the caller
    /// must not count the press. An app command returns false too when it did nothing: it was refused, or its run is
    /// going. A failed action still returns true, since the press was acted on.
    @discardableResult
    func perform(_ action: BarAction, target: String? = nil) -> Bool {
        let refusal = PressGuard.refusal(
            isTyping: Self.typesText(action), target: target, frontmost: frontmost(),
            ownProcessID: ownProcessID)
        if let refusal {
            Self.logRefusal(refusal)
            return false
        }
        if case .switchGroup(let id) = action {
            problem = nil
            onSwitchGroup?(id)
            return true
        }
        // The press counts only when its run started. The run reports its own failure to the menu when it ends.
        if case .appCommand = action {
            return appCommands.press(action) { [weak self] change in
                self?.problem = change.problem(after: self?.problem)
            }
        }
        do {
            try system.perform(action)
            problem = nil
        } catch {
            problem = error.touchbaraMessage
            Log.app.error("Action failed: \(error.touchbaraMessage)")
        }
        return true
    }

    /// Starts the run of a script button through `start`, unless the press guard refuses the press for `target`, which
    /// is the guard every other press passes. Returns false when the guard refused it: nothing starts, and the caller
    /// does not count the press. A script's own outcome is reported by the script side, not here.
    @discardableResult
    func startScript(target: String?, _ start: () -> Void) -> Bool {
        let refusal = PressGuard.refusal(
            isTyping: false, target: target, frontmost: frontmost(), ownProcessID: ownProcessID)
        if let refusal {
            Self.logRefusal(refusal)
            return false
        }
        start()
        return true
    }

    /// Shows `text` as the problem the menu names, for a script whose status line the script side writes. The
    /// next action that succeeds clears it, as every action does.
    func showProblem(_ text: String) {
        problem = text
    }

    /// Whether `action` types text, which is the one case the typing rule of the press guard checks.
    private static func typesText(_ action: BarAction) -> Bool {
        if case .typeText = action {
            return true
        }
        return false
    }

    /// Logs a refused press with the rule that refused it. The message holds no key, no text and no app name.
    private static func logRefusal(_ refusal: PressRefusal) {
        switch refusal {
        case .wrongApp:
            Log.app.notice("A press was blocked: its button is for an app that is not in front.")
        case .typingBlocked:
            Log.app.notice("Typed text was blocked: Touchbara or an app that cannot be named is in front.")
        case .secureInput:
            Log.app.notice(
                "Typed text was blocked: secure input is on or the focused field is a password field.")
        }
    }
}
