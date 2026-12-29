import Foundation
import Testing
import TouchbaraCore

@testable import TouchbaraSystem

/// The SHA-256 of the three bytes "abc" (the NIST test vector).
private let abcDigest = "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad"

/// Creates a symbolic link named `name` in `folder` that leads to `target`, and returns the link's URL.
private func makeLink(named name: String, to target: URL, in folder: URL) throws -> URL {
    let link = folder.appending(path: name)
    try FileManager.default.createSymbolicLink(at: link, withDestinationURL: target)
    return link
}

/// A script reached through a symbolic link: the link's facts and hash are those of the file it leads to, its
/// approval belongs to the path the user chose, and a link that leads nowhere is missing.
@Suite("Script files reached through a symbolic link")
struct ScriptFileSymlinkTests {
    /// Input: an executable "real.sh" holding "abc", dated a whole second, and a link "link.sh" to it. Expected: the
    /// link's draw facts are the file's (present, executable, size 3, its time, first line "abc"), and its press
    /// hashes the file (the SHA-256 of "abc"). Why: the link is only a name, and the contents that run are the file's.
    @Test("a link reports the facts and the hash of the file it leads to")
    func linkReadsAsItsTarget() throws {
        try withTemporaryDirectory { folder in
            let target = try writeScript("abc", named: "real.sh", in: folder)
            let stamp = wholeSecondNow()
            try setModified(stamp, of: target)
            let link = try makeLink(named: "link.sh", to: target, in: folder)
            let inspector = ScriptFileInspector()
            let drawn = inspector.drawFacts(atPath: link.path)
            #expect(drawn.exists && drawn.isExecutable, "the link leads to an executable file")
            #expect(drawn.size == 3)
            #expect(drawn.modificationDate == stamp)
            #expect(drawn.firstLine == "abc")
            #expect(drawn.contentHash == nil, "a draw never hashes")
            let pressed = try inspector.pressFacts(atPath: link.path)
            #expect(pressed.contentHash == abcDigest, "the press hashes the file the link leads to")
        }
    }

    /// Input: a link to an executable script, approved by a press (Add or OK) at the link's own path. Expected: the
    /// link is runnable (the control), and the file it leads to, read at its own path, is not approved. Why: an
    /// approval is for the path the user chose, so approving a link does not approve the file behind it.
    @Test("an approval is kept for the link's own path, not for the file it leads to")
    func approvalBelongsToTheChosenPath() throws {
        try withTemporaryDirectory { folder in
            let store = UserDefaultsScriptApprovalStore(defaults: InMemoryScriptPreferences())
            store.scriptButtonsEnabled = true
            let target = try writeScript("#!/bin/sh\necho hi\n", named: "real.sh", in: folder)
            let link = try makeLink(named: "link.sh", to: target, in: folder)
            try approve(link, in: store)
            let linked = try scriptState(link, store: store, asPress: true)
            #expect(linked == .runnable, "the control: the approved link runs")
            let behind = try scriptState(target, store: store, asPress: true)
            #expect(behind == .notApproved, "the file behind the link has no approval of its own")
        }
    }

    /// Input: a link to a file that is not there (a dangling link), with the switch on, read by a draw and by a
    /// press. Expected: missing both times, with no error. Why: a link that leads nowhere is a missing
    /// script, and a press must not throw for it.
    @Test("a dangling link reads as missing, without an error")
    func danglingLinkIsMissing() throws {
        try withTemporaryDirectory { folder in
            let store = UserDefaultsScriptApprovalStore(defaults: InMemoryScriptPreferences())
            store.scriptButtonsEnabled = true
            let gone = folder.appending(path: "gone.sh")
            let link = try makeLink(named: "link.sh", to: gone, in: folder)
            let drawn = try scriptState(link, store: store, asPress: false)
            #expect(drawn == .missing)
            let pressed = try scriptState(link, store: store, asPress: true)
            #expect(pressed == .missing)
        }
    }

    /// Input: a link to a folder named "deploy.sh" whose executable bits are set. Expected: the link exists and is
    /// not executable. Why: a folder is never a script, and a link to one is not runnable either (fail closed).
    @Test("a link to a folder is never executable")
    func linkToFolderIsNeverExecutable() throws {
        try withTemporaryDirectory { folder in
            let directory = folder.appending(path: "deploy.sh", directoryHint: .isDirectory)
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            try setPermissions(0o755, of: directory)
            let link = try makeLink(named: "link.sh", to: directory, in: folder)
            let facts = ScriptFileInspector().drawFacts(atPath: link.path)
            #expect(facts.exists)
            #expect(facts.isExecutable == false)
        }
    }

    /// Input: two links that lead to each other, "loop-a.sh" to "loop-b.sh" and back. Expected: the first reads as
    /// missing, with no file named. Why: a loop never reaches a file, so it is missing rather than followed forever
    /// (fail closed).
    @Test("links that lead to each other read as missing")
    func linkLoopIsMissing() throws {
        try withTemporaryDirectory { folder in
            let first = folder.appending(path: "loop-a.sh")
            let second = folder.appending(path: "loop-b.sh")
            try FileManager.default.createSymbolicLink(at: first, withDestinationURL: second)
            try FileManager.default.createSymbolicLink(at: second, withDestinationURL: first)
            let facts = ScriptFileInspector().drawFacts(atPath: first.path)
            #expect(facts.exists == false)
            #expect(facts.resolvedPath == nil, "a loop has no file to name")
        }
    }

    /// Input: a link "link.sh" whose destination is the relative name "real.sh" in the same folder, and "real.sh"
    /// holding "abc". Expected: the link reads as that file, with size 3 and the SHA-256 of "abc" on a press. Why: a
    /// relative link is resolved against the folder that holds it, not against the working folder.
    @Test("a relative link is resolved against the folder that holds it")
    func relativeLinkIsResolvedInItsFolder() throws {
        try withTemporaryDirectory { folder in
            _ = try writeScript("abc", named: "real.sh", in: folder)
            let link = folder.appending(path: "link.sh")
            try FileManager.default.createSymbolicLink(atPath: link.path, withDestinationPath: "real.sh")
            let inspector = ScriptFileInspector()
            #expect(inspector.drawFacts(atPath: link.path).size == 3)
            let pressed = try inspector.pressFacts(atPath: link.path)
            #expect(
                pressed.contentHash == abcDigest, "the hash is the file's, found through the relative link")
        }
    }

    /// Input: the folder "work/linkdir", a link to the folder "elsewhere/deep", and the link "link.sh" inside it, with
    /// the destination "../target.sh" (so the file is "elsewhere/target.sh", holding "abc"). Expected: the draw reads
    /// that file (present, size 3), and the press hashes it (the SHA-256 of "abc"). Why: the system resolves ".." after
    /// it follows the folder link, so a path with ".." folded away would read a different file, which could be one
    /// that was never approved (fail closed).
    @Test("a relative link inside a linked folder is read at the path the system resolves")
    func relativeLinkThroughALinkedFolderIsReadWhereTheSystemReadsIt() throws {
        try withTemporaryDirectory { folder in
            let deep = folder.appending(path: "elsewhere/deep", directoryHint: .isDirectory)
            try FileManager.default.createDirectory(at: deep, withIntermediateDirectories: true)
            _ = try writeScript("abc", named: "target.sh", in: folder.appending(path: "elsewhere"))
            let work = folder.appending(path: "work", directoryHint: .isDirectory)
            try FileManager.default.createDirectory(at: work, withIntermediateDirectories: true)
            let folderLink = try makeLink(named: "linkdir", to: deep, in: work)
            let link = folderLink.appending(path: "link.sh")
            try FileManager.default.createSymbolicLink(atPath: link.path, withDestinationPath: "../target.sh")
            let inspector = ScriptFileInspector()
            let drawn = inspector.drawFacts(atPath: link.path)
            #expect(drawn.exists, "the link leads to elsewhere/target.sh, which is there")
            #expect(drawn.size == 3)
            let pressed = try inspector.pressFacts(atPath: link.path)
            #expect(pressed.contentHash == abcDigest, "the hash is the file the system runs")
        }
    }

    /// Input: a link named "hidden.sh" to an executable "deploy.scpt" holding a shell script, and a link named
    /// "visible.sh" to an executable "deploy.sh" with the same contents (control). Both are approved by a press.
    /// Expected: AppleScript for the first on a press, runnable for the control. Why: the file a link leads to is
    /// judged by its own name, so a link cannot hide an AppleScript file behind a shell name.
    @Test("a link to an AppleScript file is refused, whatever the link is called")
    func linkToAppleScriptNameIsRefused() throws {
        try withTemporaryDirectory { folder in
            let store = UserDefaultsScriptApprovalStore(defaults: InMemoryScriptPreferences())
            store.scriptButtonsEnabled = true
            let contents = "#!/bin/sh\necho hi\n"
            let scpt = try writeScript(contents, named: "deploy.scpt", in: folder)
            let shell = try writeScript(contents, named: "deploy.sh", in: folder)
            let hidden = try makeLink(named: "hidden.sh", to: scpt, in: folder)
            let visible = try makeLink(named: "visible.sh", to: shell, in: folder)
            try approve(hidden, in: store)
            try approve(visible, in: store)
            let refused = try scriptState(hidden, store: store, asPress: true)
            #expect(refused == .appleScript)
            let runs = try scriptState(visible, store: store, asPress: true)
            #expect(runs == .runnable, "the control: a link to a shell script runs")
        }
    }
}
