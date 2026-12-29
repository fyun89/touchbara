import Foundation
import Testing

@testable import TouchbaraCore

/// Which icon a button draws: the image when the bar can draw it, else the symbol when the system knows it,
/// else no icon. The rule has one home, `IconChoice.choose`, and `BarItem` asks it.
@Suite("Which icon a button draws")
struct ButtonIconChoiceTests {
    /// The app file URL the builder stores for Google Chrome.
    private static let chromeURL = URL(string: "file:///Applications/Google%20Chrome.app")!

    /// A button with the given icon fields and a keystroke action, unless `kind` says otherwise.
    private static func button(
        symbol: String? = nil, symbolColor: HexColor? = nil, image: ItemImage? = nil, kind: ItemKind? = nil
    ) -> BarItem {
        BarItem(
            id: "button-test", kind: kind ?? .button(.keystroke(keyCode: 0, modifiers: [])), title: "Test",
            symbol: symbol, symbolColor: symbolColor, image: image)
    }

    /// Input: a button with the symbol "star" and a picture, where the symbol is known and the picture can be
    /// drawn. Expected: the picture is the icon and the button has an icon. Why: an image wins over a symbol
    /// when both are set (the file rule of BarItem).
    @Test("a picture that can be drawn wins over the symbol")
    func imageWinsWhenTheBarCanDrawIt() {
        let item = Self.button(symbol: "star", image: .picture("button-test-1a2b3c4d.png"))
        #expect(item.iconChoice(symbolKnown: true, imageDrawable: true) == .image)
        #expect(item.hasIcon(symbolKnown: true, imageDrawable: true))
    }

    /// Input: an Open App button with the app icon, no symbol, and an app that can be drawn. Expected: the
    /// app icon is the icon. Why: the app's own icon is the default for an Open App button.
    @Test("an app icon is drawn with no symbol at all")
    func appIconIsDrawnWithoutASymbol() {
        let item = Self.button(image: .appIcon, kind: .button(.openURL(Self.chromeURL)))
        #expect(item.iconChoice(symbolKnown: false, imageDrawable: true) == .image)
        #expect(item.hasIcon(symbolKnown: false, imageDrawable: true))
    }

    /// Input: a button with a picture that cannot be drawn (the file is missing) and the symbol "star", which
    /// is known. Expected: the symbol is the icon. Why: for a missing picture the bar shows its title alone,
    /// and a symbol the button also holds stands in for it.
    @Test("a picture that cannot be drawn falls back to the symbol")
    func missingPictureFallsBackToTheSymbol() {
        let item = Self.button(symbol: "star", image: .picture("button-test-1a2b3c4d.png"))
        #expect(item.iconChoice(symbolKnown: true, imageDrawable: false) == .symbol)
    }

    /// Input: a button whose only icon is a picture that cannot be drawn. Expected: no icon, so the button
    /// has no icon for the labels rule. Why: a missing picture counts as no icon, so with the labels off its
    /// title stays.
    @Test("a picture that cannot be drawn with no symbol is no icon")
    func missingPictureWithNoSymbolIsNoIcon() {
        let item = Self.button(image: .picture("button-test-1a2b3c4d.png"))
        #expect(item.iconChoice(symbolKnown: false, imageDrawable: false) == .noIcon)
        #expect(item.hasIcon(symbolKnown: false, imageDrawable: false) == false)
    }

    /// Input: a button with the symbol "no.such.symbol", which the system does not know, and no picture. Expected: no
    /// icon. Why: a symbol the system does not know draws nothing, as it always has, so the title stays.
    @Test("a symbol the system does not know is no icon")
    func unknownSymbolIsNoIcon() {
        let item = Self.button(symbol: "no.such.symbol")
        #expect(item.iconChoice(symbolKnown: false, imageDrawable: false) == .noIcon)
    }

    /// Input: a button with the symbol "star", which the system knows, and no picture. Expected: the symbol is the
    /// icon. Why: the ordinary case, every preset button, must keep drawing its symbol.
    @Test("a known symbol is the icon")
    func knownSymbolIsTheIcon() {
        let item = Self.button(symbol: "star")
        #expect(item.iconChoice(symbolKnown: true, imageDrawable: false) == .symbol)
        #expect(item.hasIcon(symbolKnown: true, imageDrawable: false))
    }

    /// Input: a button with neither a symbol nor an image. Expected: no icon. Why: such a button shows its title alone.
    @Test("a button with no symbol and no image has no icon")
    func noSymbolAndNoImageIsNoIcon() {
        let item = Self.button()
        #expect(item.iconChoice(symbolKnown: false, imageDrawable: false) == .noIcon)
        #expect(item.hasIcon(symbolKnown: false, imageDrawable: false) == false)
    }

    /// Input: a button with no picture but a drawable flag set. Expected: the flag is ignored and the symbol decides.
    /// Why: a flag about a picture cannot give an icon to an item that holds no picture.
    @Test("the drawable flag is ignored when the item holds no image")
    func drawableFlagWithoutAnImageIsIgnored() {
        #expect(Self.button().iconChoice(symbolKnown: false, imageDrawable: true) == .noIcon)
        #expect(Self.button(symbol: "star").iconChoice(symbolKnown: true, imageDrawable: true) == .symbol)
    }

    /// One row of the choice table: the four facts in the order `IconChoice.choose` takes them, then the choice.
    private struct ChoiceCase {
        let hasImage: Bool
        let imageDrawable: Bool
        let hasSymbol: Bool
        let symbolKnown: Bool
        let expected: IconChoice

        init(
            _ hasImage: Bool, _ imageDrawable: Bool, _ hasSymbol: Bool, _ symbolKnown: Bool,
            _ expected: IconChoice
        ) {
            self.hasImage = hasImage
            self.imageDrawable = imageDrawable
            self.hasSymbol = hasSymbol
            self.symbolKnown = symbolKnown
            self.expected = expected
        }
    }

    /// Every combination of "holds an image", "image can be drawn", "holds a symbol" and "symbol is
    /// known", with the choice each one gives.
    private static let choiceCases: [ChoiceCase] = [
        ChoiceCase(true, true, true, true, .image),
        ChoiceCase(true, true, false, false, .image),
        ChoiceCase(true, true, true, false, .image),
        ChoiceCase(true, false, true, true, .symbol),
        ChoiceCase(true, false, false, false, .noIcon),
        ChoiceCase(true, false, true, false, .noIcon),
        ChoiceCase(false, true, true, true, .symbol),
        ChoiceCase(false, true, false, false, .noIcon),
        ChoiceCase(false, false, true, true, .symbol),
        ChoiceCase(false, false, true, false, .noIcon),
        ChoiceCase(false, false, false, false, .noIcon),
        ChoiceCase(false, false, false, true, .noIcon)
    ]

    /// Input: the twelve-row table of the four facts, with the expected choice of each row. Expected: the image when
    /// the item holds one that can be drawn, else the symbol when it holds one the system knows, else no icon. Why:
    /// the whole rule in one table, so a change to any branch shows in one place.
    @Test("the choice follows the rule for every combination of the four facts")
    func choiceTable() {
        for row in Self.choiceCases {
            let choice = IconChoice.choose(
                hasImage: row.hasImage, imageDrawable: row.imageDrawable, hasSymbol: row.hasSymbol,
                symbolKnown: row.symbolKnown)
            #expect(choice == row.expected, "\(row)")
        }
    }

    /// Input: an app-icon button with no symbol and the labels off, and the same button with the labels on.
    /// Expected: with the labels off the title is hidden, so the icon stands alone; with the labels on the
    /// title shows. Why: an app icon shows as the icon only, with the title hidden.
    @Test("an app icon with no symbol shows the icon alone when the labels are off")
    func appIconAloneWithTheLabelsOff() {
        let item = Self.button(image: .appIcon, kind: .button(.openURL(Self.chromeURL)))
        let hasIcon = item.hasIcon(symbolKnown: false, imageDrawable: true)
        #expect(AppearanceRules.showsTitle(symbolKnown: hasIcon, labelsOn: false) == false)
        #expect(AppearanceRules.showsTitle(symbolKnown: hasIcon, labelsOn: true))
    }

    /// Input: a picture button with no symbol whose file is missing, with the labels off. Expected: its
    /// title shows. Why: a missing picture shows the title alone, so the title must be the one label left.
    @Test("a missing picture with no symbol keeps its title with the labels off")
    func missingPictureKeepsItsTitleWithTheLabelsOff() {
        let item = Self.button(image: .picture("button-test-1a2b3c4d.png"))
        let hasIcon = item.hasIcon(symbolKnown: false, imageDrawable: false)
        #expect(AppearanceRules.showsTitle(symbolKnown: hasIcon, labelsOn: false))
    }

    /// Input: a button with a symbol and a colour, where the symbol is the icon and the button is enabled.
    /// Expected: the colour, so a red symbol draws red. Why: the drawn symbol takes the colour it is given.
    @Test("a drawn symbol takes its colour when the button is enabled")
    func drawnSymbolTakesItsColour() {
        let red = HexColor(red: 255, green: 0, blue: 0)
        let item = Self.button(symbol: "star", symbolColor: red)
        #expect(item.drawnSymbolColor(for: .symbol, enabled: true) == red)
    }

    /// Input: a red symbol on a disabled button. Expected: no colour, so the view draws the disabled grey.
    /// Why: a disabled button draws its symbol grey, whatever its colour.
    @Test("a disabled button takes no symbol colour")
    func disabledButtonTakesNoSymbolColour() {
        let item = Self.button(symbol: "star", symbolColor: HexColor(red: 255, green: 0, blue: 0))
        #expect(item.drawnSymbolColor(for: .symbol, enabled: false) == nil)
    }

    /// Input: a picture or an app icon with a colour set, drawn on an enabled button. Expected: no colour.
    /// Why: the colour applies to preset symbols only; a picture is drawn as it is and never tinted.
    @Test("a picture or an app icon takes no symbol colour")
    func imageTakesNoSymbolColour() {
        let red = HexColor(red: 255, green: 0, blue: 0)
        let picture = Self.button(
            symbol: "star", symbolColor: red, image: .picture("button-test-1a2b3c4d.png"))
        #expect(picture.drawnSymbolColor(for: .image, enabled: true) == nil)
        let app = Self.button(symbolColor: red, image: .appIcon)
        #expect(app.drawnSymbolColor(for: .image, enabled: true) == nil)
    }

    /// Input: a colour on an item that draws no icon. Expected: no colour. Why: a symbol colour without a
    /// symbol is ignored, so nothing is drawn in it.
    @Test("a colour with no drawn symbol is no colour")
    func colourWithoutADrawnSymbolIsNoColour() {
        let item = Self.button(symbolColor: HexColor(red: 255, green: 0, blue: 0))
        #expect(item.drawnSymbolColor(for: .noIcon, enabled: true) == nil)
    }

    /// Input: an Open App button whose action is the app file URL of Google Chrome. Expected: the app's URL, with its
    /// space in the path. Why: the App Icon of a button is the icon of the app that button opens.
    @Test("an Open App button opens the app at its file URL")
    func openAppButtonOpensItsApp() {
        let item = Self.button(kind: .button(.openURL(Self.chromeURL)))
        #expect(item.openedAppURL == Self.chromeURL)
        #expect(item.openedAppURL?.path == "/Applications/Google Chrome.app")
    }

    /// Input: a website, a key press, a group switch, a toggle, and a file URL to a document, not an app. Expected: no
    /// app for any of them. Why: only an app file URL names an app whose icon an App Icon may show.
    @Test("no other button, and no document, opens an app")
    func otherButtonsOpenNoApp() {
        let website = Self.button(kind: .button(.openURL(URL(string: "https://example.com")!)))
        let document = Self.button(kind: .button(.openURL(URL(string: "file:///Users/me/notes.txt")!)))
        let keys = Self.button(kind: .button(.keystroke(keyCode: 0, modifiers: [])))
        let group = Self.button(kind: .button(.switchGroup(GroupID("media")!)))
        let toggle = BarItem(id: "toggle", kind: .toggle(.keepDisplayAwake))
        let spacer = BarItem(id: "spacer", kind: .spacer)
        for item in [website, document, keys, group, toggle, spacer] {
            #expect(item.openedAppURL == nil, "\(item.id) opens no app")
        }
    }
}
