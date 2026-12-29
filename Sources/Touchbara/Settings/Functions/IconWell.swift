import AppKit
import TouchbaraCore

/// The images of the button sheet's icon controls: the Icon row's image, which is an app icon or a picture
/// at 16 pt, or the symbol in its colour on a `buttonFill` square, and the discs of the colour row. Main thread only.
enum IconWell {
    /// The side, in points, of the Icon row's image, and of an app icon or a picture in it.
    static let side: CGFloat = 16
    /// The side, in points, of a swatch disc of the colour row.
    static let swatchSide: CGFloat = 18
    /// The point size of a symbol inside its square.
    private static let symbolPointSize: CGFloat = 12
    /// The corner radius of the square under a symbol, in points.
    private static let cornerRadius: CGFloat = 3

    /// The image the Icon row shows for `item`: an app icon or a picture at 16 pt, the symbol in its colour (white when
    /// none is set) on a `buttonFill` square, or nil when the item shows no icon. `pictures` reads the picture files.
    static func image(for item: BarItem, pictures: ItemPictures?) -> NSImage? {
        let icon = ButtonIcon.resolve(for: item, pictures: pictures, side: side)
        switch icon.choice {
        case .image:
            return icon.image
        case .symbol:
            return symbolSquare(named: item.symbol, colour: item.symbolColor)
        case .noIcon:
            return nil
        }
    }

    /// The image of a swatch disc in `colour`, with a check mark in a contrasting colour when `chosen`.
    static func swatchImage(for colour: HexColor, chosen: Bool) -> NSImage {
        let fill = NSColor(hexColor: colour)
        let ink: NSColor = colour.isLight ? .black : .white
        return NSImage(size: NSSize(width: swatchSide, height: swatchSide), flipped: false) { rect in
            fill.setFill()
            NSBezierPath(ovalIn: rect.insetBy(dx: 1, dy: 1)).fill()
            if chosen, let check = NSImage(systemSymbolName: "checkmark", accessibilityDescription: nil) {
                drawTinted(check, with: ink, in: rect.insetBy(dx: 4, dy: 4))
            }
            return true
        }
    }

    /// The symbol `name` in `colour` (white when nil), centred on a `buttonFill` square `side` points wide, or nil when
    /// the system knows no symbol of that name.
    private static func symbolSquare(named name: String?, colour: HexColor?) -> NSImage? {
        guard let name, let glyph = symbolGlyph(named: name, pointSize: symbolPointSize) else { return nil }
        let ink = colour.map { BarTheme.color($0) } ?? BarTheme.foreground
        return NSImage(size: NSSize(width: side, height: side), flipped: false) { rect in
            BarTheme.buttonFill.setFill()
            NSBezierPath(roundedRect: rect, xRadius: cornerRadius, yRadius: cornerRadius).fill()
            drawTinted(glyph, with: ink, in: rect)
            return true
        }
    }

    /// The system symbol `name` at `pointSize`, or nil when the system knows no symbol of that name. The icon popover's
    /// tiles draw their symbols through it too.
    static func symbolGlyph(named name: String, pointSize: CGFloat) -> NSImage? {
        let configuration = NSImage.SymbolConfiguration(pointSize: pointSize, weight: .regular)
        return NSImage(systemSymbolName: name, accessibilityDescription: nil)?.withSymbolConfiguration(
            configuration)
    }

    /// Draws `glyph` in `colour`, centred at its own size inside `rect`.
    private static func drawTinted(_ glyph: NSImage, with colour: NSColor, in rect: NSRect) {
        let size = glyph.size
        let target = NSRect(
            x: rect.midX - size.width / 2, y: rect.midY - size.height / 2, width: size.width,
            height: size.height)
        let inked = NSImage(size: size, flipped: false) { bounds in
            glyph.draw(in: bounds)
            colour.set()
            bounds.fill(using: .sourceAtop)
            return true
        }
        inked.draw(in: target)
    }
}

/// The Icon row's button: a pop-up style button that shows the icon and its chevron, and whose press opens
/// the icon popover instead of a menu. Space and the Up and Down arrows open it, as they open a pop-up.
/// Return and the keypad Enter press Add or OK while it is enabled. Main thread only.
final class IconPopUpButton: NSPopUpButton {
    /// Called when the button is pressed, or when a key that opens the popover is pressed on it.
    var onPress: (() -> Void)?
    /// Called when Return or the keypad Enter is pressed on it while `isConfirmEnabled` answers true.
    var onConfirm: (() -> Void)?
    /// Answers whether the sheet's Add or OK is enabled now. Until the sheet sets it, the answer is no.
    var isConfirmEnabled: () -> Bool = { false }

    /// A press opens the popover; no menu is shown.
    override func mouseDown(with event: NSEvent) {
        onPress?()
    }

    /// Keyboard activation also opens the popover, so the button never shows a menu.
    override func performClick(_ sender: Any?) {
        onPress?()
    }

    /// The row answers its keys by `IconPopoverKeyRule.iconRowAction`: Space and the arrows open the popover, Return and
    /// the keypad Enter press Add or OK while it is enabled and do nothing while it is not, and every other key keeps
    /// its usual meaning. The row presses Add or OK itself, so it does not rely on the window's default button.
    override func keyDown(with event: NSEvent) {
        let action = IconPopoverKeyRule.iconRowAction(
            forKeyCode: event.keyCode, confirmIsEnabled: isConfirmEnabled())
        switch action {
        case .openPopover:
            onPress?()
        case .confirm:
            onConfirm?()
        case .nothing:
            break
        case .usualMeaning:
            super.keyDown(with: event)
        }
    }
}
