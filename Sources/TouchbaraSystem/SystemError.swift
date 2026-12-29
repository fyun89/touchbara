/// Errors from the system bridges. The description is shown to the user as it is, so it names what is missing.
public enum SystemError: Error, CustomStringConvertible {
    /// A private symbol is not on this Mac, so the feature that needs it is off.
    case missingSymbol(String)
    /// The feature needs a permission that is not granted yet.
    case permissionMissing(String)
    /// A system call failed. The text says which call.
    case failed(String)
    /// The device or the app cannot do this operation.
    case unsupported(String)
    /// An action this bridge refuses on purpose. The text is the whole message, shown as it is.
    case refused(String)
    /// A saved file exists but cannot be read or decoded. Nothing is reserved while this is the case.
    case unreadable(String)
    /// The saved Touch Bar status file exists but cannot be read or decoded. The mirror cannot be turned on or off
    /// while this is the case.
    case unreadableTouchBarStatus(String)

    public var description: String {
        switch self {
        case .missingSymbol(let name):
            return "The Mac does not provide \(name), so this feature is off"
        case .permissionMissing(let what):
            return "\(what) permission is missing"
        case .failed(let what):
            return "\(what) failed"
        case .unsupported(let what):
            return "\(what) is not supported here"
        case .refused(let message):
            return message
        case .unreadable(let path):
            return "The file \(path) could not be read, "
                + "so no space is reserved or restored until it can be read again"
        case .unreadableTouchBarStatus(let path):
            return "The file \(path) could not be read, "
                + "so the Touch Bar mirror cannot be turned on or off until it can be read again"
        }
    }
}
