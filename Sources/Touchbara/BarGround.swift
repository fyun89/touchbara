import AppKit
import Foundation
import TouchbaraCore

/// Whether this system can show real Liquid Glass in the bar, and the look the bar draws for one appearance.
/// The guard is the only thing read from the system here; the choice itself is Core's `GlassMode.resolve`, so
/// the app never decides the same question twice. Main thread only.
enum GlassSupport {
    /// The private `NSWindow` query the bar's panel answers with yes, so that an `NSGlassEffectView` bends what
    /// is behind it while the panel is never key. A macOS update may drop it, so it is checked before
    /// glass is ever offered.
    static let selectorName = "_hasActiveAppearanceIgnoringKeyFocus"

    /// True while `NSWindow` answers `selectorName`, which is what makes the glass of this app bend like the
    /// glass of an app whose window is active.
    static var isAvailable: Bool {
        NSWindow.instancesRespond(to: Selector(selectorName))
    }

    /// The look the bar draws for `appearance`: Core's answer for its style, given this system's guard.
    ///
    /// A classic bar is the classic bar whatever the guard says, since the selector is about glass. A glass bar
    /// on a system without the selector logs one line of this launch and draws the flat tinted fill instead.
    static func mode(for appearance: Appearance) -> GlassMode {
        let available = isAvailable
        if appearance.style == .glass, !available {
            logMissingSelector()
        }
        return GlassMode.resolve(style: appearance.style, selectorAvailable: available)
    }

    /// Whether the one line about the missing selector has already been logged, so a rebuild of the bar never
    /// logs it a second time.
    private static var didLogMissingSelector = false

    /// The one line of this launch that says glass is not offered: it names the missing selector and the macOS
    /// version, which is what a report about a flat bar needs first.
    private static func logMissingSelector() {
        guard !didLogMissingSelector else { return }
        didLogMissingSelector = true
        let version = ProcessInfo.processInfo.operatingSystemVersionString
        let missing = "Liquid Glass is not offered on the bar: NSWindow has no \(selectorName) selector"
        Log.app.notice("\(missing) on macOS \(version), so the bar shows a flat tinted fill")
    }
}

/// The ground of the bar: the view that fills the panel and gives the bar its look, one of the three of Core's
/// `GlassMode`, the classic colour at its opacity, the flat tinted fill, or real Liquid Glass. It hosts the bar's
/// content view, so the content fills the panel whatever the look. Main thread only.
final class BarGroundView: NSView {
    /// The glass that bends what is behind the bar, and nil for the two flat looks, which paint their own colour.
    private let glass: NSGlassEffectView?

    /// The ground of `content` for `appearance`, drawn in the look Core chose for it. The content fills this view, so
    /// the caller sizes and moves the ground alone. `scale` sets the glass corner radius at the bar's size; the
    /// settings previews are not the bar and take the full size.
    init(appearance: Appearance, mode: GlassMode, content: NSView, scale: BarScale = .full) {
        glass = BarGroundView.makeGlass(for: appearance, mode: mode, scale: scale)
        super.init(frame: .zero)
        wantsLayer = true
        layer?.backgroundColor = BarGroundView.groundFill(for: appearance, mode: mode)?.cgColor
        if let glass {
            addSubview(glass)
            glass.frame = bounds
            glass.autoresizingMask = [.width, .height]
            glass.contentView = content
        } else {
            addSubview(content)
            content.frame = bounds
            content.autoresizingMask = [.width, .height]
        }
    }

    required init?(coder: NSCoder) {
        fatalError("BarGroundView is created in code only")
    }

    /// The glass view of a glass ground, and nil for the two flat looks, where nothing bends and the colour of
    /// the ground is the layer's own. The style is the regular one, as the Appearance tab offers it. The corner
    /// radius is the design radius at `scale`, since the glass is drawn at the screen's size.
    private static func makeGlass(
        for appearance: Appearance, mode: GlassMode, scale: BarScale
    ) -> NSGlassEffectView? {
        guard case .glass = mode else { return nil }
        let glass = NSGlassEffectView(frame: .zero)
        glass.style = .regular
        glass.cornerRadius = BarTheme.glassCornerRadius * scale.factor
        glass.tintColor = appearance.glassTint.map { BarTheme.color($0) }
        return glass
    }

    /// The colour the ground paints, and nil for glass, which has no colour of its own. Both painted looks use the
    /// one ground colour of `GroundColour`, the same colour the edit grid's slats take their ink from: the classic
    /// ground at the classic opacity, and the flat ground at `BarTheme.flatGlassAlpha`. The selected group tab in
    /// edit mode takes this fill, or the flat tint where it is nil (`EditGroupTabsPanel.groundFill`).
    static func groundFill(for appearance: Appearance, mode: GlassMode) -> NSColor? {
        let ground = GroundColour.colour(for: appearance)
        switch mode {
        case .classic:
            return BarTheme.color(ground, alpha: CGFloat(appearance.classicOpacity))
        case .flatTint:
            return BarTheme.color(ground, alpha: BarTheme.flatGlassAlpha)
        case .glass:
            return nil
        }
    }
}
