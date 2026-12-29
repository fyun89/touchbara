import AppKit
import Testing

@testable import TouchbaraSystem

@MainActor
@Suite("Keyboard focus under an edit overlay")
struct EditFocusGuardTests {
    @Test("every control under the guarded view refuses focus, however deep it sits")
    func refusesFocusInTheWholeSubtree() {
        // Input: a button directly under the guarded view, and a slider two levels down. Expected: both refuse focus,
        // so the Tab key skips them and a click cannot focus them.
        let container = NSView()
        let button = NSButton(title: "Play", target: nil, action: nil)
        let group = NSView()
        let slider = NSSlider()
        container.addSubview(button)
        container.addSubview(group)
        group.addSubview(slider)
        EditFocusGuard.refuseFocus(in: container)
        #expect(button.refusesFirstResponder)
        #expect(slider.refusesFirstResponder)
    }

    @Test("a control beside the guarded view, under the same parent, keeps its focus")
    func leavesControlsOutsideAlone() {
        // Input: a guarded container and a button that is its sibling under one parent. Expected: the guarded button
        // refuses focus, and the sibling still takes it, so the popup's own controls stay usable.
        let parent = NSView()
        let container = NSView()
        let guarded = NSButton(title: "Inside", target: nil, action: nil)
        let sibling = NSButton(title: "Outside", target: nil, action: nil)
        parent.addSubview(container)
        parent.addSubview(sibling)
        container.addSubview(guarded)
        EditFocusGuard.refuseFocus(in: container)
        #expect(guarded.refusesFirstResponder)
        #expect(!sibling.refusesFirstResponder)
    }
}
