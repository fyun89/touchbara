import Foundation
import TouchbaraCore

/// What edit mode finds in the config file when it starts. The file's own groups are used, so a hand edit
/// made after launch is not overwritten. A file that cannot be read or used leaves Edit Bar off, and
/// `message` says why. A file with warnings is usable, so Edit Bar stays on with its bad values at their
/// defaults.
public enum EditConfigEntry: Equatable, Sendable {
    /// There is no file. Edit mode starts from the config in memory, and a save creates the file.
    case missing
    /// The file as it is now, with the bytes that a save checks against.
    case loaded(ConfigDocument, entryData: Data)
    /// A usable file with warnings. Edit Bar starts on it, and the warnings go to the menu.
    case loadedWithWarnings(ParsedConfig, entryData: Data)
    /// The file cannot be used. `message` names the file and says why.
    case invalid(message: String)

    /// Reads `fileURL` through `access`, then parses the bytes with `ConfigParser`, the one reader in Core.
    /// Edit Bar never creates, renames or writes the file. An old-format file is not set aside here:
    /// the launch flow asks about it first. A file that the launch gate blocks gives the gate's message.
    public static func read(fileURL: URL, access: any ConfigFileAccess) -> EditConfigEntry {
        report(fileURL: fileURL, access: access).entry
    }

    /// The same read as `read`, with the notice for a file that cannot be used. The notice names the
    /// file and the plain reason only, so it has no folder path. A missing file, a usable file, a file the
    /// gate blocks and the old format have no notice: the launch flow and the menu cover them.
    public static func report(fileURL: URL, access: any ConfigFileAccess) -> EditConfigReport {
        let data: Data?
        do {
            data = try access.read(fileURL)
        } catch let blocked as ConfigFileAccessBlocked {
            return EditConfigReport(entry: .invalid(message: blocked.message), issue: nil)
        } catch {
            let reason = error.localizedDescription
            return EditConfigReport(
                entry: .invalid(message: "Config file \(fileURL.path) could not be read: \(reason)"),
                issue: .unusable(reason: "the file could not be read: \(reason)"))
        }
        guard let data else {
            return EditConfigReport(entry: .missing, issue: nil)
        }
        switch ConfigParser.parse(data) {
        case .document(let document):
            return EditConfigReport(entry: .loaded(document, entryData: data), issue: nil)
        case .warned(let parsed):
            return EditConfigReport(entry: .loadedWithWarnings(parsed, entryData: data), issue: nil)
        case .unusable(let message):
            return EditConfigReport(
                entry: .invalid(message: "Config file \(fileURL.path) could not be used: \(message)"),
                issue: ConfigIssue.refusedFile(message))
        case .oldFormat:
            return EditConfigReport(
                entry: .invalid(
                    message: "Config file \(fileURL.path) is in the old format. "
                        + "Touchbara asks at launch, so Edit Bar is off until then."),
                issue: nil)
        }
    }
}

/// What edit mode found, with the notice for a file it cannot use. `issue` is nil when there is nothing to
/// raise.
public struct EditConfigReport: Equatable, Sendable {
    /// What edit mode starts from.
    public let entry: EditConfigEntry
    /// The notice for a file that cannot be used, or nil.
    public let issue: ConfigIssue?
}
