import AppKit

/// The Dock row of the General tab, "Hide the Dock Now". The Dock lane fills this section with it.
final class DockSettingsSection: SettingsSection {
    /// The section's view: empty, until the Dock lane adds the Hide the Dock Now row.
    let view = NSView()
}
