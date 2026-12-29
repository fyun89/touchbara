import Testing
import TouchbaraCore

@testable import TouchbaraSystem

/// The failure line of an app command. The existing "<what> failed" form takes the command name from the app's words.
@Suite("App command failure line")
struct AppCommandFailureLineTests {
    /// Input: the command name for Herdr, given to `SystemError.failed`. Expected: the line reads "Herdr command
    /// failed". Why: the status menu names the command that failed, and it never shows the tool's own output.
    @Test("a failed Herdr command reads as Herdr command failed")
    func failureLineReadsCommandFailed() {
        let error = SystemError.failed(AppCommandWords.commandName(app: "Herdr"))
        #expect(error.description == "Herdr command failed")
    }
}
