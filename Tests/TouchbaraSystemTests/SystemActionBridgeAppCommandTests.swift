import Foundation
import Testing
import TouchbaraCore

@testable import TouchbaraSystem

/// The `appCommand` action through `SystemActionBridge`. The bridge never runs an app's command: a press on a command
/// button goes through the bar's own runner. So the bridge refuses the action, and it types nothing.
@Suite("appCommand through the bridge")
struct SystemActionBridgeAppCommandTests {
    /// Input: a trusted bridge whose typing step records every text it is asked to type, and the action appCommand
    /// for app.herdr.split-right. Expected: perform throws a SystemError whose text says that app commands run only
    /// from the bar, and nothing is typed. Why: no other caller of the bridge runs a command, so a copied or planted
    /// action never reaches Herdr through here.
    @Test("a trusted bridge refuses an appCommand action and types nothing")
    func trustedBridgeRefusesAppCommand() {
        let recorder = TypedTextRecorder()
        let bridge = SystemActionBridge(isTrusted: { true }, typeText: recorder.record)
        do {
            try bridge.perform(.appCommand(button: "app.herdr.split-right"))
            Issue.record("the bridge accepted an appCommand action")
        } catch let error as SystemError {
            #expect(error.description == "App commands run only from the bar")
        } catch {
            Issue.record("perform threw \(error), which is not a SystemError")
        }
        #expect(recorder.texts.isEmpty)
    }
}

/// Records the texts the bridge asks to type, so that a test can see whether any text was typed.
private final class TypedTextRecorder {
    /// The texts in the order the bridge asked for them. Empty when nothing was typed.
    private(set) var texts: [String] = []

    /// Records one text the bridge asked to type.
    func record(_ text: String) {
        texts.append(text)
    }
}
