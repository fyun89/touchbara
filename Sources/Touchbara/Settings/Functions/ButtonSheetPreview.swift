import AppKit
import TouchbaraCore

/// The preview strip of the button sheet: the bar's own ground with the one button the sheet makes, at the
/// width the builder gives it. The button is built the way the bar builds an item, through `ButtonIcon` and
/// `BarItemLabel`, so the labels setting and the icon show as the bar shows them, and the strip is drawn like the
/// Appearance preview. It is never interactive: no press, no hover and no key reaches it, and VoiceOver hears one image
/// whose name the sheet sets. Main thread only.
final class ButtonSheetPreview: NSView {
    /// The strip the preview shows now, which the next `show` takes out, so no old strip is left in the view.
    private var strip: BarGroundView?

    /// Builds an empty preview of the height of the real bar. It is drawn dark, since the bar is always drawn dark, also
    /// in a light Settings window (as the Appearance preview does).
    init() {
        super.init(frame: .zero)
        wantsLayer = true
        appearance = NSAppearance(named: .darkAqua)
        heightAnchor.constraint(equalToConstant: ConfigDocument.defaultBarHeight).isActive = true
        setAccessibilityElement(true)
        setAccessibilityRole(.image)
    }

    required init?(coder: NSCoder) {
        fatalError("ButtonSheetPreview is created in code only")
    }

    /// Shows `item` as the bar draws it, `width` points wide, in the look `look` describes, with its title as the labels
    /// setting of `look` says, and its picture read from `pictures` as the bar reads it. The item is only drawn, so a
    /// placeholder action in it is never run.
    func show(_ item: BarItem, width: CGFloat, look: Appearance, pictures: ItemPictures) {
        strip?.removeFromSuperview()
        let row = NSView(frame: .zero)
        row.autoresizingMask = [.width, .height]
        row.addSubview(Self.makeButton(for: item, width: width, labelsOn: look.labels, pictures: pictures))
        let mode = GlassMode.resolve(style: look.style, selectorAvailable: true)
        let ground = BarGroundView(appearance: look, mode: mode, content: row)
        ground.translatesAutoresizingMaskIntoConstraints = false
        addSubview(ground)
        NSLayoutConstraint.activate([
            ground.leadingAnchor.constraint(equalTo: leadingAnchor),
            ground.trailingAnchor.constraint(equalTo: trailingAnchor),
            ground.topAnchor.constraint(equalTo: topAnchor),
            ground.bottomAnchor.constraint(equalTo: bottomAnchor)
        ])
        strip = ground
    }

    /// One button of the strip: the title and the icon the labels setting leaves, at `width`, the height of the strip
    /// less the insets above and below, and the place one gap in from the left edge, as the bar places its first item.
    private static func makeButton(
        for item: BarItem, width: CGFloat, labelsOn: Bool, pictures: ItemPictures
    ) -> BarButton {
        let icon = ButtonIcon.resolve(for: item, pictures: pictures)
        let label = BarItemLabel.make(for: item, icon: icon, labelsOn: labelsOn)
        let button = BarButton(title: label.title, symbol: label.image, width: width)
        button.symbolTint = item.drawnSymbolColor(for: icon.choice, enabled: true).map { BarTheme.color($0) }
        button.refusesFirstResponder = true
        let height = max(0, ConfigDocument.defaultBarHeight - 2 * BarTheme.itemInset)
        button.frame = NSRect(x: BarMargins.gap, y: BarTheme.itemInset, width: width, height: height)
        button.autoresizingMask = []
        return button
    }

    /// Never hit: the preview is a picture of the bar, so no click, no hover and no drag reaches it or the button in it.
    override func hitTest(_ point: NSPoint) -> NSView? {
        nil
    }
}
