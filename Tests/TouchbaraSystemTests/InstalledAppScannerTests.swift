import Foundation
import Testing

@testable import TouchbaraCore
@testable import TouchbaraSystem

/// Makes a folder called `name` inside `folder`, with any folders it needs on the way, and returns its URL.
private func makeFolder(_ name: String, in folder: URL) throws -> URL {
    let url = folder.appending(path: name, directoryHint: .isDirectory)
    try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
    return url
}

/// Makes an app bundle called `name` inside `folder`, with `info` as its Info.plist. With `info` nil the bundle has
/// no Info.plist at all. Returns the bundle's URL, which most tests do not need.
@discardableResult
private func makeBundle(_ name: String, in folder: URL, info: [String: Any]? = nil) throws -> URL {
    let bundle = try makeFolder(name, in: folder)
    let contents = try makeFolder("Contents", in: bundle)
    if let info {
        let data = try PropertyListSerialization.data(fromPropertyList: info, format: .xml, options: 0)
        try data.write(to: contents.appending(path: "Info.plist"))
    }
    return bundle
}

/// Makes a Finder alias file at `alias` that points to `target`, as Finder's Make Alias does.
private func makeAlias(_ alias: URL, to target: URL) throws {
    let bookmark = try target.bookmarkData(options: [.suitableForBookmarkFile])
    try URL.writeBookmarkData(bookmark, to: alias)
}

/// Makes a helper bundle called `name` inside the app `app` in `folder`, where an app keeps its bundled tools.
/// Returns the helper's URL.
private func makeHelper(_ name: String, inApp app: String, in folder: URL) throws -> URL {
    let appBundle = try makeBundle(app, in: folder)
    return try makeBundle(name, in: appBundle.appending(path: "Contents", directoryHint: .isDirectory))
}

/// Sets the POSIX mode of `folder`, so a test can make a folder unreadable and then put it back.
private func setMode(_ mode: Int, of folder: URL) throws {
    try FileManager.default.setAttributes([.posixPermissions: mode], ofItemAtPath: folder.path)
}

/// The scan of the given roots, as the scanner reports it.
private func scanRoots(_ roots: [URL]) -> InstalledAppScan {
    InstalledAppScanner(roots: roots).scan()
}

/// The folder scan of installed apps. Every test makes its folders and apps inside a temporary folder, so the
/// real Applications folders are never read.
@Suite("Installed app scanner")
struct InstalledAppScannerTests {
    /// Input: a temporary home folder. Expected: the roots /Applications, the home folder's Applications and
    /// /System/Applications, in that order. Why: the folder order decides which copy of a bundle id wins, so
    /// the standard roots must come in that order.
    @Test(
        "the standard roots are /Applications, the user's Applications and /System/Applications, in that order"
    )
    func standardRootsKeepTheFolderOrder() throws {
        try withTemporaryDirectory { home in
            let roots = InstalledAppScanner.standardRoots(home: home).map(\.path)
            let userApplications = home.appending(path: "Applications", directoryHint: .isDirectory).path
            #expect(roots == ["/Applications", userApplications, "/System/Applications"])
        }
    }

    /// Input: a bundle at the top of a root, one in a plain folder under it, and one in a folder two levels down.
    /// Expected: the top bundle and the one a folder down are listed, and the one two levels down is not. Why: an
    /// app is listed one or two folder levels below a root, and not deeper.
    @Test("an app is listed one or two folder levels down, and not deeper")
    func appsTwoFolderLevelsDownAreListed() throws {
        try withTemporaryDirectory { root in
            try makeBundle("Top.app", in: root)
            let utilities = try makeFolder("Utilities", in: root)
            try makeBundle("Terminal.app", in: utilities)
            let deep = try makeFolder("Deep", in: utilities)
            try makeBundle("Thing.app", in: deep)
            #expect(scanRoots([root]).apps.map(\.name) == ["Top", "Terminal"])
        }
    }

    /// Input: TOOL.APP, with the extension in capitals, at the top of a root. Expected: it is listed as "TOOL". Why:
    /// the extension counts in any case, as it does in macOS folders.
    @Test("an app extension in capitals still counts as an app")
    func upperCaseExtensionIsListed() throws {
        try withTemporaryDirectory { root in
            try makeBundle("TOOL.APP", in: root)
            #expect(scanRoots([root]).apps.map(\.name) == ["TOOL"])
        }
    }

    /// Input: a hidden bundle at the top of a root, a hidden bundle in a plain folder, a bundle in a hidden folder, and
    /// Top.app. Expected: only Top is listed. Why: a name that starts with a dot is hidden at either level and is left
    /// out, while the visible app next to them is still listed.
    @Test("hidden names are left out at either level")
    func hiddenNamesAreLeftOut() throws {
        try withTemporaryDirectory { root in
            try makeBundle(".Hidden.app", in: root)
            let utilities = try makeFolder("Utilities", in: root)
            try makeBundle(".Secret.app", in: utilities)
            let hiddenFolder = try makeFolder(".store", in: root)
            try makeBundle("Thing.app", in: hiddenFolder)
            try makeBundle("Top.app", in: root)
            #expect(scanRoots([root]).apps.map(\.name) == ["Top"])
        }
    }

    /// Input: Xcode.app with a Simulator.app in its Contents/Applications folder and a Helper.app directly inside it.
    /// Expected: only Xcode is listed. Why: an app inside another app is a helper or a bundled tool and is left out,
    /// so the scan does not look inside an app at all.
    @Test("an app inside another app is left out")
    func appsInsideAppsAreLeftOut() throws {
        try withTemporaryDirectory { root in
            let xcode = try makeBundle("Xcode.app", in: root)
            let nested = try makeFolder(
                "Applications", in: xcode.appending(path: "Contents", directoryHint: .isDirectory))
            try makeBundle("Simulator.app", in: nested)
            try makeBundle("Helper.app", in: xcode)
            #expect(scanRoots([root]).apps.map(\.name) == ["Xcode"])
        }
    }

    /// Input: a package named Thing.bundle, which is not an app, with an app inside it, and Top.app beside it.
    /// Expected: only Top is listed. Why: a package that is not an app is left out, with the apps inside it, and the
    /// rest of the root is still scanned, so the result is not empty only because the scan found nothing.
    @Test("a package that is not an app is left out, with the apps inside it")
    func nonAppPackagesAreLeftOut() throws {
        try withTemporaryDirectory { root in
            try makeBundle("Top.app", in: root)
            let package = try makeFolder("Thing.bundle", in: root)
            try makeBundle("Inner.app", in: package)
            #expect(scanRoots([root]).apps.map(\.name) == ["Top"])
        }
    }

    /// Input: a symbolic link Link.app in a root, pointing to the bundle Real.app in another folder. Expected: the app
    /// is listed under the link's name, at the path of the bundle it points to. Why: a link to an app is listed, and
    /// its path is the bundle's own path, so the merge with a built-in app compares like with like.
    @Test("a symbolic link to an app is listed under the link's name, at the app's own path")
    func symbolicLinkToAnAppIsListed() throws {
        try withTemporaryDirectory { base in
            let real = try makeBundle("Real.app", in: try makeFolder("Elsewhere", in: base))
            let root = try makeFolder("Applications", in: base)
            try FileManager.default.createSymbolicLink(
                at: root.appending(path: "Link.app"), withDestinationURL: real)
            let apps = scanRoots([root]).apps
            #expect(apps.map(\.name) == ["Link"])
            #expect(apps.map(\.path) == [real.resolvingSymlinksInPath().path])
        }
    }

    /// Input: a symbolic link Plain.app in a root, pointing to a plain folder, and Top.app in the same root. Expected:
    /// only Top is listed. Why: a link is listed only when it points to an app, and a folder is not one.
    @Test("a symbolic link to a folder that is not an app is left out")
    func symbolicLinkToAFolderIsLeftOut() throws {
        try withTemporaryDirectory { base in
            let plain = try makeFolder("Plain", in: base)
            let root = try makeFolder("Applications", in: base)
            try makeBundle("Top.app", in: root)
            try FileManager.default.createSymbolicLink(
                at: root.appending(path: "Plain.app"), withDestinationURL: plain)
            #expect(scanRoots([root]).apps.map(\.name) == ["Top"])
        }
    }

    /// Input: a Finder alias named "Tool alias" in a root, pointing to the bundle Tool.app in another folder.
    /// Expected: the app is listed under the alias's name, at the path of the bundle it points to. Why: an alias to an
    /// app is listed the same way as a link, and an alias need not be named with ".app".
    @Test("a Finder alias to an app is listed at the app's own path")
    func finderAliasToAnAppIsListed() throws {
        try withTemporaryDirectory { base in
            let tool = try makeBundle("Tool.app", in: try makeFolder("Elsewhere", in: base))
            let root = try makeFolder("Applications", in: base)
            try makeAlias(root.appending(path: "Tool alias"), to: tool)
            let apps = scanRoots([root]).apps
            #expect(apps.map(\.name) == ["Tool alias"])
            #expect(apps.map(\.path) == [tool.resolvingSymlinksInPath().path])
        }
    }

    /// Input: a Finder alias in a root that points to a plain folder, and Top.app in the same root. Expected: only Top
    /// is listed. Why: an alias is listed only when it points to an app.
    @Test("a Finder alias to a folder that is not an app is left out")
    func finderAliasToAFolderIsLeftOut() throws {
        try withTemporaryDirectory { base in
            let plain = try makeFolder("Plain", in: base)
            let root = try makeFolder("Applications", in: base)
            try makeBundle("Top.app", in: root)
            try makeAlias(root.appending(path: "Plain alias"), to: plain)
            #expect(scanRoots([root]).apps.map(\.name) == ["Top"])
        }
    }

    /// Input: a symbolic link Helper.app in a root, pointing to Helper.app inside the app Outer.app, and Top.app in the
    /// same root. Expected: only Top is listed. Why: a helper inside an app is a bundled tool, so a link to it is left
    /// out even though the link sits in a place the folder rule lists.
    @Test("a symbolic link to a helper inside an app is left out")
    func symbolicLinkToAHelperInsideAnAppIsLeftOut() throws {
        try withTemporaryDirectory { base in
            let helper = try makeHelper("Helper.app", inApp: "Outer.app", in: base)
            let root = try makeFolder("Applications", in: base)
            try makeBundle("Top.app", in: root)
            try FileManager.default.createSymbolicLink(
                at: root.appending(path: "Helper.app"), withDestinationURL: helper)
            #expect(scanRoots([root]).apps.map(\.name) == ["Top"])
        }
    }

    /// Input: a Finder alias Helper alias in a root that points to Helper.app inside the app Outer.app, and Top.app
    /// in the same root. Expected: only Top is listed. Why: an alias to a helper is left out for the same reason as
    /// a link to one, since the helper is a bundled tool.
    @Test("a Finder alias to a helper inside an app is left out")
    func finderAliasToAHelperInsideAnAppIsLeftOut() throws {
        try withTemporaryDirectory { base in
            let helper = try makeHelper("Helper.app", inApp: "Outer.app", in: base)
            let root = try makeFolder("Applications", in: base)
            try makeBundle("Top.app", in: root)
            try makeAlias(root.appending(path: "Helper alias"), to: helper)
            #expect(scanRoots([root]).apps.map(\.name) == ["Top"])
        }
    }

    /// Input: a symbolic link Old.app in a root, pointing to Old.app in the Trash folder .Trash of another folder, and
    /// Top.app in the same root. Expected: only Top is listed. Why: an app in the Trash is not an installed app, so a
    /// link to it is left out, though the link sits in a listed place.
    @Test("a symbolic link into a Trash folder is left out")
    func symbolicLinkIntoTheTrashIsLeftOut() throws {
        try withTemporaryDirectory { base in
            let trashed = try makeBundle("Old.app", in: try makeFolder(".Trash", in: base))
            let root = try makeFolder("Applications", in: base)
            try makeBundle("Top.app", in: root)
            try FileManager.default.createSymbolicLink(
                at: root.appending(path: "Old.app"), withDestinationURL: trashed)
            #expect(scanRoots([root]).apps.map(\.name) == ["Top"])
        }
    }

    /// Input: a Finder alias Old alias in a root, pointing to Old.app in the Trash folder .Trash of another folder, and
    /// Top.app in the same root. Expected: only Top is listed. Why: an alias into the Trash is left out for the same
    /// reason as a link into it.
    @Test("a Finder alias into a Trash folder is left out")
    func finderAliasIntoTheTrashIsLeftOut() throws {
        try withTemporaryDirectory { base in
            let trashed = try makeBundle("Old.app", in: try makeFolder(".Trash", in: base))
            let root = try makeFolder("Applications", in: base)
            try makeBundle("Top.app", in: root)
            try makeAlias(root.appending(path: "Old alias"), to: trashed)
            #expect(scanRoots([root]).apps.map(\.name) == ["Top"])
        }
    }

    /// Input: a symbolic link Hidden.app in a root, pointing to the bundle .Hidden.app in another folder, and Top.app
    /// in the same root. Expected: only Top is listed. Why: a link to an app with a hidden name is left out, as the
    /// hidden app itself is, though the link has a visible name.
    @Test("a symbolic link to an app with a hidden name is left out")
    func symbolicLinkToAHiddenNamedAppIsLeftOut() throws {
        try withTemporaryDirectory { base in
            let hidden = try makeBundle(".Hidden.app", in: try makeFolder("Elsewhere", in: base))
            let root = try makeFolder("Applications", in: base)
            try makeBundle("Top.app", in: root)
            try FileManager.default.createSymbolicLink(
                at: root.appending(path: "Hidden.app"), withDestinationURL: hidden)
            #expect(scanRoots([root]).apps.map(\.name) == ["Top"])
        }
    }

    /// Input: a symbolic link Tool.app in a root, pointing to Tool.app inside the hidden folder .tools, and Top.app in
    /// the same root. Expected: only Top is listed. Why: an app inside a hidden folder is left out, as the folder rule
    /// leaves out a hidden folder on the way to an app in a root.
    @Test("a symbolic link to an app inside a hidden folder is left out")
    func symbolicLinkIntoAHiddenFolderIsLeftOut() throws {
        try withTemporaryDirectory { base in
            let tool = try makeBundle("Tool.app", in: try makeFolder(".tools", in: base))
            let root = try makeFolder("Applications", in: base)
            try makeBundle("Top.app", in: root)
            try FileManager.default.createSymbolicLink(
                at: root.appending(path: "Tool.app"), withDestinationURL: tool)
            #expect(scanRoots([root]).apps.map(\.name) == ["Top"])
        }
    }

    /// Input: a Finder alias Tool alias in a root that points to Tool.app inside the hidden folder .tools, and Top.app
    /// in the same root. Expected: only Top is listed. Why: an alias into a hidden folder is left out for the same
    /// reason as a link into one.
    @Test("a Finder alias into a hidden folder is left out")
    func finderAliasIntoAHiddenFolderIsLeftOut() throws {
        try withTemporaryDirectory { base in
            let tool = try makeBundle("Tool.app", in: try makeFolder(".tools", in: base))
            let root = try makeFolder("Applications", in: base)
            try makeBundle("Top.app", in: root)
            try makeAlias(root.appending(path: "Tool alias"), to: tool)
            #expect(scanRoots([root]).apps.map(\.name) == ["Top"])
        }
    }

    /// Input: a regular file notes.app in another folder, a symbolic link Fake.app in a root pointing to that file, and
    /// Top.app in the same root. Expected: only Top is listed. Why: a link is listed only when it points to a bundle
    /// folder, so a plain file with an app's name is not an app, whatever the link is called.
    @Test("a symbolic link to a file named .app is left out")
    func symbolicLinkToAFileNamedAppIsLeftOut() throws {
        try withTemporaryDirectory { base in
            let document = try makeFolder("Elsewhere", in: base).appending(path: "notes.app")
            try Data("not an app".utf8).write(to: document)
            let root = try makeFolder("Applications", in: base)
            try makeBundle("Top.app", in: root)
            try FileManager.default.createSymbolicLink(
                at: root.appending(path: "Fake.app"), withDestinationURL: document)
            #expect(scanRoots([root]).apps.map(\.name) == ["Top"])
        }
    }

    /// Input: a symbolic link Tool.app in a root, pointing to Tool.app in the folder External, and Top.app in the same
    /// root. With no startup mount point, Tool is on another volume: only Top is listed. With the default startup mount
    /// points, Tool is listed too. Why: an app on another volume, such as an external drive or a disk image, is left
    /// out, and the startup mount points are what tell the volumes apart.
    @Test("a symbolic link to an app on another volume is left out, and listed on the startup disk")
    func symbolicLinkToAnotherVolumeIsLeftOut() throws {
        try withTemporaryDirectory { base in
            let external = try makeFolder("External", in: base).resolvingSymlinksInPath()
            let tool = try makeBundle("Tool.app", in: external)
            let root = try makeFolder("Applications", in: base)
            try makeBundle("Top.app", in: root)
            try FileManager.default.createSymbolicLink(
                at: root.appending(path: "Tool.app"), withDestinationURL: tool)
            let noStartupMounts = InstalledAppScanner(roots: [root], startupMountPoints: [])
            let startupDisk = InstalledAppScanner(roots: [root])
            #expect(noStartupMounts.scan().apps.map(\.name) == ["Top"])
            #expect(startupDisk.scan().apps.map(\.name) == ["Tool", "Top"])
        }
    }

    /// Input: a Finder alias Tool alias in a root, pointing to Tool.app in the folder External, and Top.app in the same
    /// root. With no startup mount point, the alias's target is on another volume: only Top is listed. With the default
    /// startup mount points, Tool alias is listed too. Why: an alias to an app on another volume is left out for the
    /// same reason as a link to one.
    @Test("a Finder alias to an app on another volume is left out, and listed on the startup disk")
    func finderAliasToAnotherVolumeIsLeftOut() throws {
        try withTemporaryDirectory { base in
            let external = try makeFolder("External", in: base).resolvingSymlinksInPath()
            let tool = try makeBundle("Tool.app", in: external)
            let root = try makeFolder("Applications", in: base)
            try makeBundle("Top.app", in: root)
            try makeAlias(root.appending(path: "Tool alias"), to: tool)
            let noStartupMounts = InstalledAppScanner(roots: [root], startupMountPoints: [])
            let startupDisk = InstalledAppScanner(roots: [root])
            #expect(noStartupMounts.scan().apps.map(\.name) == ["Top"])
            #expect(startupDisk.scan().apps.map(\.name) == ["Tool alias", "Top"])
        }
    }

    /// Input: the folder /Applications, the data volume /System/Volumes/Data, and /dev/null, which is on devfs mounted at
    /// /dev. Expected: the first two are on the startup disk, and /dev/null is not. Why: the default check accepts the
    /// startup disk and refuses another mount, so a link to an app on another volume is left out without a test seam.
    @Test("the startup disk is the system and data volumes, and another mount such as /dev is not")
    func startupVolumeCheckTellsTheStartupDiskFromAnotherMount() {
        #expect(InstalledAppScanner.isOnStartupVolume(URL(fileURLWithPath: "/Applications")))
        #expect(InstalledAppScanner.isOnStartupVolume(URL(fileURLWithPath: "/System/Volumes/Data")))
        #expect(InstalledAppScanner.isOnStartupVolume(URL(fileURLWithPath: "/dev/null")) == false)
    }

    /// Input: Agent.app with LSBackgroundOnly set to true, and Menu.app with LSUIElement set to true. Expected: Menu
    /// is listed and Agent is not. Why: a background-only app is left out, while a menu bar app stays listed.
    @Test("a background-only app is left out, and a menu bar app is kept")
    func backgroundOnlyAppsAreLeftOut() throws {
        try withTemporaryDirectory { root in
            try makeBundle("Agent.app", in: root, info: ["LSBackgroundOnly": true])
            try makeBundle("Menu.app", in: root, info: ["LSUIElement": true])
            #expect(scanRoots([root]).apps.map(\.name) == ["Menu"])
        }
    }

    /// Input: Notes.app with the bundle id "com.apple.Notes", and Blank.app with an empty bundle id. Expected: Notes
    /// has its bundle id, and Blank has none. Why: an empty id is no id, so the list falls back to the path.
    @Test("the bundle id is read from the Info.plist, and an empty one counts as none")
    func bundleIDIsReadFromInfo() throws {
        try withTemporaryDirectory { root in
            try makeBundle("Notes.app", in: root, info: ["CFBundleIdentifier": "com.apple.Notes"])
            try makeBundle("Blank.app", in: root, info: ["CFBundleIdentifier": ""])
            // The apps come A to Z, so Blank (no id) is first and Notes second.
            #expect(scanRoots([root]).apps.map(\.bundleID) == [nil, "com.apple.Notes"])
        }
    }

    /// Input: Broken.app whose Info.plist is not a property list. Expected: the app is listed under its file name
    /// without ".app", with no bundle id. Why: a bundle whose Info.plist cannot be read is still listed.
    @Test("a bundle whose Info.plist cannot be read is listed under its file name, with no bundle id")
    func unreadableInfoIsStillListed() throws {
        try withTemporaryDirectory { root in
            let broken = try makeBundle("Broken.app", in: root)
            try Data("not a property list".utf8).write(to: broken.appending(path: "Contents/Info.plist"))
            let apps = scanRoots([root]).apps
            #expect(apps.map(\.name) == ["Broken"])
            #expect(apps.map(\.bundleID) == [nil])
        }
    }

    /// Input: a root that exists but cannot be read (mode 000), and a second root with Other.app. Expected: the
    /// unreadable root is reported by its path, and Other is still listed. Why: the Hidden list says it cannot read
    /// the Applications folders only when no folder can be read, so the scan has to report each failure.
    @Test("an unreadable root is reported, and the other roots are still scanned")
    func unreadableRootIsReported() throws {
        try withTemporaryDirectory { base in
            let locked = try makeFolder("Locked", in: base)
            defer { try? setMode(0o755, of: locked) }
            try setMode(0o000, of: locked)
            let other = try makeFolder("Other", in: base)
            try makeBundle("Other.app", in: other)
            let scan = scanRoots([locked, other])
            #expect(scan.unreadableRoots == [locked.path])
            #expect(scan.apps.map(\.name) == ["Other"])
        }
    }

    /// Input: a root that does not exist, and a second root with Other.app. Expected: nothing is reported as
    /// unreadable, and Other is listed. Why: a folder that is not there is skipped without a report, so only a folder
    /// that exists and cannot be read is a failure.
    @Test("a root that does not exist is skipped without a report")
    func missingRootIsSkippedSilently() throws {
        try withTemporaryDirectory { base in
            let other = try makeFolder("Other", in: base)
            try makeBundle("Other.app", in: other)
            let missing = base.appending(path: "Missing", directoryHint: .isDirectory)
            let scan = scanRoots([missing, other])
            #expect(scan.unreadableRoots.isEmpty)
            #expect(scan.apps.map(\.name) == ["Other"])
        }
    }

    /// Input: a root with Top.app and a plain folder Locked (mode 000) that holds Inside.app. Expected: Top is listed,
    /// and nothing is reported as unreadable. Why: one folder inside a root failing alone is skipped without a
    /// message.
    @Test("a folder inside a root that cannot be read is skipped without a report")
    func unreadableSubfolderIsSkippedSilently() throws {
        try withTemporaryDirectory { root in
            try makeBundle("Top.app", in: root)
            let locked = try makeFolder("Locked", in: root)
            try makeBundle("Inside.app", in: locked)
            try setMode(0o000, of: locked)
            defer { try? setMode(0o755, of: locked) }
            let scan = scanRoots([root])
            #expect(scan.unreadableRoots.isEmpty)
            #expect(scan.apps.map(\.name) == ["Top"])
        }
    }

    /// Input: the bundles zoom.app, Zed.app and Ärger.app in one root. Expected: they are listed as Ärger, Zed, zoom.
    /// Why: the apps of one root come in A to Z order, localized and blind to case and accents, so the first copy
    /// of a bundle id is the same one every time.
    @Test("apps within a root are listed A to Z, localized, blind to case and accents")
    func appsWithinARootAreSorted() throws {
        try withTemporaryDirectory { root in
            for name in ["zoom.app", "Zed.app", "Ärger.app"] {
                try makeBundle(name, in: root)
            }
            #expect(scanRoots([root]).apps.map(\.name) == ["Ärger", "Zed", "zoom"])
        }
    }

    /// Input: an X.app with the bundle id "com.example.x" in each of two roots, the second root given second.
    /// Expected: two entries, in root order, each at the path of its own bundle. Why: the list keeps the first copy of
    /// a bundle id in folder order, so the scan has to report the copies in the order the roots were given.
    @Test("roots are scanned in the order given, so the first copy of a bundle id comes first")
    func rootsKeepTheirOrder() throws {
        try withTemporaryDirectory { base in
            let first = try makeFolder("First", in: base)
            let second = try makeFolder("Second", in: base)
            let info: [String: Any] = ["CFBundleIdentifier": "com.example.x"]
            let firstCopy = try makeBundle("X.app", in: first, info: info)
            let secondCopy = try makeBundle("X.app", in: second, info: info)
            let paths = scanRoots([first, second]).apps.map(\.path)
            #expect(
                paths == [firstCopy.resolvingSymlinksInPath().path, secondCopy.resolvingSymlinksInPath().path]
            )
        }
    }
}
