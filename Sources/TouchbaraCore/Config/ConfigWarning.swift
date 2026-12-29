/// A problem in the config file that this version can still use: a value that is not
/// applied and takes its default for this run, or a key this version does not use, which is kept
/// as it was read. A warning never makes the file unusable.
public struct ConfigWarning: Equatable, Sendable {
    /// The key the warning is about, as the file writes it, such as `bar.height` or `note`.
    public let field: String
    /// The plain sentence for the menu and the notice: what is wrong, the value (cut to 40 characters), and
    /// what this run uses instead.
    public let message: String

    public init(field: String, message: String) {
        self.field = field
        self.message = message
    }
}
