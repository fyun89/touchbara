import AppKit
import TouchbaraCore

/// Makes the view of one item kind. There is one factory per kind. `factory(for:)` is the only place that maps a kind
/// to its factory.
///
/// To add a kind: add the `ItemKind` case in Core, write a factory that conforms to this protocol, and add the case in
/// `factory(for:)`. The switch below will not compile until the new case is there.
protocol BarItemViewFactory {
    func makeView(for item: BarItem, context: BarItemContext) -> NSView
}

enum BarItemViewFactories {
    static func factory(for kind: ItemKind) -> BarItemViewFactory {
        switch kind {
        case .button:
            return ButtonItemFactory()
        case .toggle:
            return ToggleItemFactory()
        case .slider:
            return SliderItemFactory()
        case .spacer:
            return SpacerItemFactory()
        }
    }
}
