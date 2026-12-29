import Darwin
import Foundation

/// Reads Herdr's keys file, `.config/herdr-app/keys.json` in a home folder, as text. Touchbara only reads the file:
/// the type has no call that writes, creates, moves or deletes anything. A link is followed. The text is nil when the
/// file is missing, is not a regular file (a folder, a pipe or a device), is a link that reaches no regular file, is
/// over `sizeLimit` bytes, or is not UTF-8.
public struct HerdrKeysFile: Sendable {
    /// The largest keys file that is read, in bytes: 1 MB, which is 1,048,576 bytes. A file of exactly this size is
    /// read, and a file one byte larger is refused.
    public static let sizeLimit = 1_048_576

    private let url: URL

    /// The keys file of the home folder `homeDirectory`. The file is never created, so a missing file reads as nil.
    public init(homeDirectory: URL) {
        url = homeDirectory.appending(path: ".config/herdr-app/keys.json")
    }

    /// The text of the keys file, or nil when it cannot be read as described on the type.
    public func text() -> String? {
        // The file is opened without waiting for a writer, so a named pipe cannot hold the read. Its type is then
        // checked before any byte is read, and only a regular file within the limit is read.
        let descriptor = open(url.path(percentEncoded: false), O_RDONLY | O_NONBLOCK)
        guard descriptor >= 0 else {
            return nil
        }
        defer { close(descriptor) }
        var attributes = stat()
        guard fstat(descriptor, &attributes) == 0, (attributes.st_mode & S_IFMT) == S_IFREG,
            attributes.st_size <= off_t(Self.sizeLimit)
        else {
            return nil
        }
        // One byte past the limit is read, so a file that grew after the size check is still refused.
        guard let data = Self.readBytes(from: descriptor, upTo: Self.sizeLimit + 1),
            data.count <= Self.sizeLimit
        else {
            return nil
        }
        return String(data: data, encoding: .utf8)
    }

    /// Reads up to `limit` bytes from `descriptor`, retrying an interrupted read. Nil when a read fails.
    private static func readBytes(from descriptor: Int32, upTo limit: Int) -> Data? {
        var data = Data()
        var chunk = [UInt8](repeating: 0, count: 65_536)
        while data.count < limit {
            let wanted = min(chunk.count, limit - data.count)
            let count = chunk.withUnsafeMutableBytes { read(descriptor, $0.baseAddress, wanted) }
            if count < 0 {
                if errno == EINTR {
                    continue
                }
                return nil
            }
            if count == 0 {
                break
            }
            data.append(chunk, count: count)
        }
        return data
    }
}
