import Foundation
import Testing
import TouchbaraCore

@testable import TouchbaraSystem

/// The `runScript` action through `SystemActionBridge`. The bridge never runs a script: a script button runs
/// only from the bar. The switch and the approvals are not part of this bridge, so the state this test can
/// build is the strongest one available before they exist: the Accessibility check passes, and the file is a
/// real executable in a temporary folder that would write a marker file if it ran.
@Suite("runScript through the bridge")
struct SystemActionBridgeRunScriptTests {
    /// Input: a trusted bridge, and an executable script in a temporary folder that creates a marker file when it
    /// runs, named by the action. Expected: perform throws a SystemError whose text says that script buttons run only
    /// from the bar, and the marker file does not exist. Why: no other caller of the bridge runs a script, whatever
    /// the switch or the approval says, so the script is never started from here.
    @Test("a trusted bridge refuses a runScript action and the script never runs")
    func trustedBridgeRefusesRunScript() throws {
        try withTemporaryDirectory { folder in
            let marker = folder.appending(path: "ran.txt")
            let script = folder.appending(path: "deploy.sh")
            try "#!/bin/sh\ntouch \"\(marker.path)\"\n".write(to: script, atomically: true, encoding: .utf8)
            try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: script.path)
            let bridge = SystemActionBridge(isTrusted: { true }, typeText: { _ in })
            do {
                try bridge.perform(.runScript(path: script.path))
                Issue.record("the bridge accepted a runScript action")
            } catch let error as SystemError {
                #expect(error.description.contains("Script buttons run only from the bar"))
            } catch {
                Issue.record("perform threw \(error), which is not a SystemError")
            }
            #expect(FileManager.default.fileExists(atPath: marker.path) == false)
        }
    }
}
