import Foundation
import TouchbaraCore

extension FunctionsDraft {
    /// Shows the app button `id` on the shown group after the item `selected`, or at the end of the items when
    /// `selected` is not one of them. The button is the reference its preset names, so Save writes the reference and
    /// no keystroke. Returns the id of the button shown, or nil when the draft refuses it, so that the tab can select
    /// the row of that button.
    public func showAppCommand(id: String, after selected: String?) -> String? {
        guard let items = session?.items else { return nil }
        let selectedIndex = items.firstIndex { $0.id == selected }
        return showAppCommand(id: id, at: selectedIndex.map { $0 + 1 } ?? items.count)
    }

    /// Shows the app button `id` at place `index` among the items of the shown group, as a drop at a place does.
    /// The button is the reference its preset names, so Save writes the reference and no keystroke. An id that is
    /// no row of the command table is refused with the unknown item note. An id the draft already holds is refused
    /// without a note, since the Hidden list offers no button the draft holds, so no second copy is asked for. A bar
    /// with no room refuses the button with the bar-full note. Returns the id of the button shown, or nil when the
    /// draft refuses it.
    public func showAppCommand(id: String, at index: Int) -> String? {
        guard AppCommandTable.rows.contains(where: { $0.buttonID == id }),
            let preset = AppPresets.button(id: id)
        else {
            _ = refuse(.unknownItem)
            return nil
        }
        guard let current = session, current.freeButtonID(base: id) == id else { return nil }
        let button = BarItem(
            id: id, kind: .button(.appCommand(button: id)), title: preset.item.title,
            symbol: preset.item.symbol, width: preset.item.explicitWidth)
        let applied = apply { $0.insert(button, at: index) }
        return applied ? id : nil
    }
}
