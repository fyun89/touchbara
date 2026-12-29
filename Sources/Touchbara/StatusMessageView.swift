import AppKit
import TouchbaraCore

/// A line of text with an optional button. It stands in for the picture when there is no picture: a missing permission,
/// no frames, or a failure.
final class StatusMessageView: NSView {
    /// Called when the button is pressed.
    var onButton: (() -> Void)?
    private let label = NSTextField(labelWithString: "")
    private let button = BarButton(title: "")

    init() {
        super.init(frame: .zero)
        wantsLayer = true
        layer?.backgroundColor = BarTheme.background.cgColor
        label.font = BarTheme.titleFont
        label.textColor = BarTheme.foreground
        label.lineBreakMode = .byTruncatingTail
        label.maximumNumberOfLines = 1
        button.onPress = { [weak self] in self?.onButton?() }
        addSubview(label)
        addSubview(button)
    }

    required init?(coder: NSCoder) {
        fatalError("StatusMessageView is created in code only")
    }

    /// Sets the text and the button's title. A nil title hides the button.
    func show(text: String, buttonTitle: String?) {
        label.stringValue = text
        button.title = buttonTitle ?? ""
        button.isHidden = buttonTitle == nil
        needsLayout = true
    }

    override func layout() {
        super.layout()
        let margin = BarMargins.edgeInset
        let buttonWidth: CGFloat = button.isHidden ? 0 : BarTheme.statusButtonWidth
        button.frame = NSRect(
            x: bounds.width - buttonWidth - margin, y: BarTheme.itemInset,
            width: buttonWidth, height: bounds.height - 2 * BarTheme.itemInset)
        let labelHeight = label.intrinsicContentSize.height
        label.frame = NSRect(
            x: margin, y: (bounds.height - labelHeight) / 2,
            width: max(0, bounds.width - buttonWidth - 2 * margin), height: labelHeight)
    }
}
