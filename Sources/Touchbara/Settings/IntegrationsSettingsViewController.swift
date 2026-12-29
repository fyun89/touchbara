import AppKit

/// The Integrations tab: what Touchbara can work with outside the bar. It has no rows yet; the lane that owns them
/// fills this file.
final class IntegrationsSettingsViewController: NSViewController {
    /// Builds the tab's view: empty, with the size every tab shares.
    override func loadView() {
        view = NSView()
        preferredContentSize = SettingsTabViewController.contentSize
    }
}
