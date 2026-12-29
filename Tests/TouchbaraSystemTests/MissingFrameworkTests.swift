import AppKit
import CoreGraphics
import Testing
import TouchbaraCore

@testable import TouchbaraSystem

/// The bridges must turn a missing framework into a disabled feature. The framework path below does not exist, so
/// every lookup returns nil and no private symbol is ever called.
@Suite("Missing private framework")
struct MissingFrameworkTests {
    static var framework: PrivateFramework {
        PrivateFramework(path: "/nonexistent/touchbara-tests/NoSuchFramework.framework/NoSuchFramework")
    }

    @Test("the Dock rect bridge is off, names the missing symbols and reads nothing")
    func dockBridgeIsOff() {
        let bridge = DockRectBridge(framework: MissingFrameworkTests.framework)
        #expect(bridge.unavailableReason?.contains("SLSGetDockRectWithReason") == true)
        #expect(bridge.readCurrent() == nil)
    }

    @Test("the Touch Bar status bridge is off and says why")
    func statusBridgeIsOff() {
        let bridge = TouchBarStatusBridge(framework: MissingFrameworkTests.framework)
        #expect(bridge.unavailableReason != nil)
    }

    @Test("the picture stream is off, does not start, and says why")
    func streamIsOff() {
        let stream = TouchBarFrameStream(framework: MissingFrameworkTests.framework)
        #expect(stream.unavailableReason != nil)
        let missing = "SLSDFRDisplayStreamCreate, CGDisplayStreamStart, CGDisplayStreamStop"
        #expect(stream.start(onFrame: { _ in }) == .unavailableSymbol(missing))
    }

    @Test("touch input is off and throws instead of posting")
    func touchInputIsOff() {
        let poster = TouchInputPoster(framework: MissingFrameworkTests.framework)
        #expect(poster.unavailableReason != nil)
        #expect(throws: SystemError.self) {
            try poster.post(.leftMouseDown, at: .zero)
        }
    }

    @Test("setting the Dock rect throws while the bridge is off, so no change is reported as done")
    func dockSetThrowsWhenOff() {
        let bridge = DockRectBridge(framework: MissingFrameworkTests.framework)
        let rect = DockRect(rect: CGRect(x: 0, y: 0, width: 10, height: 10), reason: 5)
        #expect(throws: SystemError.self) {
            try bridge.setRect(rect)
        }
    }
}
