import Foundation
import TouchbaraCore
import TouchbaraSystem

/// The status menu's mini screen row and the saved setting behind it. The setting is in the user defaults,
/// in the same store that the General row and the controller read. The mini screen itself is the
/// coordinator's `miniScreen`, which shows whatever the setting says. Main thread only.
extension AppCoordinator {
    /// Whether the mini screen is on, as the saved setting says. The status menu reads it each time it opens.
    var miniScreenOn: Bool {
        miniScreenStore.load().isEnabled
    }

    /// Turns the mini screen on or off from the status menu. The setting is saved with its other values
    /// unchanged, then the notification that the controller observes shows the change, as a change in
    /// Settings is shown.
    func toggleMiniScreen() {
        miniScreenStore.save(miniScreenStore.load().toggledEnabled())
        NotificationCenter.default.post(name: .miniScreenSettingChanged, object: nil)
    }

    private var miniScreenStore: UserDefaultsMiniScreenStore {
        UserDefaultsMiniScreenStore(defaults: UserDefaults.standard)
    }
}
