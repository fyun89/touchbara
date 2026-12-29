import AppKit
import CoreGraphics
import TouchbaraCore
import TouchbaraSystem

/// Puts the mini screen on the screen: the panel with its map and strip in one window, the notch in a second window,
/// and the touch adapter on the three views. Each scene from the coordinator sets the map's two opacities,
/// the frames, the side and the adapter's projection. Main thread only.
final class MiniScreenPresenter: MiniScreenPresenting {
    /// Each command the touches and the panel's controls make. The controller points it at the coordinator.
    var onCommand: (MiniScreenCommand) -> Void = { _ in }
    /// A touch began on the map, the strip or the notch, or a mouse press did. Returns true when it stopped a coast.
    var onNewTouch: () -> Bool = { false }
    /// A grip drag ended.
    var onResizeEnded: () -> Void = {}

    private let panelWindow = MiniScreenPanel.make()
    private let notchWindow = MiniScreenPanel.make()
    private let content = NSView()
    private let map = MiniScreenMapView(frame: .zero)
    private let strip = MiniScreenStripView(side: .right)
    private let notch = MiniScreenNotchView(side: .right)
    private let adapter: MiniScreenTouchAdapter
    /// Counts the scenes shown. A hide's completion orders the panel out only while no later scene has been shown.
    private var scenesShown = 0

    init() {
        adapter = MiniScreenTouchAdapter(map: map, strip: strip, notch: notch, side: .right)
        adapter.onCommand = { [weak self] command in self?.onCommand(command) }
        adapter.onNewTouch = { [weak self] in self?.onNewTouch() ?? false }
        adapter.onResizeEnded = { [weak self] in self?.onResizeEnded() }
        map.onPressOutline = { [weak self] outline in
            self?.onCommand(
                .raise(MiniScreenTarget(windowNumber: outline.windowNumber, ownerPID: outline.ownerPID)))
        }
        strip.onHide = { [weak self] in self?.onCommand(.hideMiniScreen) }
        notch.onShow = { [weak self] in self?.onCommand(.showMiniScreen) }
        panelWindow.contentView = content
        content.addSubview(strip)
        content.addSubview(map)
        notchWindow.contentView = notch
    }

    /// Puts `scene` on the screen: the map takes the two opacities the scene carries, before the switch below
    /// and whatever is visible then, so a change of one of the two settings shows at once and a hidden panel
    /// keeps the values it draws from. Then the frames, the side and the adapter's projection are set.
    func present(_ scene: MiniScreenScene, animated: Bool) {
        scenesShown += 1
        map.mapOpacity = scene.mapOpacity
        map.windowOpacity = scene.windowOpacity
        strip.side = scene.side
        notch.side = scene.side
        adapter.side = scene.side
        if let projection = scene.projection, adapter.projection != projection {
            adapter.projection = projection
        }
        switch scene.visibility {
        case .panel:
            showPanel(scene, animated: animated)
        case .notch:
            showNotch(scene)
            hidePanel(parkedAt: scene.panelFrame, animated: animated)
        case .nothing:
            notchWindow.orderOut(nil)
            hidePanel(parkedAt: scene.panelFrame, animated: animated)
        }
    }

    func showOutlines(
        _ outlines: [MiniScreenOutline], surface: MiniScreenSurface, frontAppPID: pid_t?,
        accessibilityMissing: Bool
    ) {
        map.outlines = outlines
        map.frontAppPID = frontAppPID
        map.accessibilityMissing = accessibilityMissing
        adapter.surface = surface
    }

    func cancelTouches() {
        adapter.cancelAllTouches()
    }

    private static var reduceMotion: Bool {
        NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
    }

    /// Shows the panel at its frame. A hidden panel comes in from its edge, or fades in when motion is reduced. A panel
    /// still on screen because a hide is running moves to the frame, which replaces that hide.
    private func showPanel(_ scene: MiniScreenScene, animated: Bool) {
        guard let panel = scene.panelFrame else {
            hidePanel(parkedAt: nil, animated: false)
            return
        }
        notchWindow.orderOut(nil)
        layoutPanelContent(panel, side: scene.side)
        let target = BarGeometry.appKitFrame(for: panel)
        if !animated {
            place(panelWindow, frame: target, alpha: 1, duration: nil)
            panelWindow.orderFrontRegardless()
        } else if panelWindow.isVisible {
            place(panelWindow, frame: target, alpha: 1, duration: MiniScreenTheme.slideDuration)
        } else {
            enter(panelWindow, at: target, side: scene.side, width: panel.width)
        }
    }

    /// Brings a hidden panel in, sliding from off its edge or fading in when motion is reduced. The window is ordered
    /// in before the animation starts, so the change is seen.
    private func enter(_ window: NSWindow, at target: NSRect, side: MiniScreenSide, width: CGFloat) {
        if MiniScreenPresenter.reduceMotion {
            place(window, frame: target, alpha: 0, duration: nil)
            window.orderFrontRegardless()
            place(window, frame: target, alpha: 1, duration: BarTheme.moveDuration)
            return
        }
        let offset = side == .right ? width : -width
        place(window, frame: target.offsetBy(dx: offset, dy: 0), alpha: 1, duration: nil)
        window.orderFrontRegardless()
        place(window, frame: target, alpha: 1, duration: MiniScreenTheme.slideDuration)
    }

    /// Shows the notch at its touch area. The notch does not animate.
    private func showNotch(_ scene: MiniScreenScene) {
        guard let frames = scene.notchFrames else {
            notchWindow.orderOut(nil)
            return
        }
        notchWindow.setFrame(BarGeometry.appKitFrame(for: frames.hit), display: true)
        notchWindow.orderFrontRegardless()
    }

    /// Hides the panel. Animated, it slides to `parked` or fades out when motion is reduced, then orders out. The order
    /// out is skipped when a later scene has been shown by then.
    private func hidePanel(parkedAt parked: CGRect?, animated: Bool) {
        guard panelWindow.isVisible else { return }
        let window = panelWindow
        let sceneNumber = scenesShown
        let finish: () -> Void = { [weak self] in
            guard self?.scenesShown == sceneNumber else { return }
            window.orderOut(nil)
            window.alphaValue = 1
        }
        guard animated else {
            finish()
            return
        }
        if MiniScreenPresenter.reduceMotion {
            place(window, frame: window.frame, alpha: 0, duration: BarTheme.moveDuration, completion: finish)
        } else if let parked {
            place(
                window, frame: BarGeometry.appKitFrame(for: parked), alpha: 1,
                duration: MiniScreenTheme.slideDuration, completion: finish)
        } else {
            finish()
        }
    }

    /// Sets a window's frame and alpha. With a duration the change animates over it; without one it applies at once.
    /// Either way it replaces any change still running on the window, so an older hide cannot undo a newer show.
    private func place(
        _ window: NSWindow, frame: NSRect, alpha: CGFloat, duration: TimeInterval?,
        completion: (() -> Void)? = nil
    ) {
        NSAnimationContext.runAnimationGroup(
            { context in
                context.duration = duration ?? 0
                window.animator().setFrame(frame, display: true)
                window.animator().alphaValue = alpha
            }, completionHandler: completion)
    }

    /// Places the strip and the map inside the panel's window. The layout's regions are top-left, and the window's
    /// coordinates are bottom-left, so each region is turned around the panel's height here.
    private func layoutPanelContent(_ panel: CGRect, side: MiniScreenSide) {
        let regions = MiniScreenLayout.regions(side: side, panel: panel)
        strip.frame = windowLocal(regions.grip.union(regions.hide), in: panel)
        map.frame = windowLocal(regions.map, in: panel)
    }

    private func windowLocal(_ region: CGRect, in panel: CGRect) -> NSRect {
        NSRect(
            x: region.minX - panel.minX, y: panel.maxY - region.maxY, width: region.width,
            height: region.height)
    }
}
