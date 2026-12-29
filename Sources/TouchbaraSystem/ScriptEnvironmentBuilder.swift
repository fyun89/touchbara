import Darwin
import Foundation

/// The account a script child's environment is built from: the login name, the home folder and the
/// login shell.
public struct ScriptAccount: Equatable, Sendable {
    public let name: String
    public let home: String
    public let shell: String

    public init(name: String, home: String, shell: String) {
        self.name = name
        self.home = home
        self.shell = shell
    }
}

/// Builds the environment a script child is given from the system's own sources: the path list in /etc/paths,
/// the account record, and the per-user temporary folder. Touchbara's own environment is never read.
public enum ScriptEnvironmentBuilder {
    /// The language every script child is given. It is a constant, never the language of Touchbara's own environment.
    public static let language = "en_US.UTF-8"
    /// The file that lists the system's path folders, one per line.
    public static let pathsFile = "/etc/paths"

    /// The environment for the account that runs Touchbara, read now. Nil when the account record or the per-user
    /// temporary folder cannot be read. A runner takes an environment, so none can be built without one and no script
    /// starts through it (fail closed).
    public static func current() -> ScriptEnvironment? {
        let pathsText = try? String(contentsOfFile: pathsFile, encoding: .utf8)
        return built(
            pathsFileText: pathsText, account: currentAccount(), temporaryFolder: userTemporaryFolder())
    }

    /// The environment built from the given sources and nothing else. Nil when the account, its home folder or its
    /// name, or the temporary folder is missing or empty. A missing path list gives no folders, so PATH holds the two
    /// Homebrew folders only.
    public static func built(
        pathsFileText: String?, account: ScriptAccount?, temporaryFolder: String?
    ) -> ScriptEnvironment? {
        guard let account, let temporaryFolder, !account.name.isEmpty, !account.home.isEmpty,
            !temporaryFolder.isEmpty
        else {
            return nil
        }
        return ScriptEnvironment(
            home: account.home, userName: account.name, shell: account.shell, language: language,
            temporaryFolder: temporaryFolder, pathEntries: pathEntries(in: pathsFileText))
    }

    /// The folders listed in `text`, one per line, in order. Blank lines and lines that start with # are skipped, and
    /// the spaces around each folder are trimmed. Nil text gives no folders.
    public static func pathEntries(in text: String?) -> [String] {
        (text ?? "")
            .split(whereSeparator: \.isNewline)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty && !$0.hasPrefix("#") }
    }

    /// The account record of the user this process runs as, or nil when there is none.
    private static func currentAccount() -> ScriptAccount? {
        guard let record = getpwuid(getuid()) else { return nil }
        return ScriptAccount(
            name: text(record.pointee.pw_name), home: text(record.pointee.pw_dir),
            shell: text(record.pointee.pw_shell))
    }

    /// The per-user temporary folder the system gives this user, or nil when it cannot be read.
    private static func userTemporaryFolder() -> String? {
        let size = confstr(_CS_DARWIN_USER_TEMP_DIR, nil, 0)
        guard size > 0 else { return nil }
        var buffer = [CChar](repeating: 0, count: size)
        guard confstr(_CS_DARWIN_USER_TEMP_DIR, &buffer, size) > 0 else { return nil }
        return String(cString: buffer)
    }

    /// The text a C string holds, or the empty text when the pointer is nil.
    private static func text(_ pointer: UnsafeMutablePointer<CChar>?) -> String {
        pointer.map { String(cString: $0) } ?? ""
    }
}
