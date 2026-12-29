import CryptoKit
import Foundation
import TouchbaraCore

/// Reads a script file for the bar and for a press. A draw reads whether the file exists, its executable
/// bit, its size, its modification time and its first line, and never a hash. A press also hashes the contents, and
/// only when the file is an executable within the cap. A symbolic link is read as the file it leads to.
///
/// Each read opens the file once. The type, size, time and executable bit come from that open file, and so do
/// the first line and the hash, so the facts describe the bytes that were read. A draw whose file cannot be opened
/// (for example, one without read permission) reads its facts from the file's attributes, with no first line.
public struct ScriptFileInspector {
    /// Computes the lowercase SHA-256 of an open script file's contents in hexadecimal. It reads `handle` from its
    /// start, and throws when the file is larger than the cap.
    public typealias ContentHasher = (FileHandle) throws -> String

    /// Opens the file at `path` with the `open(2)` flags given, and returns its descriptor, or -1 with `errno` set.
    /// The tests pass a counting one.
    public typealias FileOpener = (_ path: String, _ flags: Int32) -> Int32

    /// The contents are hashed in pieces of this many bytes, so a large script is never held in memory whole.
    private static let hashChunkSize = 1_048_576
    /// How many symbolic links are followed before a path counts as a loop, which reads as missing.
    private static let maximumLinkDepth = 40

    private let hasher: ContentHasher
    private let opener: FileOpener

    /// `hasher` computes the hash that a press uses, and `opener` opens each file. The tests pass counting ones.
    public init(
        hasher: @escaping ContentHasher = ScriptFileInspector.sha256Hex(readingFrom:),
        opener: @escaping FileOpener = ScriptFileInspector.systemOpen
    ) {
        self.hasher = hasher
        self.opener = opener
    }

    /// The system's `open(2)`, which the inspector uses by default.
    public static func systemOpen(_ path: String, _ flags: Int32) -> Int32 {
        return open(path, flags)
    }

    /// The facts a draw uses. Nothing is hashed here. A path that is not absolute reads as missing, and so does one
    /// whose size or modification time cannot be read (fail closed).
    public func drawFacts(atPath path: String) -> ScriptFileFacts {
        guard let resolved = ScriptFileInspector.resolvedPath(of: path) else {
            return ScriptFileInspector.absentFacts(resolvedPath: nil)
        }
        guard let file = try? OpenedScriptFile(path: resolved, opener: opener) else {
            return ScriptFileInspector.attributeFacts(resolvedPath: resolved)
        }
        defer { file.close() }
        return file.facts(resolvedPath: resolved)
    }

    /// The facts a press uses: the draw facts, plus the hash of the contents when the file is an executable within
    /// the cap. The file is opened once, and the hash is read from that open file. Throws when such a file cannot
    /// be opened or read, so a press refuses rather than passing with no hash.
    public func pressFacts(atPath path: String) throws -> ScriptFileFacts {
        guard let resolved = ScriptFileInspector.resolvedPath(of: path) else {
            return ScriptFileInspector.absentFacts(resolvedPath: nil)
        }
        let file: OpenedScriptFile
        do {
            file = try OpenedScriptFile(path: resolved, opener: opener)
        } catch {
            return try ScriptFileInspector.unopenedPressFacts(resolvedPath: resolved, failure: error)
        }
        defer { file.close() }
        var facts = file.facts(resolvedPath: resolved)
        guard facts.exists, facts.isExecutable, facts.size <= ScriptRule.maximumCheckedSize else {
            return facts
        }
        facts.contentHash = try hasher(file.handle)
        return facts
    }

    /// The lowercase SHA-256 of the contents of `handle`, read from its start in chunks. The read never goes past
    /// one byte over the cap, and throws when more than the cap was there, so a file that grew past the cap is
    /// never read to its end.
    public static func sha256Hex(readingFrom handle: FileHandle) throws -> String {
        try handle.seek(toOffset: 0)
        var digest = SHA256()
        var total: Int64 = 0
        let readLimit = ScriptRule.maximumCheckedSize + 1
        while total < readLimit,
            let chunk = try handle.read(upToCount: Int(min(Int64(hashChunkSize), readLimit - total))),
            !chunk.isEmpty
        {
            total += Int64(chunk.count)
            digest.update(data: chunk)
        }
        guard total <= ScriptRule.maximumCheckedSize else { throw ScriptFileReadError.tooLarge }
        return digest.finalize().map { String(format: "%02x", $0) }.joined()
    }

    /// The lowercase SHA-256 of the file's contents in hexadecimal, read in chunks. Throws when the file cannot be
    /// opened, is not a regular file, or is larger than the cap.
    public static func sha256Hex(of url: URL) throws -> String {
        let file = try OpenedScriptFile(path: url.path, opener: ScriptFileInspector.systemOpen)
        defer { file.close() }
        guard file.isRegularFile else { throw ScriptFileReadError.notRegularFile }
        return try sha256Hex(readingFrom: file.handle)
    }

    /// The path that `path` leads to, following symbolic links one at a time, or nil when `path` is not absolute,
    /// holds a NUL byte (the system reads a path only up to one), or the links form a loop. A dangling link leads to
    /// the path it names, which is then missing. A relative link is joined to the folder of the link that holds it.
    /// Each path stays as text, with its ".." parts, so the system resolves them when it reads the file, as it does
    /// when it runs the file (fail closed).
    private static func resolvedPath(of path: String) -> String? {
        guard path.hasPrefix("/"), !path.utf8.contains(0) else { return nil }
        var current = path
        for _ in 0..<maximumLinkDepth {
            guard let destination = try? FileManager.default.destinationOfSymbolicLink(atPath: current) else {
                return current
            }
            current = destination.hasPrefix("/") ? destination : folder(of: current) + "/" + destination
        }
        return nil
    }

    /// The folder that holds `path`: the text before its last slash, or "/" for a name directly under the root.
    private static func folder(of path: String) -> String {
        guard let slash = path.lastIndex(of: "/"), slash != path.startIndex else { return "/" }
        return String(path[..<slash])
    }

    /// The facts of a path that holds nothing readable: no file, a dangling link, or a path that is not absolute.
    private static func absentFacts(resolvedPath: String?) -> ScriptFileFacts {
        ScriptFileFacts(
            exists: false, isExecutable: false, size: 0, modificationDate: .distantPast, firstLine: nil,
            contentHash: nil, resolvedPath: resolvedPath)
    }

    /// The facts of a path read by its attributes alone, with no first line and no contents. A draw uses them for a
    /// file it cannot open, such as one without read permission, so the bar still shows it as present. With no open
    /// file to judge, the executable bit is judged by name here, and a press never hashes such a file.
    private static func attributeFacts(resolvedPath: String) -> ScriptFileFacts {
        guard let attributes = try? FileManager.default.attributesOfItem(atPath: resolvedPath),
            let size = (attributes[.size] as? NSNumber)?.int64Value,
            let modified = attributes[.modificationDate] as? Date
        else {
            return absentFacts(resolvedPath: resolvedPath)
        }
        let isRegularFile = (attributes[.type] as? FileAttributeType) == .typeRegular
        return ScriptFileFacts(
            exists: true,
            isExecutable: isRegularFile && FileManager.default.isExecutableFile(atPath: resolvedPath),
            size: size, modificationDate: modified, firstLine: nil, contentHash: nil,
            resolvedPath: resolvedPath)
    }

    /// The press facts of a path that cannot be opened. A missing file, or one that cannot run, reads as its
    /// attribute facts. An executable within the cap that cannot be read throws the open's failure, so the press
    /// refuses rather than passing with no hash (fail closed).
    private static func unopenedPressFacts(resolvedPath: String, failure: Error) throws -> ScriptFileFacts {
        let facts = attributeFacts(resolvedPath: resolvedPath)
        guard facts.exists, facts.isExecutable, facts.size <= ScriptRule.maximumCheckedSize else {
            return facts
        }
        throw failure
    }
}

/// Why a script file could not be read for a press, or hashed. A press that throws refuses the run.
public enum ScriptFileReadError: Error, Equatable {
    /// The file could not be opened, or its status could not be read. `errno` is the system's reason.
    case cannotOpen(errno: Int32)
    /// The path leads to something other than a regular file, such as a folder or a FIFO.
    case notRegularFile
    /// More than `ScriptRule.maximumCheckedSize` bytes are in the file.
    case tooLarge
}

/// A script file opened once for reading. Its type, size, time and executable bit come from fstat on that open file,
/// and its first line and its contents are read from the same descriptor.
private struct OpenedScriptFile {
    /// Read-only. Non-blocking, so a FIFO opens at once and is then refused as not a file. No-follow, so a link at
    /// the final part of the path is not followed.
    private static let openFlags: Int32 = O_RDONLY | O_NONBLOCK | O_NOFOLLOW
    /// The first line is read to this many bytes at most, so a draw never reads far into a large file.
    private static let firstLineLimit = 1_024
    /// The seconds from 1970-01-01 to the reference date 2001-01-01, from which Foundation counts its dates.
    private static let secondsFrom1970To2001 = 978_307_200

    /// The open file. Its descriptor is closed when the handle is released, or by `close()`.
    let handle: FileHandle
    private let descriptor: Int32
    private let status: stat

    /// Opens `path` through `opener` and reads the status of the open file. Throws with `errno` when either fails.
    init(path: String, opener: ScriptFileInspector.FileOpener) throws {
        let opened = opener(path, Self.openFlags)
        guard opened >= 0 else { throw ScriptFileReadError.cannotOpen(errno: errno) }
        handle = FileHandle(fileDescriptor: opened, closeOnDealloc: true)
        descriptor = opened
        var info = stat()
        guard fstat(opened, &info) == 0 else { throw ScriptFileReadError.cannotOpen(errno: errno) }
        status = info
    }

    /// True when the open file is a regular file, the only kind of file that can be a script.
    var isRegularFile: Bool {
        (status.st_mode & S_IFMT) == S_IFREG
    }

    /// The facts of the open file. Only a regular file can be executable or have a first line.
    func facts(resolvedPath: String) -> ScriptFileFacts {
        ScriptFileFacts(
            exists: true,
            isExecutable: isExecutableByThisUser,
            size: Int64(status.st_size),
            modificationDate: modificationDate,
            firstLine: isRegularFile ? firstLine() : nil,
            contentHash: nil,
            resolvedPath: resolvedPath)
    }

    /// The modification time, built as Foundation builds the one `FileManager` reports: in the reference-date domain,
    /// so the two are bit-for-bit equal. An approval compares the time exactly.
    private var modificationDate: Date {
        let time = status.st_mtimespec
        let whole = TimeInterval(time.tv_sec - Self.secondsFrom1970To2001)
        return Date(timeIntervalSinceReferenceDate: whole + TimeInterval(time.tv_nsec) / 1_000_000_000)
    }

    /// True when this process may run the open file. The answer comes from the file's own mode bits and owner, as the
    /// system judges a file it runs. An access control list is not read, so a grant made only by one is not seen (fail
    /// closed). The answer is about the open file, so it describes the bytes the press hashes.
    var isExecutableByThisUser: Bool {
        guard isRegularFile else { return false }
        let mode = status.st_mode
        let user = geteuid()
        if user == 0 { return mode & (S_IXUSR | S_IXGRP | S_IXOTH) != 0 }
        if status.st_uid == user { return mode & S_IXUSR != 0 }
        if Self.isInGroup(status.st_gid) { return mode & S_IXGRP != 0 }
        return mode & S_IXOTH != 0
    }

    /// True when `group` is the effective group of this process, or one of its supplementary groups.
    private static func isInGroup(_ group: gid_t) -> Bool {
        if group == getegid() { return true }
        let count = getgroups(0, nil)
        guard count > 0 else { return false }
        var groups = [gid_t](repeating: 0, count: Int(count))
        let filled = getgroups(count, &groups)
        return groups.prefix(Int(max(filled, 0))).contains(group)
    }

    /// Closes the descriptor. Nothing is reported when the close fails, since the reads are already taken.
    func close() {
        try? handle.close()
    }

    /// The first line without its line break or the carriage return before it, read from offset 0 of the open file.
    /// Each byte is one character (Latin-1), so a byte that is not UTF-8 cannot hide the `#!` name. Nil when the read
    /// fails.
    private func firstLine() -> String? {
        var bytes = [UInt8](repeating: 0, count: Self.firstLineLimit)
        let count = bytes.withUnsafeMutableBytes { pread(descriptor, $0.baseAddress, $0.count, 0) }
        guard count >= 0 else { return nil }
        let line = bytes.prefix(count).prefix(while: { $0 != 0x0A })
        let withoutReturn = line.last == 0x0D ? line.dropLast() : line
        return String(withoutReturn.map { Character(Unicode.Scalar($0)) })
    }
}
