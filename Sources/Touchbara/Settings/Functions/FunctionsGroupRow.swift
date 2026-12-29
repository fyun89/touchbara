import AppKit
import TouchbaraCore

/// One row of the group list: the group's icon in a 16 pt slot, which a click turns into the group's icon popover,
/// and the group's name, a label that a rename turns into an editable field in place (`GroupNameEditor`). The row
/// holds no rule: the list decides what a click and an edit mean.
final class FunctionsGroupRow: NSView {
    /// The side of the icon slot, in points, so the icon is a 16 pt symbol.
    static let iconSide: CGFloat = 16

    /// The gap between the icon and the name, in points.
    private static let iconGap: CGFloat = 6

    /// The room the row keeps at its leading and at its trailing edge, in points.
    private static let rowPadding: CGFloat = 6

    /// The size of the group's name.
    private static let nameFont = NSFont.systemFont(ofSize: 13)

    /// The icon of the group. A click on it opens the group's icon popover.
    let iconButton = NSButton()

    /// The name of the group: a label until a rename opens it as a field.
    let nameField: NSTextField

    /// Builds the row of `group` with `icon` in its slot, which stays empty when `icon` is nil. A click on the
    /// icon sends `iconAction` to `target`.
    init(group: BarGroup, icon: NSImage?, target: AnyObject, iconAction: Selector) {
        nameField = NSTextField(labelWithString: group.name)
        super.init(frame: .zero)
        prepareIcon(icon, group: group, target: target, action: iconAction)
        prepareName(group)
        buildLayout(groupName: group.name)
    }

    /// The row is created in code only.
    required init?(coder: NSCoder) {
        fatalError("FunctionsGroupRow is created in code only")
    }

    /// Gives the icon button its image, its target and action, its tooltip and its accessible label.
    private func prepareIcon(_ icon: NSImage?, group: BarGroup, target: AnyObject, action: Selector) {
        iconButton.image = icon
        iconButton.refusesFirstResponder = true
        iconButton.isBordered = false
        iconButton.imagePosition = .imageOnly
        iconButton.contentTintColor = .labelColor
        iconButton.target = target
        iconButton.action = action
        iconButton.toolTip = "Change Icon"
        iconButton.setAccessibilityLabel("Change icon of \(group.name)")
    }

    /// Gives the name its font, its single line, and the whole name as its tooltip and accessible label, since
    /// the column may cut it short.
    private func prepareName(_ group: BarGroup) {
        nameField.font = Self.nameFont
        nameField.maximumNumberOfLines = 1
        nameField.lineBreakMode = .byTruncatingTail
        nameField.toolTip = group.name
        nameField.setAccessibilityLabel(group.name)
    }

    /// Lays the icon slot and the name out in one row, and names the row for VoiceOver.
    private func buildLayout(groupName: String) {
        setAccessibilityLabel(groupName)
        for sub in [iconButton, nameField] as [NSView] {
            sub.translatesAutoresizingMaskIntoConstraints = false
            addSubview(sub)
        }
        NSLayoutConstraint.activate([
            iconButton.leadingAnchor.constraint(equalTo: leadingAnchor, constant: Self.rowPadding),
            iconButton.centerYAnchor.constraint(equalTo: centerYAnchor),
            iconButton.widthAnchor.constraint(equalToConstant: Self.iconSide),
            iconButton.heightAnchor.constraint(equalToConstant: Self.iconSide),
            nameField.leadingAnchor.constraint(equalTo: iconButton.trailingAnchor, constant: Self.iconGap),
            nameField.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -Self.rowPadding),
            nameField.centerYAnchor.constraint(equalTo: centerYAnchor)
        ])
    }
}
