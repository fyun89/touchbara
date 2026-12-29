import CoreGraphics
import Testing

@testable import TouchbaraCore

@Suite("Bar display: the built-in display of the MacBook")
struct BuiltInDisplayRuleTests {
    /// The built-in panel: 1512 by 982 points, holding the menu bar, with its top-left corner at the origin.
    static let builtIn = ActiveDisplay(
        id: 1, isBuiltIn: true, frame: CGRect(x: 0, y: 0, width: 1512, height: 982), isMirrored: false,
        isMain: true)

    /// An external display of 2560 by 1440 points, to the right of the built-in panel, with no menu bar.
    static let external = ActiveDisplay(
        id: 2, isBuiltIn: false, frame: CGRect(x: 1512, y: 0, width: 2560, height: 1440), isMirrored: false,
        isMain: false)

    @Test("the built-in display alone is the bar's display")
    func builtInAlone() {
        // Input: one active display, the built-in one. Expected: that display, so the bar is drawn on it.
        let displays = [BuiltInDisplayRuleTests.builtIn]
        #expect(BuiltInDisplayRule.barDisplay(in: displays) == BuiltInDisplayRuleTests.builtIn)
    }

    @Test("with an external display also active, the built-in display is still the bar's display")
    func builtInWithExternal() {
        // Input: the built-in display, then an external display. Expected: the built-in display, not the external one.
        let displays = [BuiltInDisplayRuleTests.builtIn, BuiltInDisplayRuleTests.external]
        #expect(BuiltInDisplayRule.barDisplay(in: displays) == BuiltInDisplayRuleTests.builtIn)
    }

    @Test("the built-in display is found when the list gives an external display first")
    func builtInListedAfterExternal() {
        // Input: the external display, then the built-in display. Expected: the built-in display, because the order
        // of the list does not decide the choice.
        let displays = [BuiltInDisplayRuleTests.external, BuiltInDisplayRuleTests.builtIn]
        #expect(BuiltInDisplayRule.barDisplay(in: displays) == BuiltInDisplayRuleTests.builtIn)
    }

    @Test("with only an external display active, as with the lid closed, there is no bar display")
    func externalOnlyGivesNothing() {
        // Input: one external display and no built-in display. Expected: nil, so the bar has no display and is hidden.
        #expect(BuiltInDisplayRule.barDisplay(in: [BuiltInDisplayRuleTests.external]) == nil)
    }

    @Test("the built-in display is the bar's display even when an external display holds the menu bar")
    func builtInNotMenuBarDisplay() {
        // Input: the built-in display with isMain false, and the external display with isMain true. Expected: the
        // built-in display, with isMain still false, so the menu bar's display does not change the choice.
        let builtInNotMain = ActiveDisplay(
            id: 1, isBuiltIn: true, frame: CGRect(x: 1512, y: 0, width: 1512, height: 982), isMirrored: false,
            isMain: false)
        let menuBarExternal = ActiveDisplay(
            id: 2, isBuiltIn: false, frame: CGRect(x: 0, y: 0, width: 2560, height: 1440), isMirrored: false,
            isMain: true)
        #expect(BuiltInDisplayRule.barDisplay(in: [menuBarExternal, builtInNotMain]) == builtInNotMain)
    }

    @Test("a built-in display with a non-zero origin is the bar's display, with its own frame")
    func builtInWithNonZeroOrigin() {
        // Input: the external display at the origin holds the menu bar; the built-in display sits below it, at
        // x 512 and y 1440. Expected: the built-in display with exactly that frame, so the bar is placed on it and
        // not from the origin of the menu bar's display.
        let menuBarExternal = ActiveDisplay(
            id: 2, isBuiltIn: false, frame: CGRect(x: 0, y: 0, width: 2560, height: 1440), isMirrored: false,
            isMain: true)
        let builtInBelow = ActiveDisplay(
            id: 1, isBuiltIn: true, frame: CGRect(x: 512, y: 1440, width: 1512, height: 982),
            isMirrored: false, isMain: false)
        let chosen = BuiltInDisplayRule.barDisplay(in: [menuBarExternal, builtInBelow])
        #expect(chosen?.frame == CGRect(x: 512, y: 1440, width: 1512, height: 982))
    }

    @Test("a mirrored built-in display gives nothing, even with an external display active")
    func mirroredBuiltInGivesNothing() {
        // Input: the built-in display flagged as mirrored, and an external display. Expected: nil, so the bar hides
        // while the built-in display is mirrored to another display.
        let mirroredBuiltIn = ActiveDisplay(
            id: 1, isBuiltIn: true, frame: CGRect(x: 0, y: 0, width: 1512, height: 982), isMirrored: true,
            isMain: true)
        let displays = [mirroredBuiltIn, BuiltInDisplayRuleTests.external]
        #expect(BuiltInDisplayRule.barDisplay(in: displays) == nil)
    }

    @Test("an empty list of active displays gives nothing")
    func noActiveDisplayGivesNothing() {
        // Input: no active display at all. Expected: nil, so the bar has no display and is hidden.
        #expect(BuiltInDisplayRule.barDisplay(in: []) == nil)
    }
}
