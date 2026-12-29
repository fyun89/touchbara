import Foundation
import Testing

@testable import TouchbaraCore

@Suite("Bar action JSON")
struct BarActionCodingTests {
    static let samples: [BarAction] = [
        .keystroke(keyCode: 53, modifiers: []),
        .keystroke(keyCode: 96, modifiers: [.command, .shift]),
        .mediaKey(.playPause),
        .openURL(URL(string: "file:///Applications/Safari.app")!),
        .switchGroup(PrebuiltGroups.mediaKeys.id)
    ]

    @Test("a keystroke decodes its key code and modifiers")
    func decodesKeystroke() throws {
        let json = #"{"type":"keystroke","keyCode":53,"modifiers":["command","shift"]}"#
        let action = try decodeJSON(BarAction.self, json)
        #expect(action == .keystroke(keyCode: 53, modifiers: [.command, .shift]))
    }

    @Test("a keystroke without modifiers has none")
    func decodesKeystrokeWithoutModifiers() throws {
        let action = try decodeJSON(BarAction.self, #"{"type":"keystroke","keyCode":122}"#)
        #expect(action == .keystroke(keyCode: 122, modifiers: []))
    }

    @Test("a key code above 65535 is rejected with a message that names it")
    func rejectsKeyCodeOutOfRange() {
        let problem = decodingProblem(BarAction.self, #"{"type":"keystroke","keyCode":70000}"#)
        #expect(problem?.contains("keyCode") == true)
    }

    @Test("an unknown modifier is rejected with a message that names it")
    func rejectsUnknownModifier() {
        let json = #"{"type":"keystroke","keyCode":53,"modifiers":["hyper"]}"#
        #expect(decodingProblem(BarAction.self, json)?.contains("hyper") == true)
    }

    @Test("each media key decodes by name")
    func decodesMediaKeys() throws {
        let keys: [(String, MediaKey)] = [
            ("playPause", .playPause), ("next", .next), ("previous", .previous)
        ]
        for (name, key) in keys {
            let json = "{\"type\":\"mediaKey\",\"key\":\"" + name + "\"}"
            let action = try decodeJSON(BarAction.self, json)
            #expect(action == .mediaKey(key))
        }
    }

    @Test("an unknown media key is rejected with a message that names it")
    func rejectsUnknownMediaKey() {
        #expect(
            decodingProblem(BarAction.self, #"{"type":"mediaKey","key":"rewind"}"#)?.contains("rewind")
                == true)
    }

    @Test("an openURL with an empty or unparsable url is rejected")
    func rejectsBadURL() {
        #expect(decodingProblem(BarAction.self, #"{"type":"openURL","url":""}"#)?.contains("url") == true)
    }

    @Test("each prebuilt group id decodes by name in a switchGroup action")
    func decodesSwitchGroup() throws {
        // Input: a switchGroup action naming each prebuilt group. Expected: each decodes to a switch to that group.
        // Why: a switch names its target group by id (switchMode becomes switchGroup(GroupID)).
        for id in PrebuiltGroups.all.map(\.id) {
            let json = "{\"type\":\"switchGroup\",\"group\":\"" + id.rawValue + "\"}"
            let action = try decodeJSON(BarAction.self, json)
            #expect(action == .switchGroup(id))
        }
    }

    @Test("a switchGroup to a group the file does not hold still decodes, and the bar draws it disabled")
    func decodesSwitchGroupToAnUnknownGroup() throws {
        // Input: a switchGroup naming `sideways`, a group id the file does not hold. Expected: it decodes to a switch
        // to `sideways`. Why: the load does not refuse a missing group; GroupTarget.resolve has the bar draw that
        // button disabled with a message.
        let target = try #require(GroupID("sideways"))
        let action = try decodeJSON(BarAction.self, #"{"type":"switchGroup","group":"sideways"}"#)
        #expect(action == .switchGroup(target))
    }

    @Test("an unknown action type is rejected with a message that names it")
    func rejectsUnknownActionType() {
        #expect(decodingProblem(BarAction.self, #"{"type":"teleport"}"#)?.contains("teleport") == true)
    }

    @Test("an action survives an encode and decode round trip", arguments: BarActionCodingTests.samples)
    func roundTrips(action: BarAction) throws {
        let text = try encodeJSON(action)
        let decoded = try decodeJSON(BarAction.self, text)
        #expect(decoded == action)
    }

    @Test("a keystroke is written with its type and sorted modifier names")
    func writesKeystrokeReadably() throws {
        let text = try encodeJSON(BarActionCodingTests.samples[1])
        #expect(text.contains(#""type":"keystroke""#))
        #expect(text.contains(#""modifiers":["command","shift"]"#))
    }

    @Test("an openURL that points at a script is rejected, so no shell action can come through openURL")
    func rejectsScriptURLs() {
        for name in ["clean.command", "run.tool", "install.sh", "UPPER.COMMAND"] {
            let json = #"{"type":"openURL","url":"file:///Users/me/bin/\#(name)"}"#
            #expect(decodingProblem(BarAction.self, json)?.contains("script") == true)
        }
    }

    @Test("an openURL to an app bundle is still accepted")
    func acceptsAppURL() throws {
        let json = #"{"type":"openURL","url":"file:///Applications/Safari.app"}"#
        let action = try decodeJSON(BarAction.self, json)
        #expect(action == .openURL(URL(string: "file:///Applications/Safari.app")!))
    }

    @Test("an openURL whose scheme has a space is rejected as not a valid URL")
    func rejectsSpaceInScheme() {
        let json = #"{"type":"openURL","url":"ht tp://example.com"}"#
        #expect(decodingProblem(BarAction.self, json)?.contains("not a valid URL") == true)
    }
}
