import Foundation
import Testing
import TouchbaraCore

@testable import TouchbaraSystem

/// Replaces the contents of the file at `url` in place, so its inode and permission bits stay as they were.
func overwrite(_ url: URL, with contents: String) throws {
    try Data(contents.utf8).write(to: url)
}

/// Writes `contents` as the file `name` in `folder` with the permission bits `mode`, and returns its URL.
func writeScript(_ contents: String, named name: String, in folder: URL, mode: Int = 0o755) throws -> URL {
    let url = folder.appending(path: name)
    try overwrite(url, with: contents)
    try setPermissions(mode, of: url)
    return url
}

/// Sets the permission bits of the file or folder at `url`.
func setPermissions(_ mode: Int, of url: URL) throws {
    try FileManager.default.setAttributes([.posixPermissions: mode], ofItemAtPath: url.path)
}

/// Sets the modification time of the file or folder at `url`.
func setModified(_ date: Date, of url: URL) throws {
    try FileManager.default.setAttributes([.modificationDate: date], ofItemAtPath: url.path)
}

/// The current time, cut to the whole second. A modification time that has a fraction of a second may come
/// back from the file system rounded, so the tests use whole seconds and compare exactly.
func wholeSecondNow() -> Date {
    Date(timeIntervalSince1970: Date().timeIntervalSince1970.rounded(.down))
}

/// Creates the file at `url` with exactly `size` bytes and no contents written, so a file at the 50 MB cap
/// takes no disk space.
func makeSparseFile(at url: URL, size: Int64) throws {
    try Data().write(to: url)
    let handle = try FileHandle(forWritingTo: url)
    try handle.truncate(atOffset: UInt64(size))
    try handle.close()
}

/// The state the rule gives the script at `url`, read the way the bar reads it (a draw) or the way a press
/// reads it, with the switch and the approvals of `store`.
func scriptState(_ url: URL, store: any ScriptApprovalStore, asPress: Bool) throws -> ScriptState {
    let inspector = ScriptFileInspector()
    let facts: ScriptFileFacts
    if asPress {
        facts = try inspector.pressFacts(atPath: url.path)
    } else {
        facts = inspector.drawFacts(atPath: url.path)
    }
    return ScriptRule.state(
        path: url.path, facts: facts, approvals: store, enabled: store.scriptButtonsEnabled)
}

/// Approves the script at `url` as Add or OK does: the press reading of the file, made into an approval for its
/// path. Nothing is recorded when the reading cannot make one.
func approve(_ url: URL, in store: any ScriptApprovalStore) throws {
    let facts = try ScriptFileInspector().pressFacts(atPath: url.path)
    store.setApproval(ScriptApproval(approving: facts), forPath: url.path)
}

/// Stands in for UserDefaults in the tests. It keeps the values in memory, so no test writes a preferences suite
/// and no test reaches the real preferences.
final class InMemoryScriptPreferences: ScriptPreferences {
    private var values: [String: Any] = [:]

    func bool(forKey key: String) -> Bool {
        values[key] as? Bool ?? false
    }

    func data(forKey key: String) -> Data? {
        values[key] as? Data
    }

    func set(_ value: Any?, forKey key: String) {
        values[key] = value
    }

    func removeObject(forKey key: String) {
        values[key] = nil
    }
}
