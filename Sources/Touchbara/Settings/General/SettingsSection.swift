import AppKit

/// One feature section of the General tab: a view the tab stacks below the sections above it. Each section is its own
/// file, so a lane fills its rows without touching the rows of another lane.
protocol SettingsSection {
    /// The section's view, empty until the lane that owns its rows fills it.
    var view: NSView { get }
}
