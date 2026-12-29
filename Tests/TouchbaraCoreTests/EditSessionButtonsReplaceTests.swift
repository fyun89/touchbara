import CoreGraphics
import Foundation
import Testing

@testable import TouchbaraCore

/// Changing a builder button: the new definition goes to every user-built copy of the id, in every
/// group and in Hidden, each copy keeps its place, and the width is refitted only when the builder set
/// the width and every group still draws all it drew.
@Suite("Changing a builder button in the edit session")
struct EditSessionButtonsReplaceTests {
    private static let github = URL(string: "https://github.com")!
    private static let measure = ButtonWidth(titleWidth: { CGFloat($0.count) * 7 }, iconWidth: 18, gap: 4)

    /// The button "Go" as the builder first makes it: a web address with the globe, at the 60 point width the
    /// builder gives "Go" (3 units).
    private static func goButton(width: ItemWidth? = .fixed(60)) -> BarItem {
        BarItem(
            id: "button-go", kind: .button(.openURL(github)), title: "Go", symbol: "globe", width: width)
    }

    /// The replacement for "Go": the same address with the title "GitHub" and a star.
    private static func gitHubButton() -> BarItem {
        BarItem(id: "button-go", kind: .button(.openURL(github)), title: "GitHub", symbol: "star")
    }

    /// Input: "Go" on two groups, once between two other buttons on the function-key group and once after a
    /// button on the media-keys group, replaced by "GitHub" with a star. Expected: both copies read "GitHub"
    /// with the star, and each stays in its own place among the items. Why: an edit reaches every copy of the
    /// id, and a copy keeps its place.
    @Test("an edit changes every copy and keeps each copy's place")
    func editChangesEveryCopy() throws {
        let config = EditFixtures.config(
            functionKeys: [EditFixtures.button("x"), Self.goButton(), EditFixtures.button("y")],
            controls: [EditFixtures.button("z"), Self.goButton()])
        var session = try EditFixtures.session(config, width: 1200)
        let outcome = session.replaceButton("button-go", with: Self.gitHubButton(), width: Self.measure)
        #expect(outcome == .applied)
        let keys = try #require(session.resultingConfig.items(for: PrebuiltGroups.functionKeys.id))
        let media = try #require(session.resultingConfig.items(for: PrebuiltGroups.mediaKeys.id))
        #expect(keys.map(\.id) == ["x", "button-go", "y"])
        #expect(media.map(\.id) == ["z", "button-go"])
        for copy in [keys[1], media[1]] {
            #expect(copy.title == "GitHub")
            #expect(copy.symbol == "star")
        }
    }

    /// Input: "Go" with the width the builder gave it, replaced by "GitHub", which needs 4 units with its
    /// star. Expected: both copies take 82 points. Why: a width the builder set grows with the title, so a
    /// longer title is not cut when the bar has room.
    @Test("a width the builder set grows with the title on every copy")
    func builderWidthIsRefitted() throws {
        let config = EditFixtures.config(
            functionKeys: [EditFixtures.button("x"), Self.goButton()], controls: [Self.goButton()])
        var session = try EditFixtures.session(config, width: 1200)
        let outcome = session.replaceButton("button-go", with: Self.gitHubButton(), width: Self.measure)
        #expect(outcome == .applied)
        let keys = try #require(session.resultingConfig.items(for: PrebuiltGroups.functionKeys.id))
        let media = try #require(session.resultingConfig.items(for: PrebuiltGroups.mediaKeys.id))
        #expect(keys.last?.explicitWidth == .fixed(82))
        #expect(media.first?.explicitWidth == .fixed(82))
    }

    /// Input: "Go" with a width of 100 points that the user set by hand, replaced by "GitHub". Expected: the
    /// copy keeps 100 points. Why: a width the user set is kept when the title changes.
    @Test("a width the user set by hand is kept")
    func handSetWidthIsKept() throws {
        let config = EditFixtures.config(functionKeys: [Self.goButton(width: .fixed(100))])
        var session = try EditFixtures.session(config, width: 1200)
        let outcome = session.replaceButton("button-go", with: Self.gitHubButton(), width: Self.measure)
        #expect(outcome == .applied)
        let keys = try #require(session.resultingConfig.items(for: PrebuiltGroups.functionKeys.id))
        #expect(keys.first?.title == "GitHub")
        #expect(keys.first?.explicitWidth == .fixed(100))
    }

    /// Input: two 60 point buttons on a 308 point bar with the group switch, so both are drawn exactly. "Go"
    /// is then replaced by "GitHub", whose 82 point width would hide the second button. Expected: the title
    /// changes on both copies, but both keep 60 points, and the second button is still drawn. Why: a refit
    /// never hides an item the bar draws now, so the width stays when the new width would.
    @Test("a refit that would hide an item is not made, and the title still changes")
    func refitThatHidesAnItemIsNotMade() throws {
        let config = EditFixtures.config(
            functionKeys: [Self.goButton(), EditFixtures.button("b", width: 60)],
            controls: [Self.goButton(), EditFixtures.button("c", width: 60)])
        var session = try EditFixtures.session(config, width: 308)
        #expect(session.droppedCount == 0, "both buttons are drawn before the edit")
        let outcome = session.replaceButton("button-go", with: Self.gitHubButton(), width: Self.measure)
        #expect(outcome == .applied)
        #expect(session.droppedCount == 0)
        let keys = try #require(session.resultingConfig.items(for: PrebuiltGroups.functionKeys.id))
        #expect(keys.first?.title == "GitHub")
        #expect(keys.first?.explicitWidth == .fixed(60))
    }

    /// Input: "Go" only in Hidden, with the builder's width, replaced by "GitHub". Expected: the Hidden copy
    /// takes the new title and the 82 point width. Why: Hidden holds copies too, and a copy in Hidden has no
    /// bar to hide anything on, so the refit is made.
    @Test("an edit reaches a copy that is only in Hidden")
    func editReachesHiddenCopy() throws {
        let config = EditFixtures.config(functionKeys: [], unused: [Self.goButton()])
        var session = try EditFixtures.session(config, width: 1200)
        let outcome = session.replaceButton("button-go", with: Self.gitHubButton(), width: Self.measure)
        #expect(outcome == .applied)
        let hidden = try #require(session.resultingConfig.unused.first)
        #expect(hidden.title == "GitHub")
        #expect(hidden.explicitWidth == .fixed(82))
    }

    /// Input: a replacement for "button-missing", which the draft does not hold. Expected: refused as an
    /// unknown item, and the session is as it was. Why: an item that is gone (say, a pin or a hand edit
    /// removed it while the sheet was open) is refused with the unknown item note, not written as a new copy.
    @Test("a button that is not in the draft is refused")
    func unknownButtonIsRefused() throws {
        var session = try EditFixtures.session(ConfigDocument.defaults, width: 1200)
        let before = session
        let outcome = session.replaceButton("button-missing", with: Self.gitHubButton(), width: Self.measure)
        #expect(outcome == .refused(.unknownItem))
        #expect(session == before)
    }

    /// Input: a replacement aimed at the built-in F1 through its id. Expected: refused as an unknown item,
    /// and F1 is still the built-in. Why: a built-in is not a user-built copy, so the builder never changes
    /// it through its id.
    @Test("a built-in is never replaced through its id")
    func builtInIsNeverReplaced() throws {
        var session = try EditFixtures.session(ConfigDocument.defaults, width: 1200)
        let before = session
        let outcome = session.replaceButton("f1", with: Self.gitHubButton(), width: Self.measure)
        #expect(outcome == .refused(.unknownItem))
        #expect(session == before)
    }
}
