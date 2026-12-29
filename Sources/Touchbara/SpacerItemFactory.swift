import AppKit
import TouchbaraCore

/// A gap with no content. It takes its width from the layout and draws nothing.
struct SpacerItemFactory: BarItemViewFactory {
    func makeView(for item: BarItem, context: BarItemContext) -> NSView {
        guard case .spacer = item.kind else {
            preconditionFailure("SpacerItemFactory was given \(item.kind)")
        }
        return NSView()
    }
}
