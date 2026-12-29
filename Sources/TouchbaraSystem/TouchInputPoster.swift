import AppKit
import CoreGraphics

/// Sends a touch into the virtual Touch Bar with DFRFoundationPostEventWithMouseActivity, looked up by name.
/// The point is in the Touch Bar's own space with a top-left origin. Core's `TouchBarScaling` produces it from a
/// point in the mirror view.
public final class TouchInputPoster {
    private typealias PostFunction = @convention(c) (UInt, CGPoint) -> Void

    private let postFunction: PostFunction?

    /// Why touch input is off, or nil when the symbol was found.
    public let unavailableReason: String?

    public init(framework: PrivateFramework = PrivateFrameworks.dfr) {
        let post = framework.function("DFRFoundationPostEventWithMouseActivity", as: PostFunction.self)
        postFunction = post
        let checks: [(name: String, found: Bool)] = [
            (name: "DFRFoundationPostEventWithMouseActivity", found: post != nil)
        ]
        unavailableReason = PrivateFramework.missingSymbolError(checks)?.description
    }

    /// Posts one mouse activity: a left mouse down, drag or up (the `NSEvent.EventType` values).
    public func post(_ type: NSEvent.EventType, at point: CGPoint) throws {
        guard let postFunction else {
            throw SystemError.missingSymbol("DFRFoundationPostEventWithMouseActivity")
        }
        postFunction(type.rawValue, point)
    }
}
