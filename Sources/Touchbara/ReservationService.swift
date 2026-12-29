import CoreGraphics
import TouchbaraCore
import TouchbaraSystem

/// Keeps the bar's row reserved in the Dock's rect. Each tick reads the Dock and hands that rect to the controller, which
/// plans and carries out one step. When the Dock cannot be read, or the controller cannot read, write or refuse, the
/// reason is kept for the menu and no reservation is claimed. Main thread only.
final class ReservationService {
    private let bridge: DockRectBridge
    private let store: ReservationFileStore
    private let controller: ReservationController
    /// The record in force after the last tick, or nil when nothing is reserved or the reservation is not working.
    private(set) var record: ReservationRecord?
    /// Why the reservation is not working, for the menu. Nil when it works.
    private(set) var problem: String?

    /// `barHeight` is the controller's default height. Every tick passes the bar's real height, so the default is only
    /// used by a tick that gives none.
    init(barHeight: CGFloat) {
        bridge = DockRectBridge()
        store = ReservationFileStore()
        controller = ReservationController(provider: bridge, store: store, barHeight: barHeight)
    }

    /// The reason the Dock rect cannot be used at all, or nil when it can.
    var unavailableReason: String? {
        bridge.unavailableReason
    }

    /// Plans and carries out one step. Called about every 0.2 s and on app launch notifications. `barDisplay` is the
    /// display the bar is drawn on, or nil when there is none, and then no reservation is wanted. `barHeight` is the
    /// bar's real height on the screen, so the reserved row follows the bar's scale. The controller runs only with a
    /// rect that was just read, so a failed read can never produce a rect from empty data.
    func tick(barDisplay: ActiveDisplay?, barHeight: CGFloat) {
        guard bridge.unavailableReason == nil else {
            record = nil
            problem = bridge.unavailableReason
            return
        }
        guard let current = bridge.readCurrent() else {
            problem = bridge.lastFailure
            return
        }
        do {
            let environment = DockEnvironmentReader.environment(
                dockRect: current.rect, barDisplay: barDisplay)
            record = try controller.tick(current: current, environment: environment, barHeight: barHeight)
            problem = nil
        } catch {
            record = nil
            problem = error.touchbaraMessage
        }
    }

    /// Puts the Dock's rect back when it still holds the row Touchbara set. Called on quit and on the shutdown signals.
    /// `barDisplay` is the bar's display, read at that moment, or nil when there is none.
    func restoreOnQuit(barDisplay: ActiveDisplay?) {
        guard bridge.unavailableReason == nil, let current = bridge.readCurrent() else { return }
        let environment = DockEnvironmentReader.environment(dockRect: current.rect, barDisplay: barDisplay)
        do {
            try controller.restoreOnQuit(
                current: current, autohide: ReservationPlanner.usesAutohideStrip(environment))
        } catch {
            problem = error.touchbaraMessage
        }
        record = try? store.load()
    }
}
