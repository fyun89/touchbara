import Foundation
import TouchbaraCore

/// What a scan of the Applications folders found: the apps, root by root in the order the
/// roots were given, and the roots that exist but cannot be read. A root that does not exist is skipped silently.
public struct InstalledAppScan: Equatable, Sendable {
    /// The apps found, root by root, and within a root in A to Z order.
    public let apps: [InstalledAppEntry]
    /// The paths of the roots that exist but cannot be read.
    public let unreadableRoots: [String]
    /// The number of roots that exist and could be read.
    public let readableFolderCount: Int

    /// True when no folder could be read, and at least one folder exists and failed. The Hidden list reports that the
    /// folders cannot be read only then. A missing folder is not a folder that failed.
    public var noFolderCanBeRead: Bool {
        readableFolderCount == 0 && !unreadableRoots.isEmpty
    }
}

/// Lists the apps in the Applications folders by the folder rule of the Hidden list. The roots
/// are given, so the tests scan temporary folders and only the app reads the real Applications folders.
public struct InstalledAppScanner: Sendable {
    /// The folders to scan, in the order their apps are listed.
    public let roots: [URL]
    /// The mount points a link's or an alias's target may be on. The scan asks which mount point holds the target
    private let startupMountPoints: Set<String>

    /// Makes a scanner for `roots`. `startupMountPoints` are the mount points of the startup disk, where a link or an
    /// alias may point. The default is the system and data volumes. A test gives its own set, since a second volume is
    /// not there to scan.
    public init(
        roots: [URL],
        startupMountPoints: Set<String> = InstalledAppScanner.defaultStartupMountPoints
    ) {
        self.roots = roots
        self.startupMountPoints = startupMountPoints
    }

    /// The folders the Hidden list reads: /Applications, the user's Applications folder under `home`, and
    /// /System/Applications, in the order the first copy of a bundle id wins.
    public static func standardRoots(home: URL) -> [URL] {
        [
            URL(fileURLWithPath: "/Applications", isDirectory: true),
            home.appending(path: "Applications", directoryHint: .isDirectory),
            URL(fileURLWithPath: "/System/Applications", isDirectory: true)
        ]
    }

    /// Scans every root that exists. A root that cannot be listed is reported by its path, and the other roots are
    /// still scanned. A missing root is skipped without a report.
    public func scan() -> InstalledAppScan {
        var apps: [InstalledAppEntry] = []
        var unreadable: [String] = []
        var readable = 0
        for root in roots where FileManager.default.fileExists(atPath: root.path) {
            do {
                apps += try listApps(in: root)
                readable += 1
            } catch {
                unreadable.append(root.path)
            }
        }
        return InstalledAppScan(apps: apps, unreadableRoots: unreadable, readableFolderCount: readable)
    }

    /// The apps directly in `root`, and those one folder level down. A root that exists but cannot be listed throws.
    private func listApps(in root: URL) throws -> [InstalledAppEntry] {
        try Self.sortedChildren(of: root).flatMap { child in entries(at: child, root: root, level: 1) }
    }

    /// The entries of one candidate at folder `level` under `root`. A link or an alias is an app when it sits in a
    /// listed location and points to a bundle. A bundle is an app when the folder rule keeps it. A plain folder at
    /// level 1 is looked into once. Hidden names are skipped.
    private func entries(at url: URL, root: URL, level: Int) -> [InstalledAppEntry] {
        guard !url.lastPathComponent.hasPrefix("."),
            let values = try? url.resourceValues(
                forKeys: [.isSymbolicLinkKey, .isAliasFileKey, .isDirectoryKey, .isPackageKey])
        else { return [] }
        if values.isSymbolicLink == true || values.isAliasFile == true {
            return linkEntries(url, isSymbolicLink: values.isSymbolicLink == true, root: root)
        }
        guard values.isDirectory == true else { return [] }
        return folderEntries(url, root: root, level: level, isPackage: values.isPackage == true)
    }

    /// The app a link or an alias stands for, listed under the link's own name at the path it points to. It is listed
    /// only when the link sits in a listed location and points to a bundle folder that the folder rule lists, on one of
    /// the startup mount points. A target with a hidden name or in a hidden folder, a target inside another bundle, a
    /// target in a Trash folder, and a target on another volume are left out.
    private func linkEntries(_ link: URL, isSymbolicLink: Bool, root: URL) -> [InstalledAppEntry] {
        guard InstalledAppFolderRule.isListedLocation(link.path, under: root.path),
            let target = Self.targetOf(link, isSymbolicLink: isSymbolicLink),
            AppBundleName.isBundleName(target.lastPathComponent),
            InstalledAppFolderRule.isListedTarget(target.path),
            Self.isOnStartupVolume(target, mountPoints: startupMountPoints),
            Self.isDirectory(target)
        else { return [] }
        let name = AppBundleName.plainName(ofFileName: link.lastPathComponent)
        return Self.bundleEntries(name: name, bundle: target)
    }

    /// Where a link or an alias points, in the real spelling of its path (so "/var" reads as "/private/var"), or nil
    /// when that cannot be read.
    private static func targetOf(_ link: URL, isSymbolicLink: Bool) -> URL? {
        if isSymbolicLink {
            return link.resolvingSymlinksInPath()
        }
        return (try? URL(resolvingAliasFileAt: link, options: [.withoutUI, .withoutMounting]))?
            .resolvingSymlinksInPath()
    }

    /// The entries a folder gives. A bundle is an app when the folder rule keeps it, and it is never looked into. A
    /// package that is not an app is left out, and a plain folder is looked into only at level 1.
    private func folderEntries(
        _ folder: URL, root: URL, level: Int, isPackage: Bool
    ) -> [InstalledAppEntry] {
        if AppBundleName.isBundleName(folder.lastPathComponent) {
            guard InstalledAppFolderRule.keeps(folder.path, under: root.path) else { return [] }
            return Self.bundleEntries(
                name: AppBundleName.plainName(ofFileName: folder.lastPathComponent), bundle: folder)
        }
        guard !isPackage, level == 1, let children = try? Self.sortedChildren(of: folder) else { return [] }
        return children.flatMap { child in entries(at: child, root: root, level: 2) }
    }

    /// The one entry for the bundle at `bundle`, named `name`, or none when its Info.plist marks it background only.
    private static func bundleEntries(name: String, bundle: URL) -> [InstalledAppEntry] {
        let info = bundleInfo(of: bundle)
        guard !info.isBackgroundOnly else { return [] }
        let path = bundle.resolvingSymlinksInPath().path
        return [InstalledAppEntry(name: name, path: path, bundleID: info.bundleID)]
    }

    /// The bundle id and the background-only flag of a bundle, read from its Info.plist. A plist that cannot be read
    /// gives no id and no flag, so the app is still listed.
    private static func bundleInfo(of bundle: URL) -> (bundleID: String?, isBackgroundOnly: Bool) {
        let plistURL = bundle.appending(path: "Contents/Info.plist")
        guard let data = try? Data(contentsOf: plistURL), let plist = plistDictionary(from: data) else {
            return (nil, false)
        }
        let rawID = (plist["CFBundleIdentifier"] as? String)?.trimmingCharacters(in: .whitespaces)
        let bundleID = rawID?.isEmpty == false ? rawID : nil
        let isBackgroundOnly = (plist["LSBackgroundOnly"] as? Bool) == true
        return (bundleID, isBackgroundOnly)
    }

    /// The dictionary an Info.plist holds, read from `data`, or nil when the data is no property list dictionary.
    private static func plistDictionary(from data: Data) -> [String: Any]? {
        try? PropertyListSerialization.propertyList(from: data, options: [], format: nil) as? [String: Any]
    }

    /// Whether `url` is a folder, following a link to it.
    private static func isDirectory(_ url: URL) -> Bool {
        (try? url.resourceValues(forKeys: [.isDirectoryKey]))?.isDirectory == true
    }

    /// True when `url` is on one of `mountPoints`, by default the startup disk's. Any other mount, such as an external
    /// drive, a disk image or devfs at /dev, is not. A URL whose volume cannot be read is on none.
    public static func isOnStartupVolume(
        _ url: URL, mountPoints: Set<String> = defaultStartupMountPoints
    ) -> Bool {
        guard let volume = try? url.resourceValues(forKeys: [.volumeURLKey]).volume else { return false }
        return mountPoints.contains(volume.path)
    }

    /// The mount points of the startup disk: the system volume, mounted at "/", and the data volume at
    /// /System/Volumes/Data. The files of the data volume, such as those in /Applications, are reported under "/".
    public static let defaultStartupMountPoints: Set<String> = ["/", "/System/Volumes/Data"]

    /// The children of `folder` in A to Z order, each built from `folder` so that it keeps the spelling of `folder`.
    /// The system may list a child under its resolved spelling (/private/var for /var), and the folder rule compares
    /// paths by their prefix. Throws when the folder cannot be listed.
    private static func sortedChildren(of folder: URL) throws -> [URL] {
        let listed = try FileManager.default.contentsOfDirectory(
            at: folder, includingPropertiesForKeys: nil, options: [])
        return listed.map(\.lastPathComponent)
            .sorted { $0.localizedStandardCompare($1) == .orderedAscending }
            .map { folder.appending(path: $0) }
    }
}
