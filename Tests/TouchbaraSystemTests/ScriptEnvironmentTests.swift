import Foundation
import Testing
import TouchbaraCore

@testable import TouchbaraSystem

/// The environment a script child is given: exactly seven variables, built from the account, the home folder
/// and the path list, and never from Touchbara's own environment.
@Suite("The built environment of a script child")
struct ScriptEnvironmentTests {
    /// Input: a fixture environment with a home folder, account values, a temporary folder and two path entries.
    /// Expected: exactly the seven variables HOME, USER, LOGNAME, TMPDIR, LANG, SHELL and PATH, with PATH made of the
    /// path entries followed by /opt/homebrew/bin and /usr/local/bin. Why: the child's environment is fixed
    /// at these seven variables, and the two Homebrew folders come after the system's own path list.
    @Test("the built environment holds exactly the seven variables with their values")
    func builtEnvironmentIsExactlyTheSevenVariables() {
        let environment = ScriptEnvironment(
            home: "/fixture/home", userName: "tester", shell: "/bin/zsh", language: "en_US.UTF-8",
            temporaryFolder: "/fixture/tmp", pathEntries: ["/usr/bin", "/bin"])
        let expected = [
            "HOME": "/fixture/home",
            "USER": "tester",
            "LOGNAME": "tester",
            "TMPDIR": "/fixture/tmp",
            "LANG": "en_US.UTF-8",
            "SHELL": "/bin/zsh",
            "PATH": "/usr/bin:/bin:/opt/homebrew/bin:/usr/local/bin"
        ]
        #expect(environment.variables == expected)
    }

    /// Input: a fixture environment whose path list is empty. Expected: PATH holds only the two Homebrew folders, and
    /// the variables are still exactly the seven. Why: an empty system path list is an edge case that must not leave
    /// PATH empty, since the two folders are always added.
    @Test("an empty path list leaves PATH with only the two added folders")
    func emptyPathListKeepsTheTwoAddedFolders() {
        let environment = ScriptEnvironment(
            home: "/fixture/home", userName: "tester", shell: "/bin/zsh", language: "en_US.UTF-8",
            temporaryFolder: "/fixture/tmp", pathEntries: [])
        #expect(environment.variables.count == 7)
        #expect(environment.variables["PATH"] == "/opt/homebrew/bin:/usr/local/bin")
    }
}
