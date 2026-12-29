import CoreGraphics
import Testing

@testable import TouchbaraCore
@testable import TouchbaraSystem

@Suite("Dock reservation: only when the Dock sits on the bar's display")
struct DockEnvironmentBarDisplayTests {
    /// The built-in display: 1512 by 982 points, with its top-left corner at the origin.
    static let builtIn = ActiveDisplay(
        id: 1, isBuiltIn: true, frame: CGRect(x: 0, y: 0, width: 1512, height: 982), isMirrored: false,
        isMain: false)

    /// A visible Dock on the bottom edge, not auto-hidden.
    static let bottomDock = DockPreferences(edge: .bottom, autohide: false)

    @Test("a visible Dock whose middle is on the built-in display counts for the bar's display")
    func dockOnBuiltInCounts() {
        // Input: a 40 point Dock on the bottom edge of the built-in display, its middle at x 756 and y 962. Expected: the
        // Dock counts, so the reservation is made, and the environment's screen is the built-in frame.
        let dock = CGRect(x: 600, y: 942, width: 312, height: 40)
        let environment = DockEnvironmentReader.environment(
            dockRect: dock, barDisplay: DockEnvironmentBarDisplayTests.builtIn,
            preferences: DockEnvironmentBarDisplayTests.bottomDock)
        #expect(environment.isOnMainScreen)
        #expect(environment.screenFrame == DockEnvironmentBarDisplayTests.builtIn.frame)
    }

    @Test("a Dock on an external display does not count for the bar's display, so no reservation is made")
    func dockOnExternalDoesNotCount() {
        // Input: a 40 point Dock on the bottom edge of an external display to the right of the built-in one, its middle at
        // x 2012. Expected: not counted, so the planner makes no reservation for it.
        let dock = CGRect(x: 1512, y: 1340, width: 1000, height: 40)
        let environment = DockEnvironmentReader.environment(
            dockRect: dock, barDisplay: DockEnvironmentBarDisplayTests.builtIn,
            preferences: DockEnvironmentBarDisplayTests.bottomDock)
        #expect(!environment.isOnMainScreen)
        #expect(environment.screenFrame == DockEnvironmentBarDisplayTests.builtIn.frame)
    }

    @Test("with no bar display, as with the lid closed, the Dock never counts and there is no screen")
    func noBarDisplayGivesNoReservation() {
        // Input: a visible Dock on the bottom edge where the built-in display would be, but no bar display. Expected: not
        // counted, and the screen frame is zero, so the planner makes no reservation.
        let dock = CGRect(x: 600, y: 942, width: 312, height: 40)
        let environment = DockEnvironmentReader.environment(
            dockRect: dock, barDisplay: nil, preferences: DockEnvironmentBarDisplayTests.bottomDock)
        #expect(!environment.isOnMainScreen)
        #expect(environment.screenFrame == .zero)
    }

    @Test("a built-in display with a non-zero origin counts a Dock by its own frame")
    func dockOnOffsetBuiltInCounts() {
        // Input: the built-in display at x 512 and y 1440, and a 40 point Dock on its bottom edge, its middle at x 1156 and
        // y 2402. Expected: counted, because the middle lies on the built-in frame, and the screen is that frame.
        let offset = ActiveDisplay(
            id: 1, isBuiltIn: true, frame: CGRect(x: 512, y: 1440, width: 1512, height: 982),
            isMirrored: false, isMain: false)
        let dock = CGRect(x: 1000, y: 2382, width: 312, height: 40)
        let environment = DockEnvironmentReader.environment(
            dockRect: dock, barDisplay: offset, preferences: DockEnvironmentBarDisplayTests.bottomDock)
        #expect(environment.isOnMainScreen)
        #expect(environment.screenFrame == offset.frame)
    }
}
