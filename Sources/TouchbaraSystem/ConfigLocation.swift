import Foundation

/// The file that edit mode reads and writes. Pure. A config file that is a symbolic link is edited where it really is,
/// so a save writes the target and the link stays in place.
public enum ConfigLocation {
    public static func editedFile(for url: URL) -> URL {
        url.resolvingSymlinksInPath()
    }
}
