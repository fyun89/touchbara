import AppKit

/// Draws `content` at the bar's scale. This view's size is the size on the screen, and the content lays out at its
/// design size, the size the bar's layout works in. The content's frame takes this view's size and its bounds take
/// the design size, so the content is drawn smaller in the same proportion on both axes.
///
/// `layout()` sets the content's frame first and its bounds after, since a frame change moves the bounds with it. The
/// content has no autoresizing mask: the ground resizes this view, and this view sets the content. Main thread only.
final class BarScaleView: NSView {
    /// The view that lays out at the design size: the bar's layer.
    private let content: NSView
    /// The size the content lays out at, in design points.
    private let designSize: CGSize

    /// Hosts `content`, which lays out at `designSize`. The content is sized when this view is laid out.
    init(content: NSView, designSize: CGSize) {
        self.content = content
        self.designSize = designSize
        super.init(frame: .zero)
        content.autoresizingMask = []
        addSubview(content)
    }

    required init?(coder: NSCoder) {
        fatalError("BarScaleView is created in code only")
    }

    /// A new size asks for a layout, so the content follows it at the next layout pass.
    override func setFrameSize(_ newSize: NSSize) {
        super.setFrameSize(newSize)
        needsLayout = true
    }

    /// The content's frame is this view's size, then its bounds are the design size. A change of bounds does not
    /// redraw the content by itself, so the content is asked to draw again.
    override func layout() {
        super.layout()
        content.frame = NSRect(origin: .zero, size: bounds.size)
        content.bounds = NSRect(origin: .zero, size: designSize)
        content.needsDisplay = true
    }
}
