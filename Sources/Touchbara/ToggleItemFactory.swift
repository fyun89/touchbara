import AppKit
import TouchbaraCore

/// An on and off control for a flag setting. Its look follows the system value on every refresh, and a press writes the
/// opposite value. When the device cannot report the setting, the control is shown disabled.
struct ToggleItemFactory: BarItemViewFactory {
    func makeView(for item: BarItem, context: BarItemContext) -> NSView {
        guard case .toggle(let setting) = item.kind else {
            preconditionFailure("ToggleItemFactory was given \(item.kind)")
        }
        let button = makeButton(for: item, context: context)
        let settings = context.settings
        button.onRefresh = { [weak button] in
            let current = settings.flag(setting)
            button?.isEnabled = current != nil
            button?.setOn(current ?? false)
        }
        let onPress = context.onPress
        button.onPress = { [weak button] in
            defer { onPress(.counted) }
            guard let current = settings.flag(setting) else { return }
            settings.write(.flag(!current), to: setting)
            button?.refresh()
        }
        button.refresh()
        return button
    }

    /// The button of `item`, with its icon and title as the labels rule shows them. A title the labels setting hides
    /// stays as the button's name for VoiceOver and its hover text. The hover text is BarItemLabel's tooltip:
    /// the hidden title, else the full title when the bar cuts the title short.
    private func makeButton(for item: BarItem, context: BarItemContext) -> BarButton {
        let icon = ButtonIcon.resolve(for: item, pictures: context.pictures)
        let label = BarItemLabel.make(for: item, icon: icon, labelsOn: context.labelsOn)
        let button = BarButton(title: label.title, symbol: label.image, width: item.width.preferred)
        if let name = BarItemLabel.accessibleName(
            for: item, icon: icon, labelsOn: context.labelsOn, help: nil)
        {
            button.setAccessibilityLabel(name)
        }
        button.tooltip = BarItemLabel.tooltip(
            for: item, icon: icon, labelsOn: context.labelsOn, missingMessage: nil, help: nil,
            isTruncated: button.isTitleTruncated)
        return button
    }
}
