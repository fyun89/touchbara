import Foundation
import Testing

@testable import TouchbaraCore

/// The icon fields of a bar item in its JSON form: the symbol colour and the image. The file
/// keeps a symbol and a picture together. Which one is drawn is for the drawing rule to decide, not for the reader.
@Suite("Bar item icon JSON")
struct BarItemIconCodingTests {
    private static let red = HexColor(red: 0xFF, green: 0x00, blue: 0x00)
    private static let keystroke = BarAction.keystroke(keyCode: 0, modifiers: [])

    /// Input: a button with the symbol "terminal", the colour #FF0000 and no image. Expected: the text holds
    /// "symbolColor":"#FF0000", and decoding the text gives back an equal item. Why: a colour the user picked must
    /// survive a save, and the file writes it as readable hex text.
    @Test("a symbol colour is written as #RRGGBB and reads back")
    func symbolColourRoundTrips() throws {
        let item = BarItem(
            id: "deploy", kind: .button(Self.keystroke), title: "Deploy", symbol: "terminal",
            symbolColor: Self.red)
        let text = try encodeJSON(item)
        #expect(text.contains(##""symbolColor":"#FF0000""##))
        #expect(try decodeJSON(BarItem.self, text) == item)
    }

    /// Input: a button with the picture "button-build-1a2b3c4d.png" and no symbol. Expected: the text holds the key
    /// "image" with the object {"file":"button-build-1a2b3c4d.png"}, and the item reads back equal. Why: a picture is
    /// named by its file in images/, and that name is what a save writes and a read takes back.
    @Test("a picture is written as its file name and reads back")
    func pictureRoundTrips() throws {
        let item = BarItem(
            id: "build", kind: .button(Self.keystroke), title: "Build",
            image: .picture("button-build-1a2b3c4d.png"))
        let text = try encodeJSON(item)
        #expect(text.contains(#""image":{"file":"button-build-1a2b3c4d.png"}"#))
        #expect(try decodeJSON(BarItem.self, text) == item)
    }

    /// Input: a button that opens Chrome with the app icon as its image. Expected: the text holds "image":"appIcon",
    /// and the item reads back equal. Why: the app icon is the default image of an Open App button, so its word is
    /// part of the file form.
    @Test("the app icon is written as the word appIcon and reads back")
    func appIconRoundTrips() throws {
        let chrome = URL(string: "file:///Applications/Google%20Chrome.app")!
        let item = BarItem(id: "chrome", kind: .button(.openURL(chrome)), title: "Chrome", image: .appIcon)
        let text = try encodeJSON(item)
        #expect(text.contains(#""image":"appIcon""#))
        #expect(try decodeJSON(BarItem.self, text) == item)
    }

    /// Input: a button with the symbol "star", the colour #FF0000 and a picture. Expected: the text keeps all three
    /// keys, and the item reads back equal. Why: the file keeps the symbol under the picture, so the picture can be
    /// taken away later without losing the symbol. Which one is drawn is the drawing rule's job.
    @Test("a symbol and a picture both stay in the file")
    func symbolAndPictureBothStay() throws {
        let item = BarItem(
            id: "star", kind: .button(Self.keystroke), title: "Star", symbol: "star", symbolColor: Self.red,
            image: .picture("button-star-1a2b3c4d.png"))
        let text = try encodeJSON(item)
        #expect(text.contains(#""symbol":"star""#))
        #expect(text.contains(##""symbolColor":"#FF0000""##))
        #expect(text.contains(#""image":{"file":"button-star-1a2b3c4d.png"}"#))
        #expect(try decodeJSON(BarItem.self, text) == item)
    }

    /// Input: two buttons, the first with the symbol "star" and the colour #FF0000 (the control), the second with the
    /// same colour but no symbol. Expected: the control keeps its colour, and the second has no colour. Why: a colour
    /// only applies to a symbol, so a colour with no symbol to tint is not kept.
    @Test("a symbol colour is read only when the button has a symbol")
    func colourWithoutSymbolIsIgnored() throws {
        let action = #""action":{"type":"keystroke","keyCode":0}"#
        let control = try decodeJSON(
            BarItem.self, ##"{"type":"button","id":"a","symbol":"star","symbolColor":"#FF0000",\##(action)}"##
        )
        #expect(control.symbolColor == Self.red)
        let withoutSymbol = try decodeJSON(
            BarItem.self, ##"{"type":"button","id":"b","symbolColor":"#FF0000",\##(action)}"##)
        #expect(withoutSymbol.symbolColor == nil)
    }

    /// Input: two buttons with the symbol "terminal", the first with the colour #FF0000 (the control) and the second
    /// with the colour "red", which is not #RRGGBB. Expected: the control reads its colour, and the second reads no
    /// colour and no error. Why: a bad colour is ignored and the button draws in the default colour, so a hand edit
    /// never refuses the file.
    @Test("a colour that is not #RRGGBB is ignored, not refused")
    func badColourIsIgnored() throws {
        let action = #""action":{"type":"keystroke","keyCode":0}"#
        let control = try decodeJSON(
            BarItem.self,
            ##"{"type":"button","id":"a","symbol":"terminal","symbolColor":"#FF0000",\##(action)}"##)
        #expect(control.symbolColor == Self.red)
        let bad = try decodeJSON(
            BarItem.self, #"{"type":"button","id":"b","symbol":"terminal","symbolColor":"red",\#(action)}"#)
        #expect(bad.symbolColor == nil)
    }

    /// Input: one button with the picture {"file":"button-star-1a2b3c4d.png"} (the control), and two buttons whose
    /// image is an unknown form, the text "photo" and the number 5. Expected: the control reads its picture, and the
    /// two unknown forms read with no picture and no error. Why: an image form the reader does not know is
    /// ignored, so the button draws without a picture.
    @Test("an image form the reader does not know is ignored, not refused")
    func unknownImageFormIsIgnored() throws {
        let action = #""action":{"type":"keystroke","keyCode":0}"#
        let control = try decodeJSON(
            BarItem.self,
            #"{"type":"button","id":"a","image":{"file":"button-star-1a2b3c4d.png"},\#(action)}"#)
        #expect(control.image == .picture("button-star-1a2b3c4d.png"))
        for image in [#""photo""#, "5"] {
            let item = try decodeJSON(
                BarItem.self, #"{"type":"button","id":"b","image":\#(image),\#(action)}"#)
            #expect(item.image == nil, "the image \(image) must be ignored")
        }
    }

    /// Input: one button with the picture {"file":"button-x-1a2b3c4d.png"} (the control), and one with the picture
    /// {"file":"../x.png"}, a name that leaves images/. Expected: the control reads its picture, and the unsafe name
    /// is kept as a picture with that name, with no error. Why: the reader keeps the name so the sheet can say the
    /// picture is missing; the picture rule decides it is never read.
    @Test("a picture name that leaves images/ is kept as a picture, not refused")
    func unsafePictureNameIsKept() throws {
        let action = #""action":{"type":"keystroke","keyCode":0}"#
        let control = try decodeJSON(
            BarItem.self, #"{"type":"button","id":"a","image":{"file":"button-x-1a2b3c4d.png"},\#(action)}"#)
        #expect(control.image == .picture("button-x-1a2b3c4d.png"))
        let unsafe = try decodeJSON(
            BarItem.self, #"{"type":"button","id":"b","image":{"file":"../x.png"},\#(action)}"#)
        #expect(unsafe.image == .picture("../x.png"))
    }
}
