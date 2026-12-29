import AppKit

/// The search box of the Hidden list: it reports every change of its text, Return and Down arrow, and
/// when editing starts and ends. The tab uses the editing signal to take the Save button's Return key away while the
/// box is edited, so Return places the selected match and never saves. Main thread only.
final class FunctionsSearchField: NSSearchField {
    /// Called with the whole text each time it changes, which includes the clear button and Escape.
    var onTextChange: ((String) -> Void)?
    /// Called when Return is pressed in the box. The tab places the selected match; the box never saves.
    var onReturn: (() -> Void)?
    /// Called when Down arrow is pressed in the box, which moves the keyboard focus into the list.
    var onDownArrow: (() -> Void)?
    /// Called with true when editing starts and with false when it ends.
    var onEditingChange: ((Bool) -> Void)?

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        sendsSearchStringImmediately = true
        target = self
        action = #selector(textChanged)
        delegate = self
    }

    required init?(coder: NSCoder) {
        fatalError("FunctionsSearchField is created in code only")
    }

    /// The text changed: every keystroke, the clear button and Escape all come here.
    @objc private func textChanged() {
        onTextChange?(stringValue)
    }
}

extension FunctionsSearchField: NSSearchFieldDelegate {
    /// Return and Down arrow are taken here, so they do what the list does and nothing else. Every other command is
    /// left to the field.
    func control(_ control: NSControl, textView: NSTextView, doCommandBy commandSelector: Selector) -> Bool {
        switch commandSelector {
        case #selector(insertNewline(_:)):
            onReturn?()
            return true
        case #selector(moveDown(_:)):
            onDownArrow?()
            return true
        default:
            return false
        }
    }

    /// Editing started: the tab takes the Save button's Return key away until editing ends.
    func controlTextDidBeginEditing(_ notification: Notification) {
        onEditingChange?(true)
    }

    /// Editing ended: the tab gives the Save button its Return key back.
    func controlTextDidEndEditing(_ notification: Notification) {
        onEditingChange?(false)
    }
}
