import Testing

@testable import TouchbaraCore

/// A path under "/Applications" and whether the folder rule keeps it.
struct InstalledFolderCase: Sendable {
    let path: String
    let kept: Bool
}

/// A path a link or an alias may point to, and whether the folder rule lists it.
struct InstalledTargetCase: Sendable {
    let path: String
    let listed: Bool
}

/// The folder rule for installed apps. The rule reads paths only, so these tests touch no file.
@Suite("Installed app folder rule")
struct InstalledAppFolderRuleTests {
    /// The candidate paths under "/Applications" and the answer each one gets. The comment above each group says why
    /// the group has the answers it has.
    private static let cases: [InstalledFolderCase] = [
        // An app one folder level down, and one two folder levels down (a vendor or utility folder).
        InstalledFolderCase(path: "/Applications/Safari.app", kept: true),
        InstalledFolderCase(path: "/Applications/Utilities/Terminal.app", kept: true),
        InstalledFolderCase(path: "/Applications/Chrome Apps.localized/Google Docs.app", kept: true),
        // The extension counts in any case.
        InstalledFolderCase(path: "/Applications/Tool.APP", kept: true),
        // Three folder levels down: too deep.
        InstalledFolderCase(path: "/Applications/Utilities/Deep/Thing.app", kept: false),
        // Inside another bundle: helpers and bundled tools.
        InstalledFolderCase(path: "/Applications/Xcode.app/Contents/Applications/Simulator.app", kept: false),
        InstalledFolderCase(path: "/Applications/Xcode.app/Helper.app", kept: false),
        // A hidden name, at either level.
        InstalledFolderCase(path: "/Applications/.Hidden.app", kept: false),
        InstalledFolderCase(path: "/Applications/Utilities/.Hidden.app", kept: false),
        InstalledFolderCase(path: "/Applications/.hidden/Thing.app", kept: false),
        // Not a bundle: a folder, a document, and a name that only looks like the extension.
        InstalledFolderCase(path: "/Applications/Utilities", kept: false),
        InstalledFolderCase(path: "/Applications/notes.txt", kept: false),
        InstalledFolderCase(path: "/Applications/Old.appx", kept: false),
        // Not under the root: another folder, a name that only starts with the root's name, and the root itself.
        InstalledFolderCase(path: "/Other/Safari.app", kept: false),
        InstalledFolderCase(path: "/ApplicationsX/Safari.app", kept: false),
        InstalledFolderCase(path: "/Applications", kept: false),
        InstalledFolderCase(path: "/Applications/", kept: false)
    ]

    /// Input: each candidate in the table, under "/Applications". Expected: kept exactly when the table says so. Why:
    /// an app bundle one or two folder levels down is listed, and nothing deeper, inside another bundle, hidden, or
    /// not a bundle is.
    @Test(
        "an app bundle is kept one or two folder levels down, and nothing else is",
        arguments: InstalledAppFolderRuleTests.cases)
    func keepsOnlyBundlesAtTheListedLevels(_ folderCase: InstalledFolderCase) {
        #expect(InstalledAppFolderRule.keeps(folderCase.path, under: "/Applications") == folderCase.kept)
    }

    /// Input: a folder one level down, a folder two levels down, a hidden folder, a folder inside a bundle, and a
    /// folder three levels down. Expected: the first two are listed locations, and the rest are not. Why: a symbolic
    /// link or an alias is judged by where it sits and then by what it points to, so the location rule stands apart
    /// from the bundle name.
    @Test("a location one or two folder levels down is listed, whether or not its name is a bundle")
    func aListedLocationNeedsItsLevelAndNoHiddenOrBundleAbove() {
        let root = "/Applications"
        #expect(InstalledAppFolderRule.isListedLocation("/Applications/Utilities", under: root))
        #expect(
            InstalledAppFolderRule.isListedLocation("/Applications/Chrome Apps.localized/Google", under: root)
        )
        #expect(InstalledAppFolderRule.isListedLocation("/Applications/.hidden", under: root) == false)
        #expect(
            InstalledAppFolderRule.isListedLocation("/Applications/Xcode.app/Contents", under: root) == false)
        #expect(
            InstalledAppFolderRule.isListedLocation("/Applications/Utilities/Deep/Thing", under: root)
                == false)
    }

    /// Input: the same kinds of path with the root written with a trailing slash. Expected: the same answers as the
    /// root without one. Why: a root given as a folder path may end in a slash, and that must change no answer.
    @Test("a root that ends in a slash gives the same answers")
    func aTrailingSlashOnTheRootChangesNothing() {
        #expect(InstalledAppFolderRule.keeps("/Applications/Safari.app", under: "/Applications/"))
        #expect(InstalledAppFolderRule.keeps("/Applications/Utilities/Terminal.app", under: "/Applications/"))
        #expect(
            InstalledAppFolderRule.keeps("/Applications/Deep/Too/Far.app", under: "/Applications/") == false)
    }

    /// Input: the root "/" and the path "/Safari.app". Expected: kept. Why: the root of the disk is a root like any
    /// other, and an app one level below it is listed.
    @Test("the root of the disk is a root like any other")
    func theDiskRootIsARoot() {
        #expect(InstalledAppFolderRule.keeps("/Safari.app", under: "/"))
        #expect(InstalledAppFolderRule.keeps("/Safari.app", under: "/Applications") == false)
    }

    /// The targets a link or an alias may point to, and the answer each one gets. The comment above each group says why.
    private static let targetCases: [InstalledTargetCase] = [
        // An app anywhere on the disk. A visible name that only looks like a Trash name is not in the Trash.
        InstalledTargetCase(path: "/Applications/Safari.app", listed: true),
        InstalledTargetCase(path: "/Users/someone/Development/Tool.app", listed: true),
        InstalledTargetCase(path: "/Users/someone/Trashed/Old.app", listed: true),
        // An app inside another bundle: a helper or a bundled tool, however deep.
        InstalledTargetCase(
            path: "/Applications/Xcode.app/Contents/Applications/Simulator.app", listed: false),
        InstalledTargetCase(path: "/Applications/Outer.app/Helper.app", listed: false),
        // An app with a hidden name, or inside a hidden folder, at any depth.
        InstalledTargetCase(path: "/Users/someone/Development/.Hidden.app", listed: false),
        InstalledTargetCase(path: "/Users/someone/.tools/Tool.app", listed: false),
        // An app in a Trash folder: the user's Trash, and the Trash of another volume, in any case.
        InstalledTargetCase(path: "/Users/someone/.Trash/Old.app", listed: false),
        InstalledTargetCase(path: "/Users/someone/.TRASH/Old.app", listed: false),
        InstalledTargetCase(path: "/Volumes/Disk/.Trashes/501/Old.app", listed: false)
    ]

    /// Input: each target in the table, as a link or an alias points to it. Expected: listed exactly when the
    /// table says so. Why: a target inside another bundle, with a hidden name or in a hidden folder, or in
    /// the Trash is not listed, whatever the link is called.
    @Test(
        "a link's or an alias's target is listed unless it is inside a bundle, hidden, or in the Trash",
        arguments: InstalledAppFolderRuleTests.targetCases)
    func listsOnlyTargetsOutsideBundlesHiddenNamesAndTheTrash(_ targetCase: InstalledTargetCase) {
        #expect(InstalledAppFolderRule.isListedTarget(targetCase.path) == targetCase.listed)
    }
}

@Suite("App bundle names")
struct AppBundleNameTests {
    /// Input: "Safari.app", "Some Tool.APP", ".app" and "Old.appx". Expected: a bundle name for the first two only.
    /// Why: a bundle name has a name before its extension, and the extension counts in any case, so a hidden ".app"
    /// and a different extension are not bundles.
    @Test("a name that ends in .app and has a name before it is a bundle name, in any case")
    func bundleNamesEndInAppWithAName() {
        #expect(AppBundleName.isBundleName("Safari.app"))
        #expect(AppBundleName.isBundleName("Some Tool.APP"))
        #expect(AppBundleName.isBundleName(".app") == false)
        #expect(AppBundleName.isBundleName("Old.appx") == false)
    }

    /// Input: "Google Chrome.app", "Calc" and ".app". Expected: "Google Chrome", "Calc" and ".app" unchanged. Why: the
    /// plain name is the bundle's name without its extension, which is what an Apps row shows, and a name that is no
    /// bundle name stays as it is.
    @Test("the plain name of a bundle drops its extension, and other names stay whole")
    func plainNameDropsOnlyTheBundleExtension() {
        #expect(AppBundleName.plainName(ofFileName: "Google Chrome.app") == "Google Chrome")
        #expect(AppBundleName.plainName(ofFileName: "Calc") == "Calc")
        #expect(AppBundleName.plainName(ofFileName: ".app") == ".app")
    }
}
