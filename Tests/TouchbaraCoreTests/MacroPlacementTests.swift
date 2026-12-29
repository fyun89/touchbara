import Testing

@testable import TouchbaraCore

/// Where a macro button is listed. A Type Text or a Run Steps button sits under Custom with the other actions that are
/// not keys, apps or media, since the heading follows what an entry does.
@Suite("Where macro buttons are listed")
struct MacroPlacementTests {
    /// Input: a Type Text button and a Run Steps button, each built by the builder. Expected: both are listed under
    /// Custom. Why: a macro does things that no key or app button does, so it belongs with the other custom actions.
    /// This test is green as soon as it is written: the placement arm was added with the macro actions, and it is kept
    /// here so a later change to the headings cannot move macros without a failing test.
    @Test("Type Text and Run Steps buttons are listed under Custom")
    func macrosAreCustom() {
        let typed = BarItem(id: "approve", kind: .button(.typeText("Approve")), title: "Approve")
        let steps = BarItem(id: "run", kind: .button(.steps([.wait(milliseconds: 300)])), title: "Run")
        #expect(HiddenSection.of(typed) == .custom)
        #expect(HiddenSection.of(steps) == .custom)
    }
}
