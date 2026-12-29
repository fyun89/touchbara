import CoreGraphics
import Testing

@testable import TouchbaraCore

/// The session of the function-key group at `width`, made with the pin width `pinWidth`, or with none when `pinWidth`
/// is nil. The test fails, and does not crash, when the session cannot be made.
private func functionKeySession(width: CGFloat, pinWidth: CGFloat?) throws -> EditSession {
    let session = EditSession(
        config: ConfigDocument.defaults, layer: PrebuiltGroups.functionKeys.id, barWidth: width,
        pinWidth: pinWidth)
    return try #require(session, "the defaults have the function-key group")
}

/// The Functions tab marks the rows the bar drops at the session's own width, and the bar counts the pin button
/// wherever it draws the group switch. A mark that left the pin out would show a row as drawn when the bar drops it
/// (review F2 of the Functions lane).
@Suite("The Functions list marks the rows the bar drops with the pin counted")
struct FunctionsListModelPinTests {
    /// Input: the default function-key group, 13 buttons, in a 1034 point bar with two groups, once with no pin
    /// width and once with `ItemDefaults.pinWidth`. Expected: no displayed row is dimmed without the pin; with the
    /// pin the last button, "f12", is dimmed and says "Not shown: bar full", and the pinned group switch row is
    /// still last.
    /// Arithmetic: the room is 1034 - 28 = 1006 points. Each button takes 60 + 6 = 66 points and the switch takes
    /// 148, so the row is 13 x 66 + 148 = 1006 and fills the room exactly. The pin takes 38 + 6 = 44 points, so the
    /// row needs 1050 and the layout drops one button of 66 points, which leaves 984.
    /// Why: the marks must follow the pin, or a dropped row is drawn as if the bar showed it.
    @Test("with the pin counted the last button is marked as not shown, and without it no row is")
    func pinTakesTheLastButtonsRoom() throws {
        let width: CGFloat = 1034
        let plain = FunctionsListModel(session: try functionKeySession(width: width, pinWidth: nil))
        let pinned = FunctionsListModel(
            session: try functionKeySession(width: width, pinWidth: ItemDefaults.pinWidth))
        #expect(plain.displayed.filter(\.isDimmed).isEmpty, "without a pin the row fits exactly")
        #expect(
            pinned.displayed.filter(\.isDimmed).map(\.id) == ["f12"], "the pin pushes the last button out")
        #expect(pinned.displayed.first { $0.isDimmed }?.detail == "Not shown: bar full")
        #expect(pinned.displayed.last?.isPinned == true, "the pinned group switch row stays last")
    }
}
