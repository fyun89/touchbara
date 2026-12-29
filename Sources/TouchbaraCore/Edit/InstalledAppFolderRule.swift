/// The folder rule for installed apps. It reads paths only and touches no file, so a test
/// can run it on any path.
public enum InstalledAppFolderRule {
    /// The folder levels under a root that an app or a link may sit at: directly in the root, or one folder down.
    private static let levels = 1...2

    /// True when `path` is an app bundle the folder rule keeps under `root`: a bundle name at one or two folder
    /// levels, with no hidden name and no bundle above it.
    public static func keeps(_ path: String, under root: String) -> Bool {
        guard let parts = partsBelow(path, root: root), let name = parts.last else { return false }
        return AppBundleName.isBundleName(name) && isListed(parts)
    }

    /// True when a folder or a link at `path` sits where the folder rule looks: one or two folder levels under `root`,
    /// with no hidden name and no bundle above it. The last name is not checked, so a link or an alias may be named
    /// freely, since the scan checks what it points to.
    public static func isListedLocation(_ path: String, under root: String) -> Bool {
        guard let parts = partsBelow(path, root: root) else { return false }
        return isListed(parts)
    }

    /// True when a link or an alias points to a place the folder rule lists: no bundle above its target, no hidden name
    /// in its path, and no Trash folder in its path. The target's own name is checked too, so a link
    /// to a hidden app is left out as the hidden app is. The scan checks that the target is a bundle name.
    public static func isListedTarget(_ path: String) -> Bool {
        let parts = path.split(separator: "/").map(String.init)
        let bundleAbove = parts.dropLast().contains(where: AppBundleName.isBundleName)
        let hidden = parts.contains(where: { $0.hasPrefix(".") })
        return !bundleAbove && !hidden && !parts.contains(where: isTrashName)
    }

    /// The names of a Trash folder: the user's Trash, and the Trash on another volume.
    private static let trashNames: Set<String> = [".trash", ".trashes"]

    /// True when `name` is the name of a Trash folder, in any case, as the default macOS volumes ignore case.
    private static func isTrashName(_ name: String) -> Bool {
        trashNames.contains(name.lowercased())
    }

    /// The location rule over the parts below a root: one or two levels, no hidden part, and no bundle above the
    /// last part.
    private static func isListed(_ parts: [String]) -> Bool {
        guard levels.contains(parts.count), !parts.contains(where: { $0.hasPrefix(".") }) else {
            return false
        }
        return !parts.dropLast().contains(where: AppBundleName.isBundleName)
    }

    /// The names between `root` and `path`, or nil when `path` is not inside `root`. A root may end in a slash.
    private static func partsBelow(_ path: String, root: String) -> [String]? {
        let base = root.hasSuffix("/") ? String(root.dropLast()) : root
        guard path.hasPrefix(base + "/") else { return nil }
        return path.dropFirst(base.count + 1).split(separator: "/").map(String.init)
    }
}
