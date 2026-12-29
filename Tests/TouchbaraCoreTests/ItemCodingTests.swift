import CoreGraphics
import Foundation
import Testing

@testable import TouchbaraCore

@Suite("Bar item JSON")
struct ItemCodingTests {
    static let samples: [BarItem] = [
        BarItem(id: "esc", kind: .button(.keystroke(keyCode: 53, modifiers: [])), title: "Esc"),
        BarItem(id: "awake", kind: .toggle(.keepDisplayAwake), title: "Awake", symbol: "sun.max"),
        BarItem(id: "volume", kind: .slider(.outputVolume), width: .flexible(minimum: 100, preferred: 200)),
        BarItem(id: "gap", kind: .spacer, width: .fixed(12))
    ]

    @Test("a button with an openURL action decodes from the readable form")
    func decodesButtonWithOpenURL() throws {
        let json = """
            {"type":"button","id":"safari","title":"Safari","symbol":"safari",
             "action":{"type":"openURL","url":"file:///Applications/Safari.app"}}
            """
        let item = try decodeJSON(BarItem.self, json)
        #expect(item.id == "safari")
        #expect(item.title == "Safari")
        #expect(item.symbol == "safari")
        #expect(item.kind == .button(.openURL(URL(string: "file:///Applications/Safari.app")!)))
        #expect(item.width == .fixed(60))
    }

    @Test("a toggle names a flag setting and takes the default button width")
    func decodesToggle() throws {
        let json = """
            {"type":"toggle","id":"awake","title":"Awake","symbol":"sun.max",
             "setting":"keepDisplayAwake"}
            """
        let item = try decodeJSON(BarItem.self, json)
        #expect(item.kind == .toggle(.keepDisplayAwake))
        #expect(item.width == .fixed(60))
    }

    @Test("a slider names a level setting and defaults to a flexible width")
    func decodesSliderWithDefaultWidth() throws {
        let json = #"{"type":"slider","id":"volume","setting":"outputVolume"}"#
        let item = try decodeJSON(BarItem.self, json)
        #expect(item.kind == .slider(.outputVolume))
        #expect(item.width == .flexible(minimum: 120, preferred: 240))
        #expect(item.title == "")
        #expect(item.symbol == nil)
    }

    @Test("a spacer without a width is a fixed 16 point gap")
    func decodesSpacerWithDefaultWidth() throws {
        let item = try decodeJSON(BarItem.self, #"{"type":"spacer","id":"gap"}"#)
        #expect(item.kind == .spacer)
        #expect(item.width == .fixed(16))
    }

    @Test("a plain number for width is a fixed width in points")
    func decodesFixedWidth() throws {
        let item = try decodeJSON(BarItem.self, #"{"type":"spacer","id":"gap","width":80}"#)
        #expect(item.width == .fixed(80))
    }

    @Test("an object with minimum and preferred is a flexible width")
    func decodesFlexibleWidth() throws {
        let json = """
            {"type":"slider","id":"volume","setting":"outputVolume",
             "width":{"minimum":100,"preferred":300}}
            """
        let item = try decodeJSON(BarItem.self, json)
        #expect(item.width == .flexible(minimum: 100, preferred: 300))
    }

    @Test("an unknown item type fails with a message that names it")
    func rejectsUnknownItemType() {
        let problem = decodingProblem(BarItem.self, #"{"type":"carousel","id":"x"}"#)
        #expect(problem?.contains("carousel") == true)
    }

    @Test("an item without an id fails to decode")
    func rejectsMissingID() {
        #expect(decodingProblem(BarItem.self, #"{"type":"spacer"}"#)?.contains("'id'") == true)
    }

    @Test("an unknown setting name fails with a message that names it")
    func rejectsUnknownSetting() {
        let problem = decodingProblem(BarItem.self, #"{"type":"toggle","id":"x","setting":"brightness"}"#)
        #expect(problem?.contains("brightness") == true)
    }

    @Test("a toggle cannot use a level setting")
    func rejectsToggleOnLevelSetting() {
        let problem = decodingProblem(BarItem.self, #"{"type":"toggle","id":"x","setting":"outputVolume"}"#)
        #expect(problem?.contains("flag") == true)
    }

    @Test("a slider cannot use a flag setting")
    func rejectsSliderOnFlagSetting() {
        let problem = decodingProblem(BarItem.self, #"{"type":"slider","id":"x","setting":"outputMute"}"#)
        #expect(problem?.contains("level") == true)
    }

    @Test("a negative fixed width is rejected")
    func rejectsNegativeWidth() {
        let problem = decodingProblem(BarItem.self, #"{"type":"spacer","id":"gap","width":-5}"#)
        #expect(problem?.contains("negative") == true)
    }

    @Test("a flexible width whose minimum is above its preferred width is rejected")
    func rejectsMinimumAbovePreferred() {
        let json = """
            {"type":"slider","id":"v","setting":"outputVolume",
             "width":{"minimum":300,"preferred":100}}
            """
        let problem = decodingProblem(BarItem.self, json)
        #expect(problem?.contains("minimum") == true)
    }

    @Test("an item survives an encode and decode round trip", arguments: ItemCodingTests.samples)
    func roundTrips(item: BarItem) throws {
        let text = try encodeJSON(item)
        let decoded = try decodeJSON(BarItem.self, text)
        #expect(decoded == item)
    }

    @Test("a fixed width is written as a plain number and a flexible width as an object")
    func writesWidthReadably() throws {
        let gap = try encodeJSON(ItemCodingTests.samples[3])
        #expect(gap.contains(#""width":12"#))
        let volume = try encodeJSON(ItemCodingTests.samples[2])
        #expect(volume.contains(#""width":{"minimum":100,"preferred":200}"#))
    }

    @Test("a missing symbol is left out of the written form")
    func omitsMissingSymbol() throws {
        let text = try encodeJSON(ItemCodingTests.samples[3])
        #expect(text.contains("symbol") == false)
    }

    @Test("a spacer with no width is written without a width key")
    func writesAutoSpacerWithoutWidth() throws {
        // Input: a spacer built with no width, so its width is Auto. Expected: exactly {"id":"spacer","type":"spacer"}.
        // Why: a saved file names only the widths the user set; Auto is the absence of the key.
        let text = try encodeJSON(BarItem(id: "spacer", kind: .spacer))
        #expect(text == #"{"id":"spacer","type":"spacer"}"#)
    }

    @Test("a default button with no width is written without a width key")
    func writesAutoButtonWithoutWidth() throws {
        // Input: a button with a title and no width, so its width is Auto. Expected: no "width" in the text.
        // Why: an Auto button follows the kind's base width when that default changes; writing 60 or 64 would freeze it
        // at today's value.
        let esc = BarItem(id: "esc", kind: .button(.keystroke(keyCode: 53, modifiers: [])), title: "Esc")
        #expect(try encodeJSON(esc).contains("width") == false)
    }

    @Test("an explicit width is written even when it equals the default button width")
    func writesExplicitWidth() throws {
        // Input: a spacer with an explicit width of 60. Expected: "width":60 in the text. Why: a width the
        // user set is kept on save even when it matches today's default, so a later change to the default
        // does not move it.
        let text = try encodeJSON(BarItem(id: "wide", kind: .spacer, width: .fixed(60)))
        #expect(text.contains(#""width":60"#))
    }

    @Test("an item with no width and one with an explicit 60 point width are not equal")
    func autoAndExplicitSixtyAreDifferent() {
        // Input: a spacer built with no width, and the same spacer with an explicit width of 60. Expected: the first
        // has no explicit width, the second has .fixed(60), and the two items are not equal. Why: they save
        // differently (no width key, and "width":60), so the bar must not treat them as one item.
        let auto = BarItem(id: "wide", kind: .spacer)
        let explicit = BarItem(id: "wide", kind: .spacer, width: .fixed(60))
        #expect(auto.explicitWidth == nil)
        #expect(explicit.explicitWidth == .fixed(60))
        #expect(auto != explicit)
    }

    @Test("a file with a width key keeps that width as an explicit width")
    func decodedWidthKeyIsExplicit() throws {
        // Input: a spacer with "width":64, the width of the old default button. Expected: explicit width .fixed(64) and
        // resolved width .fixed(64). Why: a saved 64 point item stays 64 now that the default button is 60.
        let item = try decodeJSON(BarItem.self, #"{"type":"spacer","id":"gap","width":64}"#)
        #expect(item.explicitWidth == .fixed(64))
        #expect(item.width == .fixed(64))
    }

    @Test("a spacer with no width key decodes as Auto and resolves to the 16 point spacer width")
    func decodedMissingWidthIsAuto() throws {
        // Input: {"type":"spacer","id":"gap"}. Expected: no explicit width, and a resolved width of .fixed(16). Why: a
        // missing width key is Auto, which resolves to the kind's own default.
        let item = try decodeJSON(BarItem.self, #"{"type":"spacer","id":"gap"}"#)
        #expect(item.explicitWidth == nil)
        #expect(item.width == .fixed(16))
    }

    static let widthForms: [BarItem] = [
        BarItem(id: "esc", kind: .button(.keystroke(keyCode: 53, modifiers: [])), title: "Esc"),
        BarItem(id: "wide", kind: .spacer, width: .fixed(60)),
        BarItem(id: "gap", kind: .spacer, width: .fixed(64))
    ]

    @Test(
        "Auto and explicit widths each survive an encode and decode round trip",
        arguments: ItemCodingTests.widthForms)
    func roundTripsEachWidthForm(item: BarItem) throws {
        // Inputs: an Auto button, an explicit 60 point spacer and an explicit 64 point spacer. Expected: each decodes
        // to an equal item with the same explicit width. Why: a save must neither turn Auto into a fixed width nor drop
        // an explicit one.
        let decoded = try decodeJSON(BarItem.self, try encodeJSON(item))
        #expect(decoded == item)
        #expect(decoded.explicitWidth == item.explicitWidth)
    }
}
