import AppKit
import TouchbaraCore

/// A slider for a level setting, with the setting's icon. The slider follows the system value on each refresh. A device
/// that cannot report the setting shows the slider disabled.
struct SliderItemFactory: BarItemViewFactory {
    func makeView(for item: BarItem, context: BarItemContext) -> NSView {
        guard case .slider(let setting) = item.kind else {
            preconditionFailure("SliderItemFactory was given \(item.kind)")
        }
        let icon = SymbolImage.make(named: item.symbol, description: item.title)
        return BarSliderView(
            icon: icon, setting: setting, settings: context.settings, onPress: context.onPress)
    }
}

/// A slider that also tells the bar when a touch starts and when it ends. AppKit's `mouseDown(with:)` tracks the
/// whole drag and only returns once the button is released, so the report before it is the touch down and the one
/// after it is the touch up.
final class BarSlider: NSSlider {
    /// Called with true when a finger or the pointer goes down on the slider, and with false once it is released.
    var onTouch: ((Bool) -> Void)?

    override func mouseDown(with event: NSEvent) {
        onTouch?(true)
        super.mouseDown(with: event)
        onTouch?(false)
    }
}

/// The icon and the slider. A move writes the new level straight away.
final class BarSliderView: NSView, BarRefreshable {
    private let iconView = NSImageView()
    private let slider = BarSlider()
    private let setting: SettingID
    private let settings: SettingsService

    /// Builds the icon and the slider for `setting`. `onPress` is called with `.sliderDown` when a finger or the
    /// pointer goes down on the slider and with `.sliderUp` when it is released.
    init(
        icon: NSImage?, setting: SettingID, settings: SettingsService,
        onPress: @escaping (BarPress) -> Void
    ) {
        self.setting = setting
        self.settings = settings
        super.init(frame: .zero)
        iconView.image = icon
        iconView.contentTintColor = BarTheme.foreground
        slider.onTouch = { touched in onPress(touched ? .sliderDown : .sliderUp) }
        slider.minValue = 0
        slider.maxValue = 1
        slider.isContinuous = true
        slider.target = self
        slider.action = #selector(moved)
        addSubview(iconView)
        addSubview(slider)
        refresh()
    }

    required init?(coder: NSCoder) {
        fatalError("BarSliderView is created in code only")
    }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool {
        true
    }

    override func layout() {
        super.layout()
        let iconSide = BarTheme.symbolPointSize + BarTheme.symbolFrameInset
        let gap = BarTheme.itemSpacing
        iconView.frame = NSRect(x: 0, y: (bounds.height - iconSide) / 2, width: iconSide, height: iconSide)
        slider.frame = NSRect(
            x: iconSide + gap, y: 0, width: max(0, bounds.width - iconSide - gap), height: bounds.height)
    }

    /// Shows the system's current level, or a disabled slider when the device has none. The knob is not moved while the
    /// user drags it, so a refresh cannot pull it back during the drag.
    func refresh() {
        let level = settings.level(setting)
        slider.isEnabled = level != nil
        guard slider.cell?.isHighlighted != true else { return }
        slider.doubleValue = level ?? 0
    }

    @objc private func moved() {
        settings.write(.level(slider.doubleValue), to: setting)
    }
}
