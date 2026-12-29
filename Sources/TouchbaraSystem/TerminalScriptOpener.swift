import AppKit
import Foundation

/// Opens a file with an application, as the system's workspace does. The live one is `WorkspaceScriptFileOpener`; the
/// tests pass a fake, so that no window opens.
public protocol ScriptFileOpening {
    /// Opens `urls` with the application at `applicationURL`. `completion` is called once with the error, or nil.
    func open(
        _ urls: [URL], withApplicationAt applicationURL: URL, completion: @escaping @Sendable (Error?) -> Void
    )
}

/// The failures of the Terminal fallback that the status line reports.
public enum TerminalScriptError: Error, Equatable {
    /// No application is registered for the Terminal bundle identifier, so the file cannot be opened.
    case terminalNotFound
}

/// The Terminal fallback of a script press. It opens the script's file by its file URL, with the
/// Terminal application, and never builds a shell or AppleScript command from the path, so a name with shell or
/// AppleScript text in it is only a file name.
public struct TerminalScriptOpener {
    /// The bundle identifier of Terminal.app.
    public static let bundleIdentifier = "com.apple.Terminal"

    private let opener: any ScriptFileOpening
    private let terminalURL: URL?

    /// `terminalURL` is the application that opens the file, or nil when Terminal cannot be found.
    public init(opener: any ScriptFileOpening, terminalURL: URL?) {
        self.opener = opener
        self.terminalURL = terminalURL
    }

    /// Opens the file at `path` in Terminal. `onFailure` is called with the error when Terminal is missing or the
    /// system refuses the open, and with nothing when the open succeeds.
    public func open(path: String, onFailure: @escaping @Sendable (Error) -> Void) {
        guard let terminalURL else {
            onFailure(TerminalScriptError.terminalNotFound)
            return
        }
        let fileURL = URL(fileURLWithPath: path)
        opener.open([fileURL], withApplicationAt: terminalURL) { error in
            if let error {
                onFailure(error)
            }
        }
    }
}

/// The live opener: the workspace opens the file with the application at the URL it is given.
public struct WorkspaceScriptFileOpener: ScriptFileOpening {
    public init() {}

    /// The URL of Terminal.app, found by its bundle identifier, or nil when the system has no such application.
    public static var terminalURL: URL? {
        NSWorkspace.shared.urlForApplication(withBundleIdentifier: TerminalScriptOpener.bundleIdentifier)
    }

    public func open(
        _ urls: [URL], withApplicationAt applicationURL: URL, completion: @escaping @Sendable (Error?) -> Void
    ) {
        NSWorkspace.shared.open(
            urls, withApplicationAt: applicationURL, configuration: NSWorkspace.OpenConfiguration()
        ) { _, error in
            completion(error)
        }
    }
}
