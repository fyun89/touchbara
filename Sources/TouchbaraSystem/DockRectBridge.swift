import CoreGraphics
import Foundation
import TouchbaraCore

/// Reads and sets the Dock's reserved rect through the private SkyLight calls (SLSMainConnectionID,
/// SLSGetDockRectWithReason, SLSSetDockRectWithReason). Implements Core's `DockRectProviding`.
///
/// Reads can fail: `readCurrent()` then returns nil, and the caller skips that tick. `setRect` throws when the bridge is
/// off, when `canWrite` refuses the rect, or when SkyLight returns an error. Every SkyLight status code is checked in
/// `statusError`, the one place to change when a new code appears.
public final class DockRectBridge: DockRectProviding {
    private typealias ConnectionFunction = @convention(c) () -> Int32
    private typealias GetRectFunction =
        @convention(c) (
            Int32, UnsafeMutablePointer<CGRect>, UnsafeMutablePointer<Int32>
        ) -> Int32
    private typealias SetRectFunction = @convention(c) (Int32, CGRect, Int32) -> Int32

    private let connectionFunction: ConnectionFunction?
    private let getRectFunction: GetRectFunction?
    private let setRectFunction: SetRectFunction?
    /// Why the bridge is off, or nil when all three symbols were found.
    private let unavailable: SystemError?

    /// Why the bridge is off, or nil when all three symbols were found.
    public var unavailableReason: String? {
        unavailable?.description
    }

    /// The message from the last failed read, or nil after a success.
    public private(set) var lastFailure: String?

    public init(framework: PrivateFramework = PrivateFrameworks.skyLight) {
        let connection = framework.function("SLSMainConnectionID", as: ConnectionFunction.self)
        let get = framework.function("SLSGetDockRectWithReason", as: GetRectFunction.self)
        let set = framework.function("SLSSetDockRectWithReason", as: SetRectFunction.self)
        connectionFunction = connection
        getRectFunction = get
        setRectFunction = set
        unavailable = PrivateFramework.missingSymbolError([
            (name: "SLSMainConnectionID", found: connection != nil),
            (name: "SLSGetDockRectWithReason", found: get != nil),
            (name: "SLSSetDockRectWithReason", found: set != nil)
        ])
    }

    /// The Dock's current rect and reason, or nil when the bridge is off or the read fails.
    public func readCurrent() -> DockRect? {
        guard let connection = connectionFunction, let get = getRectFunction else {
            lastFailure = unavailableReason
            return nil
        }
        var rect = CGRect.zero
        var reason: Int32 = 0
        let status = get(connection(), &rect, &reason)
        if let error = Self.statusError(status, call: "Reading the Dock rect") {
            lastFailure = error.description
            return nil
        }
        lastFailure = nil
        return DockRect(rect: rect, reason: Int(reason))
    }

    /// Sets the Dock's rect and passes the system's reason value back unchanged. Throws when the bridge is off, the
    /// rect is refused by `canWrite`, or SkyLight refuses the write.
    public func setRect(_ value: DockRect) throws {
        guard let connection = connectionFunction, let set = setRectFunction else {
            throw unavailable ?? SystemError.failed("Setting the Dock rect")
        }
        guard Self.canWrite(value.rect) else {
            throw SystemError.failed("Setting a Dock rect with no width")
        }
        let status = set(connection(), value.rect, Int32(truncatingIfNeeded: value.reason))
        if let error = Self.statusError(status, call: "Setting the Dock rect") {
            throw error
        }
    }

    /// True when SkyLight takes `rect` as the Dock's rect. A rect with no height is taken when it has a width: that is
    /// the rect the Dock reports while it is auto-hidden, and Touchbara sets it back on quit. A rect with no width is
    /// refused.
    static func canWrite(_ rect: CGRect) -> Bool {
        rect.width > 0
    }

    /// The one place where SkyLight status codes are checked. Zero is success; any other code becomes an error that
    /// names the call and the code.
    private static func statusError(_ status: Int32, call: String) -> SystemError? {
        status == 0 ? nil : .failed("\(call) (SkyLight status \(status))")
    }
}
