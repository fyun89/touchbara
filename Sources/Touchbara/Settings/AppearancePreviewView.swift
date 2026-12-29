import AppKit
import QuartzCore
import TouchbaraCore

/// The measurements of the preview: the height of the view, the height of the strip and the room the strip
/// keeps in the wallpaper. Private to this file, since no other view draws the draft look.
private enum PreviewMeasure {
    /// The height of the preview: 16 pt of wallpaper above the strip, the strip itself and the same room
    /// below it, so the strip has room around it.
    static let height: CGFloat = 72
    /// The height of the strip: the height the real bar has, `ConfigDocument.defaultBarHeight`.
    static let stripHeight: CGFloat = ConfigDocument.defaultBarHeight
    /// The room the strip keeps at the left and at the right of the wallpaper, and above it.
    static let inset: CGFloat = 16
}

/// The preview at the top of the Appearance tab: the draft look of the bar over a sample wallpaper, drawn
/// with the bar's own ground and the bar's own buttons, so a change shows here while the real bar changes
/// only on Apply.
///
/// The strip is the real `BarGroundView`, so the classic colour at its opacity and real Liquid Glass are
/// both drawn as the bar draws them. The sample buttons are built the way `ButtonItemFactory` builds an
/// item, so the labels setting hides their titles exactly where the bar hides them. The preview is never
/// interactive: no press, no hover and no key reaches it, and VoiceOver hears one image, "Bar preview".
/// Main thread only.
final class AppearancePreviewView: NSView {
    /// The strip that shows the draft look. It is rebuilt on every `show`, and the one before it is taken
    /// out, so a draft that changes twice never leaves two strips in the view.
    private var strip: BarGroundView?

    /// The sample wallpaper the strip stands on. It is built once and stays, since only the look of the bar
    /// changes while the draft is edited.
    private let wallpaper = SampleWallpaperView()

    /// Builds the preview: the wallpaper fills it, the view is one image for VoiceOver, and the default look
    /// is shown at once, so the view is never empty before the first `show`.
    init() {
        super.init(frame: .zero)
        wantsLayer = true
        // The bar is always drawn dark (`BarPanel`), so the picture of it is dark too, also in a light Settings window.
        // Otherwise the Liquid Glass strip takes the light material and does not look like the bar.
        appearance = NSAppearance(named: .darkAqua)
        wallpaper.translatesAutoresizingMaskIntoConstraints = false
        addSubview(wallpaper)
        pinWallpaper()
        makeOneImageForVoiceOver()
        show(Appearance.defaults)
    }

    required init?(coder: NSCoder) {
        fatalError("AppearancePreviewView is created in code only")
    }

    /// The size the tab lays the preview at: its width follows the tab, and its height is the strip with the
    /// room kept above and below it.
    override var intrinsicContentSize: NSSize {
        NSSize(width: NSView.noIntrinsicMetric, height: PreviewMeasure.height)
    }

    /// Never hit: the preview is a picture of the bar, so no click, no hover and no drag reaches it or
    /// anything inside it, and the buttons of the sample strip stay untouched by a press in the window.
    override func hitTest(_ point: NSPoint) -> NSView? {
        nil
    }

    /// Shows the bar in `appearance`: its ground, the classic colour at its opacity or real Liquid Glass,
    /// with the sample buttons and their titles as the labels setting says. The look before it is taken out
    /// first, so nothing of the old strip is left in the view or alive.
    func show(_ appearance: Appearance) {
        strip?.removeFromSuperview()
        strip = nil
        let row = SampleBarRow(appearance: appearance)
        // The guard is yes here, while the bar asks `GlassSupport.isAvailable`: the preview sits in the
        // Settings window, which is key while it is used, so real glass is offered.
        let mode = GlassMode.resolve(style: appearance.style, selectorAvailable: true)
        let ground = BarGroundView(appearance: appearance, mode: mode, content: row)
        addSubview(ground)
        row.applyFixedSize()
        pinStrip(ground)
        strip = ground
    }

    /// Pins the wallpaper to the four edges, so it fills the view whatever size the tab gives the preview.
    private func pinWallpaper() {
        NSLayoutConstraint.activate([
            wallpaper.leadingAnchor.constraint(equalTo: leadingAnchor),
            wallpaper.trailingAnchor.constraint(equalTo: trailingAnchor),
            wallpaper.topAnchor.constraint(equalTo: topAnchor),
            wallpaper.bottomAnchor.constraint(equalTo: bottomAnchor)
        ])
    }

    /// Pins the strip: 16 pt in from the left and from the right of the wallpaper, 16 pt from its top, and
    /// the height of the real bar. Its width follows the tab while its height stays the height of the bar.
    private func pinStrip(_ ground: BarGroundView) {
        ground.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            ground.leadingAnchor.constraint(equalTo: leadingAnchor, constant: PreviewMeasure.inset),
            ground.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -PreviewMeasure.inset),
            ground.topAnchor.constraint(equalTo: topAnchor, constant: PreviewMeasure.inset),
            ground.heightAnchor.constraint(equalToConstant: PreviewMeasure.stripHeight)
        ])
    }

    /// Makes the preview one image for VoiceOver: the buttons inside are a picture of the bar and not
    /// controls to read one by one, so they are not named a second time beside the name of the picture.
    private func makeOneImageForVoiceOver() {
        setAccessibilityElement(true)
        setAccessibilityRole(.image)
        setAccessibilityLabel("Bar preview")
        setAccessibilityChildren([])
    }
}

/// The sample wallpaper behind the strip: a diagonal gradient from a deep blue through purple to orange,
/// with a few bright circles over it, so a glass ground has colours to bend and a classic ground has
/// something colourful behind it. It is drawn by layers alone, so no image file and no screenshot
/// ships. Main thread only.
private final class SampleWallpaperView: NSView {
    /// The gradient under the circles. It fills the view, and its frame is set whenever the view is re-laid.
    private let gradient = CAGradientLayer()

    /// The circles over the gradient, each with the place, the size and the colour it is drawn with.
    private let spots: [WallpaperSpot]

    /// The three colours of the gradient, in order: a deep blue, a purple between the two ends and an orange
    /// at the far end. They are fixed sRGB values, so the wallpaper looks the same in a light and in a dark
    /// Settings window, and the glass has warm and cool colours to bend.
    private static let gradientColours: [NSColor] = [
        NSColor(srgbRed: 0.04, green: 0.09, blue: 0.32, alpha: 1),
        NSColor(srgbRed: 0.42, green: 0.13, blue: 0.5, alpha: 1),
        NSColor(srgbRed: 0.96, green: 0.5, blue: 0.1, alpha: 1)
    ]

    /// Builds the wallpaper: a layer backed view with the gradient and the circles added as its sublayers,
    /// so the whole of it is drawn by layers and needs no image.
    init() {
        spots = SampleWallpaperView.makeSpots()
        super.init(frame: .zero)
        wantsLayer = true
        gradient.colors = SampleWallpaperView.gradientColours.map { $0.cgColor }
        gradient.startPoint = CGPoint(x: 0, y: 0)
        gradient.endPoint = CGPoint(x: 1, y: 1)
        if let layer {
            layer.addSublayer(gradient)
            for spot in spots {
                layer.addSublayer(spot.layer)
            }
        }
    }

    required init?(coder: NSCoder) {
        fatalError("SampleWallpaperView is created in code only")
    }

    /// Re-lays the layers for the current bounds: the gradient fills the view and every circle takes its
    /// place from its own fractions, so the circles stay circles at any size of the view.
    private func relayoutLayers() {
        gradient.frame = bounds
        for spot in spots {
            spot.place(in: bounds)
        }
    }

    /// Re-lays the layers in the layout cycle.
    override func layout() {
        super.layout()
        relayoutLayers()
    }

    /// Re-lays the layers on a resize as well. A frame change from a mask on the superview does not always
    /// put the view in the layout cycle, and a wallpaper that kept the circles of its old size would show a
    /// band of flat colour where the gradient used to be.
    override func setFrameSize(_ newSize: NSSize) {
        super.setFrameSize(newSize)
        relayoutLayers()
    }

    /// The circles of the wallpaper: six bright spots of different sizes and places, each given as fractions
    /// of the bounds, so the glass bends six shapes of light and the strip reads as glass over a wallpaper.
    private static func makeSpots() -> [WallpaperSpot] {
        [
            WallpaperSpot(
                centre: CGPoint(x: 0.12, y: 0.72), sizeFraction: 0.6,
                colour: NSColor(srgbRed: 1, green: 0.84, blue: 0.3, alpha: 1)),
            WallpaperSpot(
                centre: CGPoint(x: 0.32, y: 0.28), sizeFraction: 0.45,
                colour: NSColor(srgbRed: 0.99, green: 0.35, blue: 0.5, alpha: 1)),
            WallpaperSpot(
                centre: CGPoint(x: 0.52, y: 0.7), sizeFraction: 0.7,
                colour: NSColor(srgbRed: 0.3, green: 0.85, blue: 0.95, alpha: 1)),
            WallpaperSpot(
                centre: CGPoint(x: 0.7, y: 0.3), sizeFraction: 0.5,
                colour: NSColor(srgbRed: 0.35, green: 0.9, blue: 0.5, alpha: 1)),
            WallpaperSpot(
                centre: CGPoint(x: 0.86, y: 0.68), sizeFraction: 0.42,
                colour: NSColor(srgbRed: 0.98, green: 0.98, blue: 1, alpha: 1)),
            WallpaperSpot(
                centre: CGPoint(x: 0.97, y: 0.24), sizeFraction: 0.34,
                colour: NSColor(srgbRed: 1, green: 0.45, blue: 0.25, alpha: 1))
        ]
    }
}

/// One circle of the sample wallpaper: where it sits and how wide it is, both as fractions of the bounds of
/// the wallpaper, and the solid colour it is filled with.
private struct WallpaperSpot {
    /// The centre of the circle, as fractions of the width and the height of the bounds.
    let centre: CGPoint
    /// The diameter of the circle, as a fraction of the shorter side of the bounds, so the circle stays a
    /// circle whatever shape the bounds have.
    let sizeFraction: CGFloat
    /// The layer that draws the circle: a square layer with its corner radius at half its size.
    let layer: CALayer

    /// Builds one circle: the fractions it is drawn with, and a layer filled with its colour.
    init(centre: CGPoint, sizeFraction: CGFloat, colour: NSColor) {
        self.centre = centre
        self.sizeFraction = sizeFraction
        layer = CALayer()
        layer.backgroundColor = colour.cgColor
    }

    /// Puts the circle at its place in `bounds`: the frame from its own fractions, and the corner radius at
    /// half the size, which makes the square layer an ellipse.
    func place(in bounds: CGRect) {
        let diameter = sizeFraction * min(bounds.width, bounds.height)
        let frame = CGRect(
            x: bounds.width * centre.x - diameter / 2, y: bounds.height * centre.y - diameter / 2,
            width: diameter, height: diameter)
        layer.frame = frame
        layer.cornerRadius = min(frame.width, frame.height) / 2
    }
}

/// One button of the sample strip: the view the bar builds for it, and the width it is laid out at, which is
/// the width the item asks for.
private struct SampleButton {
    /// The button. It is never disabled, since a disabled button would be dimmed, and it refuses the first
    /// responder, so no key focus lands on it.
    let view: BarButton
    /// The width of the button in points, from the width of the item it stands for.
    let width: CGFloat
}

/// The content of the strip: the six sample buttons and the group switch like button after them, laid out
/// left to right the way the bar's own layout lays items out, 6 pt apart (`BarMargins.gap`) and 4 pt above
/// and below (`BarTheme.itemInset`). It is never interactive: `hitTest` answers nil, so no press or hover
/// reaches a button, and every button refuses the first responder. Main thread only.
private final class SampleBarRow: NSView {
    /// The buttons of the row, in the order they sit from the left.
    private let buttons: [SampleButton]

    /// The kind every sample has: a press button on the Escape key code 53. No press can reach the preview,
    /// so the action is never run, and the key code only makes every sample the kind the bar gives the width
    /// of a plain button, `ItemDefaults.buttonWidth`.
    private static let sampleKind = ItemKind.button(.keystroke(keyCode: 53, modifiers: []))

    /// The six samples of the strip, in order: Esc without a symbol, then five keys each with a symbol,
    /// so the labels off case hides five titles and keeps one.
    private static let sampleItems: [BarItem] = [
        BarItem(id: "esc", kind: sampleKind, title: "Esc"),
        BarItem(id: "f1", kind: sampleKind, title: "Brightness", symbol: "sun.min"),
        BarItem(id: "f2", kind: sampleKind, title: "Volume", symbol: "speaker.wave.2"),
        BarItem(id: "f3", kind: sampleKind, title: "Mission Control", symbol: "rectangle.3.group"),
        BarItem(id: "f4", kind: sampleKind, title: "Launchpad", symbol: "square.grid.3x3"),
        BarItem(id: "f5", kind: sampleKind, title: "Mute", symbol: "speaker.slash")
    ]

    /// Builds the row for `appearance`: every sample is built the way the bar builds an item, with the
    /// titles as the labels setting says, and the group switch like button comes after them.
    init(appearance: Appearance) {
        buttons = SampleBarRow.makeButtons(appearance: appearance)
        super.init(frame: .zero)
        for button in buttons {
            addSubview(button.view)
        }
        placeButtons()
    }

    required init?(coder: NSCoder) {
        fatalError("SampleBarRow is created in code only")
    }

    /// Never hit: the row is a picture of the bar, so no press, no hover and no key reaches a button of it.
    override func hitTest(_ point: NSPoint) -> NSView? {
        nil
    }

    /// Keeps the row at the size its content needs. The ground asks its content to fill the strip, and the
    /// row keeps its own size instead, so a strip wider than the row shows the ground alone at its right and
    /// the row sits at its left. The ground has sized the row already, which is why this comes after it.
    func applyFixedSize() {
        autoresizingMask = []
        frame = NSRect(origin: .zero, size: fixedSize)
    }

    /// The buttons at their places for the strip: from the left edge, one after another with the gap
    /// between them, and 4 pt above and below them. The ground may stretch the row to the width of the
    /// strip, and the buttons stay at the left either way, so the rest of the strip is ground alone.
    override func layout() {
        super.layout()
        placeButtons()
    }

    /// The size the content of the row needs: the widths of the buttons, the gaps between them, and the
    /// height of the strip, which is the two insets around the buttons.
    private var fixedSize: NSSize {
        NSSize(width: contentWidth, height: PreviewMeasure.stripHeight)
    }

    /// The width the row needs: the widths of its buttons and the gaps between them.
    private var contentWidth: CGFloat {
        let widths = buttons.map(\.width).reduce(0, +)
        return widths + BarMargins.gap * CGFloat(max(0, buttons.count - 1))
    }

    /// Puts every button at its frame: its width from the item it stands for, its height the height of the
    /// strip less the insets above and below, and its place one gap after the button before it.
    private func placeButtons() {
        var x: CGFloat = 0
        let height = max(0, PreviewMeasure.stripHeight - 2 * BarTheme.itemInset)
        for button in buttons {
            button.view.frame = NSRect(x: x, y: BarTheme.itemInset, width: button.width, height: height)
            x += button.width + BarMargins.gap
        }
    }

    /// The buttons of the row: the six samples in order, then the group switch like button.
    private static func makeButtons(appearance: Appearance) -> [SampleButton] {
        let made = sampleItems.map { makeSampleButton(for: $0, labelsOn: appearance.labels) }
        return made + [makeSwitchButton(labelsOn: appearance.labels)]
    }

    /// One sample button, built as the bar builds an item: the words of `BarItemLabel` with the labels on or
    /// off as `labelsOn` says, at the width the item asks for, which is `ItemDefaults.buttonWidth` (60 pt)
    /// for a button with no width of its own. The width is read from the item, since that constant is
    /// internal to Core.
    private static func makeSampleButton(for item: BarItem, labelsOn: Bool) -> SampleButton {
        // The sample items hold no picture file, so the preview reads none: its icon is the symbol or nothing.
        let icon = ButtonIcon.resolve(for: item, pictures: nil)
        let label = BarItemLabel.make(for: item, icon: icon, labelsOn: labelsOn)
        let width = item.width.preferred
        let button = BarButton(title: label.title, symbol: label.image, width: width)
        button.symbolTint = item.drawnSymbolColor(for: icon.choice, enabled: true).map { BarTheme.color($0) }
        button.refusesFirstResponder = true
        return SampleButton(view: button, width: width)
    }

    /// The group switch like button at the end of the row, built as `ButtonItemFactory.makeSwitchView`
    /// builds the bar's own switch: `ItemDefaults.groupSwitchWidth`, 148 pt, the width the layout reserves
    /// for a switch, its symbol never dropped for lack of room, and its icon and its name as one unit
    /// centred in the button. With the labels off its name is not drawn while its symbol is known, as the
    /// bar's own switch does (`AppearanceRules.showsTitle`), so the icon alone shows.
    private static func makeSwitchButton(labelsOn: Bool) -> SampleButton {
        let symbol = SymbolImage.make(named: "keyboard", description: "Touch Bar")
        let title =
            AppearanceRules.showsTitle(symbolKnown: symbol != nil, labelsOn: labelsOn) ? "Touch Bar" : ""
        let button = BarButton(
            title: title, symbol: symbol, width: ItemDefaults.groupSwitchWidth, keepsSymbol: true,
            centresUnit: true)
        button.refusesFirstResponder = true
        return SampleButton(view: button, width: ItemDefaults.groupSwitchWidth)
    }
}
