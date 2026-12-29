import AppKit
import TouchbaraCore

/// The accessibility element of one window outline on the mini screen. The map draws all its outlines into one
/// view, and a view names only what it holds, so each outline gets one of these: VoiceOver reads the name,
/// and a press does what a tap on that outline does. The element holds the outline it stands for, the map
/// view it belongs to, held weakly because the map owns the elements, and the report a press gives. It
/// carries the outline's name only, since a window's title is never read. Main thread only: it is built there,
/// and AppKit asks for its frame and its press on that thread.
final class MiniScreenOutlineElement: NSAccessibilityElement {
    /// The outline this element stands for, and the outline a press reports.
    let outline: MiniScreenOutline
    /// The map view the outline is drawn on, held weakly so the map can go first. nil once the map is gone.
    private weak var mapView: NSView?
    /// What a press reports: the map's own handler, given the outline this element stands for.
    private let onPress: (MiniScreenOutline) -> Void

    /// An element for `outline`, drawn on `mapView`, whose press calls `onPress` with that outline.
    init(outline: MiniScreenOutline, mapView: NSView, onPress: @escaping (MiniScreenOutline) -> Void) {
        precondition(Thread.isMainThread, "MiniScreenOutlineElement is built on the main thread only")
        self.outline = outline
        self.mapView = mapView
        self.onPress = onPress
        super.init()
    }

    /// The element is an element in its own right: the map holds no view per outline to be the element.
    override func isAccessibilityElement() -> Bool { true }

    /// A press on an outline brings its window forward, as a tap does, so the outlines are walked as buttons.
    override func accessibilityRole() -> NSAccessibility.Role? { .button }

    /// The name the outline carries, 'Safari window' or 'Safari window 2'. The window's title is never read.
    override func accessibilityLabel() -> String? { outline.name }

    /// The map view, so an outline sits under the map in the accessibility tree, or nil once the map is gone,
    /// which takes the element out of the tree with it.
    override func accessibilityParent() -> Any? { mapView }

    /// Where the outline sits on the screen, which is what the accessibility tree asks in. The frame is the
    /// outline's map rectangle, taken through the map view's flip by `convert(_:to:)` and then to the screen.
    /// With the map in no window there is no screen to place it on: the frame is empty, and the element has
    /// no place to be spoken of.
    override func accessibilityFrame() -> NSRect {
        precondition(Thread.isMainThread, "MiniScreenOutlineElement is read on the main thread only")
        guard let mapView, let window = mapView.window else { return .zero }
        return window.convertToScreen(mapView.convert(outline.frame, to: nil))
    }

    /// Reports the outline when VoiceOver presses the element, which does what a tap on the outline does. The
    /// press is taken, since the element has handled it.
    override func accessibilityPerformPress() -> Bool {
        onPress(outline)
        return true
    }
}
