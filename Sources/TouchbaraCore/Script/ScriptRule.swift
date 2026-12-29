/// The rules for a script button: the state a script is in, whether a file is AppleScript, and whether a
/// press may start a run. Pure: the System layer reads the file and passes the facts in.
public enum ScriptRule {
    /// The largest script that is checked and hashed: 50 MB, which is 52,428,800 bytes. A larger file is
    /// `tooLarge` before its approval or hash is looked at, so it is never hashed.
    public static let maximumCheckedSize: Int64 = 52_428_800

    /// The state of the script at `path` for the bar and for a press: `off` while script buttons are off, and otherwise
    /// the file's own state (`fileState`). Only `facts.contentHash` may be nil (a draw), so a draw may read `runnable`.
    /// A press uses `pressState`, which never answers `runnable` without the hash. The approval is looked up by `path`,
    /// the path the user chose, even when that path is a link.
    public static func state(
        path: String, facts: ScriptFileFacts, approvals: any ScriptApprovalStore, enabled: Bool
    ) -> ScriptState {
        guard enabled else { return .off }
        return fileState(path: path, facts: facts, approvals: approvals)
    }

    /// The state of the file at `path` alone, with the switch ignored: the first state after `off`, in the
    /// order of `ScriptState`, that applies. The button sheet reads it, so a file that cannot run keeps its own
    /// note and its disabled OK while script buttons are off. It never answers `off`.
    public static func fileState(
        path: String, facts: ScriptFileFacts, approvals: any ScriptApprovalStore
    ) -> ScriptState {
        if let refusal = fileRefusal(path: path, facts: facts) { return refusal }
        guard let approval = approvals.approval(forPath: path) else { return .notApproved }
        return matches(facts, approval) ? .runnable : .changed
    }

    /// The state the file itself refuses, or nil when the file may be approved and run: the path is not absolute or
    /// holds a NUL byte, the file is AppleScript (by name, by its first line, or through a link), it is missing or not
    /// executable, or it is larger than the cap. Shared by `state` and by the approval Add or OK records.
    static func fileRefusal(path: String, facts: ScriptFileFacts) -> ScriptState? {
        guard path.hasPrefix("/"), !path.utf8.contains(0) else { return .invalidPath }
        guard !refusedAsAppleScript(path: path, facts: facts) else { return .appleScript }
        guard facts.exists else { return .missing }
        guard facts.isExecutable else { return .notExecutable }
        guard facts.size <= maximumCheckedSize else { return .tooLarge }
        return nil
    }

    /// The answer a press acts on. It is `state`, except that a press never answers `runnable` without
    /// the hash of the contents: draw facts carry no hash, so a press given them answers `changed` and nothing starts.
    /// Pass the answer to `canStart`, which is the only decision to start a run.
    public static func pressState(
        path: String, facts: ScriptFileFacts, approvals: any ScriptApprovalStore, enabled: Bool
    ) -> ScriptState {
        let answer = state(path: path, facts: facts, approvals: approvals, enabled: enabled)
        return answer == .runnable && facts.contentHash == nil ? .changed : answer
    }

    /// True when the file is AppleScript: its last extension is `.scpt`, `.scptd` or `.applescript` in any letter
    /// case, or its first line is a `#!` line that names `osascript` as the interpreter. Whitespace or a NUL byte ends
    /// a word of that line, since the system may end the interpreter name at a NUL byte too (fail closed).
    public static func isAppleScript(path: String, firstLine: String?) -> Bool {
        if hasAppleScriptName(path) { return true }
        guard let line = firstLine, line.hasPrefix("#!") else { return false }
        let words = line.dropFirst(2).split(whereSeparator: { $0.isWhitespace || $0 == "\0" })
        return words.contains { word in
            word.split(separator: "/").last?.lowercased() == "osascript"
        }
    }

    /// True when a press may start a run: the state is runnable and no run is active for the button. Pass the
    /// answer of `pressState`, never the answer of `state` for draw facts.
    public static func canStart(_ state: ScriptState, runIsActive: Bool) -> Bool {
        state == .runnable && !runIsActive
    }

    /// AppleScript by the chosen path or by the file a link leads to, so a link cannot hide an AppleScript file.
    private static func refusedAsAppleScript(path: String, facts: ScriptFileFacts) -> Bool {
        if isAppleScript(path: path, firstLine: facts.firstLine) { return true }
        guard let resolved = facts.resolvedPath else { return false }
        return isAppleScript(path: resolved, firstLine: facts.firstLine)
    }

    /// True when the last path component ends in `.scpt`, `.scptd` or `.applescript`, in any letter case.
    private static func hasAppleScriptName(_ path: String) -> Bool {
        let name = (path.split(separator: "/").last.map { String($0) } ?? "").lowercased()
        return ["scpt", "scptd", "applescript"].contains { name.hasSuffix(".\($0)") }
    }

    /// The size and the time must match the approval. A press also carries a hash, which must match too. A draw
    /// has no hash and compares the size and the time only.
    private static func matches(_ facts: ScriptFileFacts, _ approval: ScriptApproval) -> Bool {
        guard facts.size == approval.size, facts.modificationDate == approval.modificationDate else {
            return false
        }
        guard let hash = facts.contentHash else { return true }
        return hash == approval.sha256
    }
}
