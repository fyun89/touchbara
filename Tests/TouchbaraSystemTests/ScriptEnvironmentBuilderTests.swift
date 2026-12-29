import Foundation
import Testing
import TouchbaraCore

@testable import TouchbaraSystem

/// The environment a script child is built from the system's own sources: the path list in /etc/paths, the
/// account record and the per-user temporary folder. Touchbara's own environment is never one of the sources.
@Suite("The environment built from the system's sources")
struct ScriptEnvironmentBuilderTests {
    /// The account the fixtures use. No test reads the real account except the one that says so.
    private let account = ScriptAccount(name: "tester", home: "/fixture/home", shell: "/bin/zsh")
    private let temporaryFolder = "/fixture/tmp/"

    /// Input: a paths file with a comment, blank lines and spaces around its folders. Expected: only the folders are
    /// kept, in their order, with the spaces removed. Why: /etc/paths is a plain list, and a comment or a blank line
    /// must never become a PATH entry.
    @Test("the paths file's folders are kept in order, and comments and blank lines are skipped")
    func pathEntriesSkipCommentsAndBlankLines() {
        let text = "# system folders\n/usr/bin\n\n   /bin  \n# note\n/usr/sbin\n"
        #expect(ScriptEnvironmentBuilder.pathEntries(in: text) == ["/usr/bin", "/bin", "/usr/sbin"])
    }

    /// Input: the fixture account, a path file listing /usr/bin and /bin, and the fixture temporary folder.
    /// Expected: exactly the seven variables, with HOME, USER, LOGNAME and SHELL from the account, TMPDIR from the
    /// temporary folder, LANG as en_US.UTF-8, and PATH from the path file, then the Homebrew folders. Why: the
    /// child's environment is built from these sources alone, and every value must come from one of them.
    @Test(
        "the built environment holds the account, the temporary folder, the language and the path list")
    func builtEnvironmentTakesEachValueFromItsSource() throws {
        let environment = try #require(
            ScriptEnvironmentBuilder.built(
                pathsFileText: "/usr/bin\n/bin\n", account: account, temporaryFolder: temporaryFolder))
        let expected = [
            "HOME": "/fixture/home",
            "USER": "tester",
            "LOGNAME": "tester",
            "TMPDIR": "/fixture/tmp/",
            "LANG": "en_US.UTF-8",
            "SHELL": "/bin/zsh",
            "PATH": "/usr/bin:/bin:/opt/homebrew/bin:/usr/local/bin"
        ]
        #expect(environment.variables == expected)
    }

    /// Input: the fixture account and temporary folder, and no paths file at all. Expected: PATH holds only the two
    /// Homebrew folders, and the build still succeeds. Why: a missing path list gives no folders, as an empty one
    /// does, so the child still gets a PATH and the press is not refused for a missing file.
    @Test("a missing paths file gives PATH only the two Homebrew folders")
    func missingPathsFileKeepsTheTwoHomebrewFolders() throws {
        let environment = try #require(
            ScriptEnvironmentBuilder.built(
                pathsFileText: nil, account: account, temporaryFolder: temporaryFolder))
        #expect(environment.pathEntries.isEmpty)
        #expect(environment.variables["PATH"] == "/opt/homebrew/bin:/usr/local/bin")
    }

    /// Input: the fixture account and temporary folder, with no account record. Expected: no environment is built.
    /// Why: a child with no home folder or no account name has nothing to start in, so the press refuses (fail closed).
    @Test("without an account record no environment is built")
    func missingAccountBuildsNoEnvironment() {
        let environment = ScriptEnvironmentBuilder.built(
            pathsFileText: "/usr/bin\n", account: nil, temporaryFolder: temporaryFolder)
        #expect(environment == nil)
    }

    /// Input: an account with an empty home folder, an account with an empty name, and a missing temporary folder.
    /// Expected: each builds no environment. Why: an empty home, name or temporary folder would leave a variable empty
    /// or a working folder unset, so each is refused rather than started with a value that is not there (fail closed).
    @Test("an account with an empty home or name, or no temporary folder, builds no environment")
    func incompleteSourcesBuildNoEnvironment() {
        let noHome = ScriptAccount(name: "tester", home: "", shell: "/bin/zsh")
        let noName = ScriptAccount(name: "", home: "/fixture/home", shell: "/bin/zsh")
        #expect(
            ScriptEnvironmentBuilder.built(
                pathsFileText: "/usr/bin\n", account: noHome, temporaryFolder: temporaryFolder)
                == nil)
        #expect(
            ScriptEnvironmentBuilder.built(
                pathsFileText: "/usr/bin\n", account: noName, temporaryFolder: temporaryFolder)
                == nil)
        #expect(
            ScriptEnvironmentBuilder.built(
                pathsFileText: "/usr/bin\n", account: account, temporaryFolder: nil) == nil)
    }

    /// Input: nothing: the real account record, the real /etc/paths and the real per-user temporary folder, read now.
    /// Expected: an environment whose home folder and name are this account's, whose language is the constant, and
    /// whose path list includes /usr/bin. Why: current() is the one reader of the real sources. It reads them and
    /// writes nothing, and it checks the wiring against the account record read again here.
    @Test("the current environment reads this account and the system's path list")
    func currentEnvironmentReadsTheRealAccountAndPathList() throws {
        let environment = try #require(ScriptEnvironmentBuilder.current())
        let record = try #require(getpwuid(getuid()))
        #expect(environment.home == String(cString: record.pointee.pw_dir))
        #expect(environment.userName == String(cString: record.pointee.pw_name))
        #expect(environment.language == "en_US.UTF-8")
        #expect(environment.pathEntries.contains("/usr/bin"))
        #expect(environment.temporaryFolder.isEmpty == false)
    }
}
