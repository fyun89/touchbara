import Foundation

/// The names a builder button's target is known by: an app by its file name without ".app", a
/// web address by its host without "www.", and a script by its file name, with the extension in a row and
/// without it in a title.
public enum ButtonNames {
    /// The name of an app file, such as "Safari" for /Applications/Safari.app.
    public static func app(_ url: URL) -> String {
        url.deletingPathExtension().lastPathComponent
    }

    /// The name of a web address: its host without "www.", or the whole address when it has no host.
    public static func website(_ url: URL) -> String {
        guard let host = url.host, !host.isEmpty else { return url.absoluteString }
        return host.hasPrefix("www.") ? String(host.dropFirst(4)) : host
    }

    /// The file name of a script with its extension, as a Run Script row shows it. Empty for an empty path.
    public static func scriptFileName(_ path: String) -> String {
        path.isEmpty ? "" : URL(fileURLWithPath: path).lastPathComponent
    }

    /// The title of a script button: the file name without its extension. Empty for an empty path.
    public static func scriptTitle(_ path: String) -> String {
        path.isEmpty ? "" : URL(fileURLWithPath: path).deletingPathExtension().lastPathComponent
    }
}
