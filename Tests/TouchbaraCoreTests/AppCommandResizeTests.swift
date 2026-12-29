import Testing

@testable import TouchbaraCore

/// The Herdr Split Right button as a group holds it: the kind of its preset, under its preset id, with the width given.
/// Its preset is 5 units, which is 104 points. A nil width is Auto.
private func splitRight(width: ItemWidth? = nil) -> BarItem {
    BarItem(
        id: "app.herdr.split-right", kind: .button(.appCommand(button: "app.herdr.split-right")), width: width
    )
}

@Suite("A resize of an app command button: every button takes the width the config sets")
struct AppCommandResizeTests {
    @Test(
        "a resize of an app command button to Auto is applied, and the button takes the base width of its kind"
    )
    func resizeToAutoIsApplied() throws {
        // Input: a function-key group that holds Split Right at 4 units (82 points), and a resize of it to Auto (nil).
        // Expected: applied, the button holds no explicit width, and the bar's copy of it is as wide as a button of its
        // kind. Why: Auto means the base width of the kind for every button, Split Right included.
        let held = splitRight(width: .fixed(WidthUnits.width(units: 4)))
        var session = try EditFixtures.session(
            EditFixtures.config(functionKeys: EditFixtures.twoButtonLayer() + [held]), width: 1200)
        #expect(session.resize("app.herdr.split-right", units: nil) == .applied)
        let resized = try #require(session.items.first { $0.id == "app.herdr.split-right" })
        #expect(resized.explicitWidth == nil)
        #expect(AppCommandPresentation.resolved(resized).width == resized.kind.defaultWidth)
    }

    @Test("a resize of an app command button that would hide an item is refused as barFull")
    func resizeThatHidesAnItemIsBarFull() throws {
        // Input: a 374 point bar that holds buttons a and b at 60 points and Split Right at 3 units (60 points). Those
        // three, the 148 point group switch and their 6 point gaps fill its room of 346 points exactly. Then a resize
        // of Split Right to 4 units (82 points). Expected: refused with barFull, and the items are as they were. Why:
        // the fit check counts the width the bar draws, and the wider button would push the last item off the bar.
        let items = [
            EditFixtures.button("a", width: 60), EditFixtures.button("b", width: 60),
            splitRight(width: .fixed(WidthUnits.width(units: 3)))
        ]
        var session = try EditFixtures.session(EditFixtures.config(functionKeys: items), width: 374)
        let before = session.items
        #expect(session.resize("app.herdr.split-right", units: 4) == .refused(.barFull))
        #expect(session.items == before)
    }

    @Test("the Settings width control of an app command button shows the units that a resize wrote")
    func widthControlShowsWrittenUnits() throws {
        // Input: a 1200 point bar that holds Split Right at 3 units, and a resize of it to 6 units (126 points).
        // Expected: applied, and the width control of Split Right reads 6 units with Auto enabled. Why: the Settings
        // stepper reads the draft, so a resized app button must show the width the draft now holds.
        let held = splitRight(width: .fixed(WidthUnits.width(units: 3)))
        var session = try EditFixtures.session(
            EditFixtures.config(functionKeys: EditFixtures.twoButtonLayer() + [held]), width: 1200)
        #expect(session.resize("app.herdr.split-right", units: 6) == .applied)
        let control = try #require(WidthControl(session: session, id: "app.herdr.split-right"))
        #expect(control.units == 6)
        #expect(control.isAutoEnabled)
    }

    @Test("a placed app command with no width of its own stays Auto in the bar's copy")
    func autoStaysAutoInTheBarsCopy() {
        // Input: a placed Split Right with no explicit width. Expected: the bar's copy has no explicit width, so it is
        // as wide as a button of its kind. Why: the bar draws the width the config sets, and Auto sets none.
        let auto = splitRight()
        let drawn = AppCommandPresentation.resolved(auto)
        #expect(drawn.explicitWidth == nil)
        #expect(drawn.width == auto.kind.defaultWidth)
    }

    @Test("a button placed at its preset width and never resized keeps that width in the bar's copy")
    func presetWidthPlacementKeepsItsWidth() throws {
        // Input: a Split Right placed with the width of its preset, as a default placement holds it. Expected: the
        // bar's copy keeps the preset width, 104 points. Why: a button that was never resized draws the width it was
        // placed at, which is its preset width.
        let preset = try #require(AppPresets.button(id: "app.herdr.split-right"))
        let placed = splitRight(width: preset.item.explicitWidth)
        #expect(AppCommandPresentation.resolved(placed).explicitWidth == preset.item.explicitWidth)
        #expect(AppCommandPresentation.resolved(placed).explicitWidth == .fixed(WidthUnits.width(units: 5)))
    }
}
