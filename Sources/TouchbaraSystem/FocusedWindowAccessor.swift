import AppKit
import ApplicationServices
import TouchbaraCore

/// A window of the frontmost app, with the Accessibility element that changes it.
public struct FocusedWindow {
    public let element: AXUIElement
    public let window: NudgeWindow
}

/// Why an Accessibility read gave no value: the status the system returned, the pause that follows a timeout, or a value of
/// a type the read did not expect.
enum AccessibilityReadError: Error {
    case failed(AXError)
    case paused
    case unexpectedValue(String)
}

/// Reads and resizes the focused window of the frontmost app through the Accessibility API. Touchbara's own process is
/// never returned. Without Accessibility permission no window is found. When a read of an app times out, reads of that app
/// pause for a few seconds (see `AccessibilityReadGate`), so a hung app costs one timeout, not one per timer tick. Share one
/// instance wherever the app is read, so that one pause covers every reader.
///
/// The window id is the element's CFHash. There is no public window number for an Accessibility element, so two
/// windows with the same hash would share one refusal record. That is accepted and listed as a known limit.
public final class FocusedWindowAccessor {
    /// How long one Accessibility call waits for its app before it fails, in seconds. A hung app then fails a call quickly
    /// instead of stalling the main run loop for the system default. Every Accessibility reader and writer uses this one
    /// value, so a hung app costs the same wherever its window is read.
    public static let messagingTimeout: Float = 0.25

    /// The one gate that pauses Accessibility reads of an app. Every reader of the frontmost app shares the accessor's gate,
    /// so a pause after a timeout covers all of them.
    public let gate: AccessibilityReadGate

    public init(
        gate: AccessibilityReadGate = AccessibilityReadGate(now: { ProcessInfo.processInfo.systemUptime })
    ) {
        self.gate = gate
    }

    /// The focused window of the frontmost app, or nil when there is none, when it belongs to Touchbara, when reads of that
    /// app are paused, or when its values cannot be read.
    public func focusedWindow() -> FocusedWindow? {
        guard let element = focusedWindowElement() else { return nil }
        guard let frame = try? windowFrame(of: element) else { return nil }
        let window = NudgeWindow(
            id: Int(bitPattern: CFHash(element)),
            frame: frame,
            isStandard: (try? string("AXSubrole", of: element)) == "AXStandardWindow",
            isFullScreen: (try? bool("AXFullScreen", of: element)) ?? false,
            processID: processID(of: element) ?? NudgeWindow.noProcessID)
        return FocusedWindow(element: element, window: window)
    }

    /// The AXFullScreen flag of the focused window of the frontmost app, as the window reports it, judged on `display` (see
    /// `FocusedWindowFlagRule`). A window whose frame is not on `display` answers false, so a full screen app on another
    /// display does not hide the bar. Nil when there is no focused window, when it belongs to Touchbara, when reads of that
    /// app are paused, when its frame cannot be read, or when the flag cannot be read. Only the frame and this flag are read,
    /// so no window title is read.
    public func focusedWindowFullScreenFlag(onDisplay display: CGRect) -> Bool? {
        guard let element = focusedWindowElement() else { return nil }
        let frame = try? windowFrame(of: element)
        return FocusedWindowFlagRule.flag(frame: frame, display: display) {
            try? bool("AXFullScreen", of: element)
        }
    }

    /// The window's frame now, in top-left global coordinates, or nil when it cannot be read.
    public func currentFrame(of window: FocusedWindow) -> CGRect? {
        try? windowFrame(of: window.element)
    }

    /// Sets the window's size and leaves its position alone.
    public func setSize(_ size: CGSize, of window: FocusedWindow) throws {
        var size = size
        guard let value = AXValueCreate(.cgSize, &size) else {
            throw SystemError.failed("Preparing the window size")
        }
        let status = AXUIElementSetAttributeValue(window.element, "AXSize" as CFString, value)
        guard status == .success else {
            throw SystemError.failed("Resizing the window (Accessibility error \(status.rawValue))")
        }
    }

    /// The focused window of the frontmost app as an Accessibility element, or nil when there is no frontmost app, when that
    /// app is Touchbara, when the app's reads are paused, or when the app reports no focused window.
    private func focusedWindowElement() -> AXUIElement? {
        guard let app = NSWorkspace.shared.frontmostApplication,
            app.processIdentifier != ProcessInfo.processInfo.processIdentifier
        else { return nil }
        let appElement = AXUIElementCreateApplication(app.processIdentifier)
        _ = AXUIElementSetMessagingTimeout(appElement, Self.messagingTimeout)
        guard let value = try? attribute("AXFocusedWindow", of: appElement),
            CFGetTypeID(value) == AXUIElementGetTypeID()
        else { return nil }
        let element = value as! AXUIElement
        // The window is its own accessibility object, so the timeout set on the app does not reach it.
        _ = AXUIElementSetMessagingTimeout(element, Self.messagingTimeout)
        return element
    }

    /// The window's frame in top-left global coordinates. The read stops at the first value that fails.
    private func windowFrame(of element: AXUIElement) throws -> CGRect {
        let origin = try axValue("AXPosition", of: element, .cgPoint, initial: CGPoint.zero)
        let size = try axValue("AXSize", of: element, .cgSize, initial: CGSize.zero)
        return CGRect(origin: origin, size: size)
    }

    /// The value of attribute `name` on `element`. While the owning app is paused the read throws without calling the system.
    /// A read that times out starts the pause, and the error is thrown to the caller.
    private func attribute(_ name: String, of element: AXUIElement) throws -> AnyObject {
        let owner = processID(of: element)
        if let owner, !gate.allowsRead(of: owner) {
            throw AccessibilityReadError.paused
        }
        var raw: CFTypeRef?
        let status = AXUIElementCopyAttributeValue(element, name as CFString, &raw)
        guard status == .success else {
            if status == .cannotComplete, let owner { gate.recordTimeout(of: owner) }
            throw AccessibilityReadError.failed(status)
        }
        guard let value = raw else { throw AccessibilityReadError.failed(.noValue) }
        return value
    }

    /// The process that owns `element`, or nil when the system does not say.
    private func processID(of element: AXUIElement) -> pid_t? {
        var pid: pid_t = 0
        return AXUIElementGetPid(element, &pid) == .success ? pid : nil
    }

    /// Reads an AXValue attribute as the Swift type that matches `type`.
    private func axValue<Value>(
        _ name: String, of element: AXUIElement, _ type: AXValueType, initial: Value
    ) throws -> Value {
        let value = try attribute(name, of: element)
        guard CFGetTypeID(value) == AXValueGetTypeID() else {
            throw AccessibilityReadError.unexpectedValue(name)
        }
        var result = initial
        let converted = withUnsafeMutableBytes(of: &result) { buffer in
            AXValueGetValue(value as! AXValue, type, buffer.baseAddress!)
        }
        guard converted else { throw AccessibilityReadError.unexpectedValue(name) }
        return result
    }

    private func string(_ name: String, of element: AXUIElement) throws -> String {
        guard let value = try attribute(name, of: element) as? String else {
            throw AccessibilityReadError.unexpectedValue(name)
        }
        return value
    }

    private func bool(_ name: String, of element: AXUIElement) throws -> Bool {
        guard let number = try attribute(name, of: element) as? NSNumber else {
            throw AccessibilityReadError.unexpectedValue(name)
        }
        return number.boolValue
    }
}
