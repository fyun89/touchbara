import AppKit
import IOSurface

/// Shows the virtual Touch Bar's picture and reports touches in the view's own coordinates. Each frame is an IOSurface
/// that the layer draws stretched to the view.
final class MirrorView: NSView {
    /// Called for a left mouse down, drag or up, with the point in view coordinates and the view's size.
    var onTouch: ((NSEvent.EventType, CGPoint, CGSize) -> Void)?

    init() {
        super.init(frame: .zero)
        wantsLayer = true
        layer?.contentsGravity = .resize
        layer?.backgroundColor = BarTheme.background.cgColor
    }

    required init?(coder: NSCoder) {
        fatalError("MirrorView is created in code only")
    }

    /// Shows one frame from the picture stream.
    func show(_ surface: IOSurfaceRef) {
        layer?.contents = surface
    }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool {
        true
    }

    override func mouseDown(with event: NSEvent) {
        forward(.leftMouseDown, event)
    }

    override func mouseDragged(with event: NSEvent) {
        forward(.leftMouseDragged, event)
    }

    override func mouseUp(with event: NSEvent) {
        forward(.leftMouseUp, event)
    }

    private func forward(_ type: NSEvent.EventType, _ event: NSEvent) {
        let point = convert(event.locationInWindow, from: nil)
        onTouch?(type, point, bounds.size)
    }
}
