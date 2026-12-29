import Foundation

/// A private framework opened with dlopen. Functions are looked up by name with dlsym. A missing framework or
/// symbol gives nil, and the caller turns that into a disabled feature with a message. Nothing here calls a symbol
/// that was not found, so a missing symbol never crashes the app.
public final class PrivateFramework {
    public let path: String
    private let handle: UnsafeMutableRawPointer?

    public init(path: String) {
        self.path = path
        handle = dlopen(path, RTLD_NOW)
    }

    /// The function called `name`, cast to `Function`. `Function` must be a `@convention(c)` type that matches the
    /// signature confirmed on this Mac. Nil when the framework or the symbol is missing.
    public func function<Function>(_ name: String, as type: Function.Type) -> Function? {
        guard let handle, let symbol = dlsym(handle, name) else { return nil }
        return unsafeBitCast(symbol, to: type)
    }

    /// The error that names every symbol in `checks` that was not found, or nil when all were found. Each bridge builds
    /// its `unavailableReason` from it, so the list and its wording are written in one place.
    static func missingSymbolError(_ checks: [(name: String, found: Bool)]) -> SystemError? {
        let missing = checks.filter { !$0.found }.map(\.name)
        return missing.isEmpty ? nil : .missingSymbol(missing.joined(separator: ", "))
    }
}
