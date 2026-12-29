import AppKit
import Testing

@testable import TouchbaraCore

@Suite("Preset icon names on this Mac")
struct PresetIconSymbolTests {
    /// Input: the symbol name of every preset icon, looked up with the system's SF Symbol lookup on this Mac. Expected:
    /// each name gives an image, so no cell of the popover and no bar button is left blank. Why: every name
    /// must exist on the platform floor. This Mac runs macOS 27, the floor's major version, so this check
    /// stands in for the floor.
    @Test("every preset icon name is an SF Symbol this Mac knows")
    func everyPresetNameExists() {
        let unknown = PresetIcons.all.map(\.symbol).filter {
            NSImage(systemSymbolName: $0, accessibilityDescription: nil) == nil
        }
        #expect(unknown.isEmpty, "not SF Symbols on this Mac: \(unknown)")
    }
}
