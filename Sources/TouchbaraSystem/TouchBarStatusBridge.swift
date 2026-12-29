import CoreGraphics
import Foundation
import TouchbaraCore

/// Reads and sets the system Touch Bar status (DFRGetStatus, DFRSetStatus) and reads the virtual Touch Bar's size
/// (DFRGetScreenSize). Implements Core's `TouchBarStatusProviding`. Status 2 starts the virtual Touch Bar.
///
/// Check `unavailableReason` before use. When it is set, reads return 0 and writes do nothing, so the caller must
/// not enter the mirror.
public final class TouchBarStatusBridge: TouchBarStatusProviding {
    private typealias GetStatusFunction = @convention(c) () -> Int32
    private typealias SetStatusFunction = @convention(c) (Int32) -> Void
    private typealias ScreenSizeFunction = @convention(c) () -> CGSize

    private let getStatusFunction: GetStatusFunction?
    private let setStatusFunction: SetStatusFunction?
    private let screenSizeFunction: ScreenSizeFunction?

    /// Why the bridge is off, or nil when all three symbols were found.
    public let unavailableReason: String?

    public init(framework: PrivateFramework = PrivateFrameworks.dfr) {
        let get = framework.function("DFRGetStatus", as: GetStatusFunction.self)
        let set = framework.function("DFRSetStatus", as: SetStatusFunction.self)
        let size = framework.function("DFRGetScreenSize", as: ScreenSizeFunction.self)
        getStatusFunction = get
        setStatusFunction = set
        screenSizeFunction = size
        let checks: [(name: String, found: Bool)] = [
            (name: "DFRGetStatus", found: get != nil),
            (name: "DFRSetStatus", found: set != nil),
            (name: "DFRGetScreenSize", found: size != nil)
        ]
        unavailableReason = PrivateFramework.missingSymbolError(checks)?.description
    }

    public func readStatus() -> Int {
        guard let getStatusFunction else { return 0 }
        return Int(getStatusFunction())
    }

    public func setStatus(_ value: Int) {
        setStatusFunction?(Int32(truncatingIfNeeded: value))
    }

    /// The virtual Touch Bar's size in points, or nil when the symbol is missing.
    public func touchBarSize() -> CGSize? {
        screenSizeFunction.map { $0() }
    }
}
