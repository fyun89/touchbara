import Testing
import TouchbaraCore

@testable import TouchbaraSystem

/// The `typeText` action through `SystemActionBridge`, with the typing step replaced by a spy: without the
/// Accessibility permission nothing may be typed at all, and a failure of the typing step must reach the
/// caller unchanged. The spy records texts, so no test posts an event or types into any app.
@Suite("typeText through the bridge")
struct SystemActionBridgeTypeTextTests {
    /// A bridge that asks the spy to type. `trusted` is what the bridge takes for the Accessibility
    /// permission.
    private static func makeBridge(_ spy: TypeTextSpy, trusted: Bool) -> SystemActionBridge {
        SystemActionBridge(isTrusted: { trusted }, typeText: spy.type)
    }

    /// Input: a button that types "Approve", and a process the system does not trust. Expected: `perform`
    /// throws `SystemError.permissionMissing("Accessibility")`, its message says what is missing, and the spy
    /// is never called. Why: without the permission no part of the text may reach the app in front, so
    /// nothing is typed.
    @Test("an untrusted bridge refuses a typeText and types nothing")
    func untrustedBridgeRefusesTypeText() throws {
        let spy = TypeTextSpy()
        let bridge = Self.makeBridge(spy, trusted: false)
        do {
            try bridge.perform(.typeText("Approve"))
            Issue.record("an untrusted bridge typed the text")
        } catch let error as SystemError {
            #expect(error.description.contains("Accessibility"), "the message names what is missing")
            guard case .permissionMissing(let what) = error else {
                Issue.record("an untrusted typeText threw \(error), not a missing permission")
                return
            }
            #expect(what == "Accessibility")
        } catch {
            Issue.record("an untrusted typeText threw \(error), which is not a SystemError")
        }
        #expect(spy.typed.isEmpty)
    }

    /// Input: a trusted process and the text "Approve". Expected: the spy is called exactly once with
    /// "Approve", and `perform` does not throw. Why: with the permission the bridge hands the whole text to
    /// the typing step once, and the typing step is the only thing that decides whether it worked.
    @Test("a trusted bridge types the text once")
    func trustedBridgeTypesTheTextOnce() throws {
        let spy = TypeTextSpy()
        let bridge = Self.makeBridge(spy, trusted: true)
        try bridge.perform(.typeText("Approve"))
        #expect(spy.typed == ["Approve"])
    }

    /// Input: a trusted process and a typing step that fails. Expected: `perform` throws the same error, and
    /// the spy was still called once. Why: a failure of the typing step is neither swallowed nor replaced, so
    /// the app can say what failed.
    @Test("a failing typing step is thrown through unchanged")
    func failingTypingStepIsThrownThrough() throws {
        let spy = TypeTextSpy()
        spy.refuse(with: SystemError.failed("x"))
        let bridge = Self.makeBridge(spy, trusted: true)
        do {
            try bridge.perform(.typeText("Approve"))
            Issue.record("a failing typing step was accepted")
        } catch let error as SystemError {
            guard case .failed(let what) = error else {
                Issue.record("perform threw \(error), which is not SystemError.failed")
                return
            }
            #expect(what == "x")
        } catch {
            Issue.record("perform threw \(error), which is not a SystemError")
        }
        #expect(spy.typed == ["Approve"])
    }

    /// Input: a switchGroup button and a trusted bridge. Expected: `perform` throws `SystemError.unsupported`
    /// and the spy is not called. Why: a mode switch is the app's own state, so the bridge refuses it as it
    /// always has, and adding the typeText action changes nothing for the other actions.
    @Test("a switchGroup button is still refused by a trusted bridge")
    func switchGroupIsStillRefused() throws {
        let spy = TypeTextSpy()
        let bridge = Self.makeBridge(spy, trusted: true)
        do {
            try bridge.perform(.switchGroup(PrebuiltGroups.mediaKeys.id))
            Issue.record("a switchGroup button was accepted")
        } catch let error as SystemError {
            guard case .unsupported(let reason) = error else {
                Issue.record("perform threw \(error), which is not SystemError.unsupported")
                return
            }
            #expect(!reason.isEmpty)
        } catch {
            Issue.record("perform threw \(error), which is not a SystemError")
        }
        #expect(spy.typed.isEmpty)
    }

    /// Input: a bridge built with no arguments at all, `SystemActionBridge()`, and the action
    /// `.switchGroup(PrebuiltGroups.mediaKeys.id)`. Expected: `perform` throws `SystemError.unsupported` with
    /// a reason that is not empty, and nothing is typed. Why: a mode switch is the app's own state, so the
    /// bridge the app builds itself has to refuse it, and the app builds that bridge with no arguments. This
    /// passes today: it guards the no-argument form the bridge must keep when its default arguments are
    /// replaced by a plain no-argument init. Only `switchGroup` is performed here, because `typeText`,
    /// `keystroke` and `mediaKey` on a bridge built without arguments would reach the real app.
    @Test("the bridge the app builds with no arguments still refuses a mode switch")
    func argumentFreeBridgeStillRefusesAModeSwitch() throws {
        do {
            try SystemActionBridge().perform(.switchGroup(PrebuiltGroups.mediaKeys.id))
            Issue.record("a switchGroup button was accepted by the bridge the app builds")
        } catch let error as SystemError {
            guard case .unsupported(let reason) = error else {
                Issue.record("perform threw \(error), which is not SystemError.unsupported")
                return
            }
            #expect(!reason.isEmpty)
        } catch {
            Issue.record("perform threw \(error), which is not a SystemError")
        }
    }
}

/// The typing step of the bridge in these tests. It records every text it was asked to type, in order, and
/// throws the error a test gave it. It builds no event and posts nothing, so no test types into any app.
private final class TypeTextSpy {
    /// The texts the bridge asked to type, in the order it asked. Empty when the bridge typed nothing.
    private(set) var typed: [String] = []

    private var failure: Error?

    /// Makes the next call throw `error`, which is how a test makes the typing step fail.
    func refuse(with error: Error) {
        failure = error
    }

    /// Records `text`, then throws the error this spy was told to throw, if it was told to.
    func type(_ text: String) throws {
        typed.append(text)
        if let failure {
            throw failure
        }
    }
}
