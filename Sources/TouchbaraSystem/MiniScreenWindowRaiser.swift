import ApplicationServices
import Foundation
import TouchbaraCore

/// Why one Accessibility call gave no result. A raise reads this to tell an app that did not answer in time,
/// which it then pauses for a while, from any other failure, which says nothing about the app's speed.
public enum AccessibilityWindowingError: Error, Equatable, Sendable {
    /// The app did not answer in time (AXError.cannotComplete). The caller pauses that app.
    case timedOut
    /// Any other failure of the call.
    case failed
}

/// The Accessibility calls a raiser needs, behind a protocol so a test can pass a fake and no test ever
/// raises a real window. It has no title, value or other text member: only the windows of an app, their
/// window numbers and their frames, and the three steps of a raise.
public protocol AccessibilityWindowing {
    /// One window of an app as this implementation holds it (the real one holds an `AXUIElement`).
    associatedtype Window
    /// The app's windows in the order Accessibility lists them, front to back.
    func windows(ofApp processID: pid_t) throws -> [Window]
    /// The window server's number for the window, or nil when it cannot be found: private lookup missing or
    /// failing.
    func windowNumber(of window: Window) -> CGWindowID?
    /// The window's frame in top-left-origin global points, or nil when it cannot be read. Throws `.timedOut`
    /// when the app did not answer the read in time, so the raiser can pause the app.
    func frame(of window: Window) throws -> CGRect?
    /// Step 1: the raise action on the window.
    func raise(_ window: Window) throws
    /// Step 2: sets the window as its app's main window.
    func makeMain(_ window: Window) throws
    /// Step 3: sets the app frontmost.
    func makeFrontmost(app processID: pid_t) throws
}

/// The step of a raise that failed, so the caller can say which call gave no result.
public enum MiniScreenRaiseStep: Equatable, Sendable {
    /// Reading the app's window list.
    case listWindows
    /// The raise action on the window.
    case raise
    /// Setting the window as its app's main window.
    case makeMain
    /// Making the app frontmost.
    case makeFrontmost
}

/// What one raise did.
public enum MiniScreenRaiseOutcome: Equatable, Sendable {
    /// All three steps succeeded.
    case raised
    /// This process has no Accessibility permission: nothing was called.
    case notTrusted
    /// The read gate pauses this app: nothing was called.
    case appPaused
    /// The windows were read and none of them is the window the tap named: nothing was raised.
    case noMatchingWindow
    /// That step failed, and the later steps were not tried.
    case failed(MiniScreenRaiseStep)
}

/// Raises the window a tap on the mini screen names: it asks for the Accessibility permission, asks the read
/// gate, reads the app's windows, lets `MiniScreenWindowMatch` pick the one the tap named, and then raises it,
/// makes it main and makes its app frontmost. The Accessibility calls sit behind `AccessibilityWindowing`, so
/// a test passes a fake. No window title or other text is ever read, and the app is never activated with
/// `NSRunningApplication.activate`.
public final class MiniScreenWindowRaiser<Windowing: AccessibilityWindowing> {
    /// The Accessibility calls of the app a tap names.
    private let windowing: Windowing
    /// The gate that pauses an app whose call timed out.
    private let gate: AccessibilityReadGate
    /// Whether this process is trusted for Accessibility. It is asked on every raise, never remembered.
    private let isTrusted: () -> Bool

    /// `windowing` makes the Accessibility calls, `gate` pauses an app that timed out, and `isTrusted`
    /// answers whether this process is trusted for Accessibility.
    public init(windowing: Windowing, gate: AccessibilityReadGate, isTrusted: @escaping () -> Bool) {
        self.windowing = windowing
        self.gate = gate
        self.isTrusted = isTrusted
    }

    /// Raises the window `windowNumber` (frame `bounds`) of process `ownerPID`. The order is: the permission,
    /// then the gate, then the window list with each window's frame, then the choice, then the three raising
    /// steps, and a raise stops at the first one that gives no result. Only a call that timed out pauses its
    /// app, and a frame read that timed out is such a call.
    public func raise(windowNumber: CGWindowID, bounds: CGRect, ownerPID: pid_t) -> MiniScreenRaiseOutcome {
        if let blocked = blockedBeforeAnyCall(of: ownerPID) {
            return blocked
        }
        let windows: [Windowing.Window]
        let candidates: [AccessibilityWindowCandidate]
        do {
            windows = try windowing.windows(ofApp: ownerPID)
            candidates = try windows.map { try candidate(of: $0) }
        } catch {
            return outcome(for: error, at: .listWindows, of: ownerPID)
        }
        guard let index = MiniScreenWindowMatch.index(of: windowNumber, bounds: bounds, in: candidates) else {
            return .noMatchingWindow
        }
        return performSteps(on: windows[index], of: ownerPID)
    }

    /// The outcome of a raise that stops before any call on `windowing`: `.notTrusted` when this process is
    /// not trusted for Accessibility, and `.appPaused` when the gate pauses the app `ownerPID`. Nil when the
    /// raise may go ahead. Trust is asked here and nowhere else, on every raise, and the gate is read here,
    /// so an app that timed out is not called again while its pause lasts.
    private func blockedBeforeAnyCall(of ownerPID: pid_t) -> MiniScreenRaiseOutcome? {
        guard isTrusted() else { return .notTrusted }
        guard gate.allowsRead(of: ownerPID) else { return .appPaused }
        return nil
    }

    /// One window as the choice sees it: its window number, from the private lookup, and its frame. Either is
    /// nil when that read gave nothing, and the window keeps its place in the list either way. A frame read
    /// the app did not answer in time throws, so the raise stops there and the gate hears of it.
    private func candidate(of window: Windowing.Window) throws -> AccessibilityWindowCandidate {
        let number = windowing.windowNumber(of: window)
        let frame = try windowing.frame(of: window)
        return AccessibilityWindowCandidate(windowNumber: number, frame: frame)
    }

    /// The three raising steps on the window the choice picked, in order: raise it, set it as its app's main
    /// window, and make its app frontmost. The first throw stops the later steps, so a window is never left
    /// in a state the next step would have to undo.
    private func performSteps(on window: Windowing.Window, of ownerPID: pid_t) -> MiniScreenRaiseOutcome {
        var step: MiniScreenRaiseStep = .raise
        do {
            try windowing.raise(window)
            step = .makeMain
            try windowing.makeMain(window)
            step = .makeFrontmost
            try windowing.makeFrontmost(app: ownerPID)
            return .raised
        } catch {
            return outcome(for: error, at: step, of: ownerPID)
        }
    }

    /// The outcome of a step that threw: `.failed(step)`, since a step that failed leaves the window in a
    /// state the next step cannot fix. When the throw says the app did not answer in time, the gate is told,
    /// so the next raise of that app gives `.appPaused` until the pause ends. A plain failure, or any other
    /// error type, says nothing about the app's speed and leaves the gate alone.
    private func outcome(
        for error: Error, at step: MiniScreenRaiseStep, of ownerPID: pid_t
    ) -> MiniScreenRaiseOutcome {
        if let windowingError = error as? AccessibilityWindowingError, windowingError == .timedOut {
            gate.recordTimeout(of: ownerPID)
        }
        return .failed(step)
    }
}

/// The real Accessibility calls: the windows of an app, their window server numbers, their frames, and the
/// three raising steps. No window title or other text is read. The private lookup for the window numbers is
/// injected, so a process without the symbol gives nil numbers and then only the frame match names a window.
public struct SystemAccessibilityWindowing: AccessibilityWindowing {
    /// One window of an app: its Accessibility element.
    public typealias Window = AXUIElement

    /// The private call that gives the window server's number of an Accessibility window. It is found with
    /// dlsym, so no header is needed.
    public typealias WindowNumberFunction =
        @convention(c) (AXUIElement, UnsafeMutablePointer<CGWindowID>) -> AXError

    /// The private call, or nil when this process does not have the symbol.
    private let windowNumberFunction: WindowNumberFunction?

    /// `windowNumberFunction` finds a window's number. The default looks the private call up in this process.
    public init(windowNumberFunction: WindowNumberFunction? = Self.systemWindowNumberFunction()) {
        self.windowNumberFunction = windowNumberFunction
    }

    /// Looks the private call up with dlsym. Nil when this process does not have the symbol, and then every
    /// window number is nil.
    public static func systemWindowNumberFunction() -> WindowNumberFunction? {
        // RTLD_DEFAULT is ((void *) -2) in <dlfcn.h>. Swift does not import that macro, so the handle is
        // spelled out.
        let rtldDefault = UnsafeMutableRawPointer(bitPattern: -2)
        guard let symbol = dlsym(rtldDefault, "_AXUIElementGetWindow") else { return nil }
        return unsafeBitCast(symbol, to: WindowNumberFunction.self)
    }

    /// The app's windows in the order Accessibility lists them, front to back. Each window is given the
    /// messaging timeout too, since a window is its own accessibility object and the app's timeout does not
    /// reach it.
    public func windows(ofApp processID: pid_t) throws -> [AXUIElement] {
        let app = AXUIElementCreateApplication(processID)
        setMessagingTimeout(on: app)
        var raw: CFTypeRef?
        let status = AXUIElementCopyAttributeValue(app, kAXWindowsAttribute as CFString, &raw)
        try check(status)
        guard let raw, let windows = raw as? [AXUIElement] else {
            throw AccessibilityWindowingError.failed
        }
        windows.forEach { setMessagingTimeout(on: $0) }
        return windows
    }

    /// The window server's number for `window`, or nil when the private lookup is missing or the call fails.
    public func windowNumber(of window: AXUIElement) -> CGWindowID? {
        guard let function = windowNumberFunction else { return nil }
        var number: CGWindowID = 0
        return function(window, &number) == .success ? number : nil
    }

    /// The window's frame in top-left-origin global points, or nil when either its position or its size
    /// cannot be read. Throws `.timedOut` when either read is not answered in time.
    public func frame(of window: AXUIElement) throws -> CGRect? {
        guard let origin = try position(of: window), let size = try size(of: window) else { return nil }
        return CGRect(origin: origin, size: size)
    }

    /// Step 1: the raise action on `window`.
    public func raise(_ window: AXUIElement) throws {
        try check(AXUIElementPerformAction(window, kAXRaiseAction as CFString))
    }

    /// Step 2: sets `window` as the main window of its app.
    public func makeMain(_ window: AXUIElement) throws {
        try check(AXUIElementSetAttributeValue(window, kAXMainAttribute as CFString, kCFBooleanTrue))
    }

    /// Step 3: sets the app of `processID` frontmost. The app element is given the messaging timeout too,
    /// since it is its own accessibility object.
    public func makeFrontmost(app processID: pid_t) throws {
        let app = AXUIElementCreateApplication(processID)
        setMessagingTimeout(on: app)
        try check(AXUIElementSetAttributeValue(app, kAXFrontmostAttribute as CFString, kCFBooleanTrue))
    }

    /// The window's position, or nil when the read or the conversion fails. Throws `.timedOut` on a timeout.
    private func position(of window: AXUIElement) throws -> CGPoint? {
        try axValue(of: window, kAXPositionAttribute as CFString, as: .cgPoint, initial: CGPoint.zero)
    }

    /// The window's size, or nil when the read or the conversion fails. Throws `.timedOut` on a timeout.
    private func size(of window: AXUIElement) throws -> CGSize? {
        try axValue(of: window, kAXSizeAttribute as CFString, as: .cgSize, initial: CGSize.zero)
    }

    /// The AXValue attribute `attribute` of `window` read as `Value`, or nil when the read fails, when the
    /// value is not an AXValue, or when it is not of `type`. `initial` is the storage the conversion writes.
    /// A read the app did not answer in time throws `.timedOut`, so the caller can pause the app.
    private func axValue<Value>(
        of window: AXUIElement, _ attribute: CFString, as type: AXValueType, initial: Value
    ) throws -> Value? {
        var raw: CFTypeRef?
        let status = AXUIElementCopyAttributeValue(window, attribute, &raw)
        if status == .cannotComplete {
            throw Self.error(for: status)
        }
        guard status == .success, let raw, CFGetTypeID(raw) == AXValueGetTypeID() else { return nil }
        var result = initial
        let converted = withUnsafeMutableBytes(of: &result) { buffer in
            AXValueGetValue(unsafeBitCast(raw, to: AXValue.self), type, buffer.baseAddress!)
        }
        return converted ? result : nil
    }

    /// Throws when an Accessibility call's status is not `.success`, and does nothing when it is.
    private func check(_ status: AXError) throws {
        guard status == .success else { throw Self.error(for: status) }
    }

    /// The error a failed status gives: a call the app did not answer in time gives `.timedOut`, and any
    /// other status gives `.failed`.
    private static func error(for status: AXError) -> AccessibilityWindowingError {
        status == .cannotComplete ? .timedOut : .failed
    }

    /// Sets the messaging timeout on `element`, so a hung app fails a call quickly instead of stalling the
    /// main run loop. The result is not read: a call without a timeout of its own still answers or fails.
    private func setMessagingTimeout(on element: AXUIElement) {
        _ = AXUIElementSetMessagingTimeout(element, FocusedWindowAccessor.messagingTimeout)
    }
}
