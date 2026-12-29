import Dispatch
import Foundation
import IOSurface

/// Streams the virtual Touch Bar's picture. The stream is created with SLSDFRDisplayStreamCreate and started and
/// stopped with CGDisplayStreamStart and CGDisplayStreamStop, all looked up by name in DFRFoundation. Frames arrive
/// on the main queue. Without Screen Recording permission no frame arrives.
public final class TouchBarFrameStream {
    /// The three framework functions. They are internal so that tests can pass fakes through
    /// `init(create:start:stop:)`.
    typealias CreateFunction =
        @convention(c) (
            Int32, UnsafeMutableRawPointer?, UnsafeRawPointer?
        ) -> UnsafeMutableRawPointer?
    typealias StreamFunction = @convention(c) (UnsafeMutableRawPointer) -> Int32
    private typealias FrameBlock =
        @convention(block) (Int32, UInt64, IOSurfaceRef?, UnsafeRawPointer?) -> Void

    /// The step at which the stream failed to start. `message` is the sentence that the bar and the log show.
    public enum StartFailure: Equatable {
        /// A symbol the stream needs is not on this Mac. The text names the missing symbols.
        case unavailableSymbol(String)
        /// SLSDFRDisplayStreamCreate returned no stream.
        case streamCreationReturnedNil
        /// CGDisplayStreamStart returned a non-zero error code.
        case startReturnedError(code: Int32)

        /// The step in words, without the sentence around it.
        var detail: String {
            switch self {
            case .unavailableSymbol(let names):
                return "unavailable symbol: \(names)"
            case .streamCreationReturnedNil:
                return "stream creation returned nil"
            case .startReturnedError(let code):
                return "start returned error code \(code)"
            }
        }

        /// The sentence the bar and the log show: the picture did not start, and this is the step that failed.
        public var message: String {
            "The Touch Bar picture could not start: \(detail)"
        }

        /// The same sentence with a failed restore of the system's Touch Bar status after it, so that both
        /// failures show in one line. Without a restore failure it is `message`.
        public func message(restoreFailure: String?) -> String {
            guard let restoreFailure else { return message }
            return "\(message). \(restoreFailure)"
        }
    }

    private let createFunction: CreateFunction?
    private let startFunction: StreamFunction?
    private let stopFunction: StreamFunction?
    /// The names of the symbols that were not found, in the order they are checked.
    private let missingSymbols: [String]
    private var stream: UnsafeMutableRawPointer?
    /// The callback of the running stream. Nil while the stream is stopped, so a frame that arrives late is dropped.
    private var onFrame: ((IOSurfaceRef) -> Void)?
    /// The block that the framework calls. It is made once and kept for the life of this object, because the framework
    /// may still call it after `stop` returns, and whether it keeps its own copy is not confirmed on this Mac.
    private lazy var frameBlock: FrameBlock = { [weak self] _, _, surface, _ in
        guard let surface else { return }
        self?.onFrame?(surface)
    }

    /// Why the stream is off, or nil when all symbols were found.
    public let unavailableReason: String?

    public convenience init(framework: PrivateFramework = PrivateFrameworks.dfr) {
        self.init(
            create: framework.function("SLSDFRDisplayStreamCreate", as: CreateFunction.self),
            start: framework.function("CGDisplayStreamStart", as: StreamFunction.self),
            stop: framework.function("CGDisplayStreamStop", as: StreamFunction.self))
    }

    /// Built from the three functions, each nil when its symbol is missing. Tests pass fakes here.
    init(create: CreateFunction?, start: StreamFunction?, stop: StreamFunction?) {
        createFunction = create
        startFunction = start
        stopFunction = stop
        let checks: [(name: String, found: Bool)] = [
            (name: "SLSDFRDisplayStreamCreate", found: create != nil),
            (name: "CGDisplayStreamStart", found: start != nil),
            (name: "CGDisplayStreamStop", found: stop != nil)
        ]
        missingSymbols = checks.filter { !$0.found }.map(\.name)
        unavailableReason = PrivateFramework.missingSymbolError(checks)?.description
    }

    /// Starts the stream and calls `onFrame` on the main queue for every frame. Returns nil when the stream runs, and
    /// otherwise the step at which it failed to start. Calling it while the stream runs does nothing and returns nil.
    public func start(onFrame: @escaping (IOSurfaceRef) -> Void) -> StartFailure? {
        guard stream == nil else { return nil }
        guard let createCall = createFunction, let startCall = startFunction else {
            return .unavailableSymbol(missingSymbols.joined(separator: ", "))
        }
        self.onFrame = onFrame
        let queue = Unmanaged.passUnretained(DispatchQueue.main).toOpaque()
        let blockPointer = unsafeBitCast(frameBlock, to: UnsafeRawPointer.self)
        guard let created = createCall(0, queue, blockPointer) else {
            self.onFrame = nil
            return .streamCreationReturnedNil
        }
        stream = created
        let code = startCall(created)
        guard code == 0 else {
            stop()
            return .startReturnedError(code: code)
        }
        return nil
    }

    /// Stops the stream when it runs. The stream object is not released: whether the object returned by
    /// SLSDFRDisplayStreamCreate is retained is not confirmed on this Mac, and a wrong release would crash the app.
    /// The cost is one small object per mirror session. The frame block stays alive, and clearing `onFrame` makes any
    /// late call a no-op.
    public func stop() {
        guard let running = stream else { return }
        if let stopCall = stopFunction { _ = stopCall(running) }
        stream = nil
        onFrame = nil
    }
}
