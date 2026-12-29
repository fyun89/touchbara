import AppKit
import CoreGraphics
import QuartzCore

/// The dot's window: a borderless, click-through panel on the real screen that shows where a swipe of the
/// mini screen lands. While a finger swipes the mini screen, Touchbara scrolls the app under the pointer, and this
/// window draws a small, very transparent white dot at the centre its caller gives it, with a line behind it
/// through the centres the dot has been at, so the user sees where the scroll lands and how the dot moves
/// with the finger. The dot and the line fade as the dot travels. The window only draws the centre it is given
/// and the trail behind it: where the dot sits is the caller's business. The window takes no input of any kind:
/// it never becomes key or main, click-through is on for its whole life, and every mouse, touch and scroll above
/// it passes through to the app behind. It covers the screen frame it is shown on and is transparent apart from
/// the dot and its trail. Main thread only.
final class MiniScreenDotWindow: NSPanel {
    /// Never yes: the dot's window has nothing to answer, so it never becomes key and typing stays elsewhere.
    override var canBecomeKey: Bool {
        false
    }

    /// Never yes: becoming main would activate Touchbara, which a swipe must never do.
    override var canBecomeMain: Bool {
        false
    }

    /// Whether the window is on the screen now: yes from `begin(onScreen:)` until it is ordered out.
    /// Read only.
    private(set) var isShown = false

    /// Whether the system asks for less motion. The trail is then never shown at all, and the dot goes out
    /// over the bar's short slide time instead of the trail's fade.
    private static var reduceMotion: Bool {
        NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
    }

    /// The key each fade is added under, so a new fade replaces the one of an earlier frame.
    private static let fadeKey = "miniScreenDotFade"

    /// The view the window draws with: transparent, layer-backed, and holding the two layers below.
    private let content = NSView()
    /// The trail: a stroke only polyline through the points the dot passed through, in window coordinates,
    /// so it has no fill and reads as a line.
    private let trailLayer = CAShapeLayer()
    /// The dot: a circle of `MiniScreenTheme.dotDiameter` in the same white at the same opacity.
    private let dotLayer = CALayer()
    /// The centres the dot has been at, oldest first, in window coordinates.
    private var trailPoints: [CGPoint] = []
    /// How far the dot has travelled since its first centre, in window points: the fade of the dot and its trail
    /// follows it.
    private var travelled: CGFloat = 0
    /// Which fade is current. A fade that a new `begin` or `follow` stopped has an older number, and then
    /// hides nothing when it would end.
    private var fadeGeneration = 0

    /// Builds the window with the flags the bar's window has: borderless, non-activating, floating, one level
    /// below the Dock's, in every Space, kept when it closes, dark and without a shadow. Unlike the bar's
    /// window it is the ground of nothing at all, so it is clear all the way through, and click-through is on
    /// and stays on, so no touch ever reaches it.
    static func make() -> MiniScreenDotWindow {
        let panel = MiniScreenDotWindow(
            contentRect: NSRect(x: 0, y: 0, width: 1, height: 1),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false)
        panel.isFloatingPanel = true
        panel.level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.dockWindow)) - 1)
        panel.collectionBehavior = [.canJoinAllSpaces, .stationary]
        panel.hidesOnDeactivate = false
        panel.isReleasedWhenClosed = false
        panel.hasShadow = false
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.ignoresMouseEvents = true
        panel.appearance = NSAppearance(named: .darkAqua)
        panel.buildContent()
        return panel
    }

    /// A swipe begins on `screenFrame`, in AppKit screen coordinates: the origin is the bottom left corner of the
    /// primary display, as `NSScreen.frame` gives it. Any fade still running stops, the window covers that frame,
    /// the dot and the trail are hidden again until the first `follow`, and the window is ordered front without
    /// becoming key or main. Main thread only.
    func begin(onScreen screenFrame: CGRect) {
        stopFade()
        setFrame(screenFrame, display: false)
        hideLayers()
        isShown = true
        orderFrontRegardless()
    }

    /// The finger moved. The dot goes to `centre`, a point in the same AppKit screen coordinates as
    /// `begin(onScreen:)`, and the trail is redrawn as one polyline through the centres the dot has passed through,
    /// so the line shows the whole travel the dot has made. The dot and the trail fade as the dot travels: full at
    /// the start, and nothing once the dot has travelled `MiniScreenTheme.dotFadeTravel`. While Reduce Motion is on the
    /// trail is not shown at all and the dot does not fade. A fade still running is stopped first, and the layers
    /// keep the opacity the travel has left them at. A centre that is not a finite number is a caller mistake, and
    /// the trap names it. Main thread only.
    func follow(at centre: CGPoint) {
        let centreX = Self.finite(centre.x, named: "centre.x")
        let centreY = Self.finite(centre.y, named: "centre.y")
        stopFade()
        let point = windowPoint(of: CGPoint(x: centreX, y: centreY))
        showDot(at: point)
        guard !Self.reduceMotion else { return }
        recordTravel(to: point)
        extendTrail(to: point)
        applyTravelFade()
    }

    /// The finger lifted. The dot fades out, and so does the trail while Reduce Motion is off, over the
    /// trail's fade time, or over the bar's slide time when Reduce Motion is on and there is no trail to
    /// fade. When the fade ends the layers are hidden at full opacity and the window is ordered out. A
    /// `begin` or a `follow` during the fade cancels it, and a cancelled fade orders nothing out afterwards.
    /// Harmless while the window is not shown.
    func finish() {
        guard isShown else { return }
        stopFade()
        let reduceMotion = Self.reduceMotion
        let seconds = reduceMotion ? BarTheme.moveDuration : MiniScreenTheme.trailFadeSeconds
        let fading: [CALayer] = reduceMotion ? [dotLayer] : [dotLayer, trailLayer]
        let generation = fadeGeneration
        CATransaction.begin()
        CATransaction.setCompletionBlock { [weak self] in
            self?.hideAfterFade(at: generation)
        }
        for layer in fading {
            fadeLayer(layer, seconds: seconds)
        }
        CATransaction.commit()
    }

    /// The swipe ended without a fade: the dot and its trail are hidden at once, a fade still running stops,
    /// and the window is ordered out. Harmless while the window is not shown.
    func cancel() {
        stopFade()
        hideLayers()
        orderOut(nil)
        isShown = false
    }

    /// The content the window draws with: a plain layer-backed view, transparent apart from the layers,
    /// holding the trail under the dot, both of them in `MiniScreenTheme.trailInk` and both hidden to start with.
    private func buildContent() {
        content.wantsLayer = true
        trailLayer.strokeColor = MiniScreenTheme.trailInk.cgColor
        trailLayer.fillColor = nil
        trailLayer.lineWidth = MiniScreenTheme.trailWidth
        trailLayer.lineCap = .round
        trailLayer.lineJoin = .round
        dotLayer.backgroundColor = MiniScreenTheme.trailInk.cgColor
        dotLayer.cornerRadius = MiniScreenTheme.dotDiameter / 2
        dotLayer.isHidden = true
        trailLayer.isHidden = true
        contentView = content
        guard let holder = content.layer else {
            preconditionFailure("The dot's content view is layer backed, so it must have a layer")
        }
        holder.addSublayer(trailLayer)
        holder.addSublayer(dotLayer)
    }

    /// Stops a fade still running: both layers lose their animations and keep the opacity the travel left them at,
    /// and the stopped fade no longer holds the current number, so it hides nothing when it would end.
    private func stopFade() {
        fadeGeneration += 1
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        dotLayer.removeAllAnimations()
        trailLayer.removeAllAnimations()
        CATransaction.commit()
    }

    /// The fade of `generation` ending: the layers hidden at full opacity and the window ordered out. A fade
    /// that a newer `begin` or `follow` stopped has an older number, and then nothing happens.
    private func hideAfterFade(at generation: Int) {
        guard generation == fadeGeneration else { return }
        hideLayers()
        orderOut(nil)
        isShown = false
    }

    /// The dot and the trail hidden, at full opacity, with the trail's points, the travel and its line gone: nothing
    /// is drawn until the next `follow`.
    private func hideLayers() {
        trailPoints.removeAll(keepingCapacity: true)
        travelled = 0
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        dotLayer.removeAllAnimations()
        trailLayer.removeAllAnimations()
        dotLayer.isHidden = true
        trailLayer.isHidden = true
        dotLayer.opacity = 1
        trailLayer.opacity = 1
        trailLayer.path = nil
        CATransaction.commit()
    }

    /// The dot shown at `point` in window coordinates: a circle of `MiniScreenTheme.dotDiameter` centred there,
    /// and nothing animated.
    private func showDot(at point: CGPoint) {
        let side = MiniScreenTheme.dotDiameter
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        dotLayer.isHidden = false
        dotLayer.frame = CGRect(x: point.x - side / 2, y: point.y - side / 2, width: side, height: side)
        CATransaction.commit()
    }

    /// `point` added to the trail's points, the oldest ones dropped past the newest `MiniScreenTheme.dotTrailPoints`,
    /// and the trail redrawn as one polyline through them all, with nothing animated.
    private func extendTrail(to point: CGPoint) {
        trailPoints.append(point)
        if trailPoints.count > MiniScreenTheme.dotTrailPoints {
            trailPoints.removeFirst(trailPoints.count - MiniScreenTheme.dotTrailPoints)
        }
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        trailLayer.isHidden = false
        trailLayer.path = trailPath()
        CATransaction.commit()
    }

    /// Adds the distance from the trail's newest point to `point` to the travel. The first centre after a `begin`
    /// has no point before it, so it adds nothing.
    private func recordTravel(to point: CGPoint) {
        guard let previous = trailPoints.last else { return }
        let deltaX = point.x - previous.x
        let deltaY = point.y - previous.y
        travelled += (deltaX * deltaX + deltaY * deltaY).squareRoot()
    }

    /// Sets the dot and the trail to the opacity the travel so far leaves them at: full before the dot moves, and
    /// nothing once the dot has travelled `MiniScreenTheme.dotFadeTravel`. Nothing is animated.
    private func applyTravelFade() {
        let share = min(travelled, MiniScreenTheme.dotFadeTravel) / MiniScreenTheme.dotFadeTravel
        let opacity = Float(1 - share)
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        dotLayer.opacity = opacity
        trailLayer.opacity = opacity
        CATransaction.commit()
    }

    /// One polyline through the trail's points, oldest first, so the line shows the travel the dot has made.
    /// An empty path while the dot has not moved.
    private func trailPath() -> CGPath {
        guard let first = trailPoints.first else { return CGMutablePath() }
        let path = CGMutablePath()
        path.move(to: first)
        for point in trailPoints.dropFirst() {
            path.addLine(to: point)
        }
        return path
    }

    /// Fades `layer` to nothing over `seconds`, from the opacity it holds now, added inside the transaction the
    /// caller opens. The layer's own opacity is left where the travel put it, so a fade that is stopped leaves
    /// nothing of the fade behind.
    private func fadeLayer(_ layer: CALayer, seconds: TimeInterval) {
        let fade = CABasicAnimation(keyPath: "opacity")
        fade.fromValue = layer.opacity
        fade.toValue = 0
        fade.duration = seconds
        fade.isRemovedOnCompletion = false
        fade.fillMode = .forwards
        layer.add(fade, forKey: Self.fadeKey)
    }

    /// `screenPoint`, an AppKit screen point, in window coordinates: the window covers the screen frame it was
    /// given, and its layers count from the window's own bottom left corner.
    private func windowPoint(of screenPoint: CGPoint) -> CGPoint {
        CGPoint(x: screenPoint.x - frame.minX, y: screenPoint.y - frame.minY)
    }

    /// `value` when it is a finite number, and a trap naming it otherwise: a dot drawn from a number that is
    /// not finite would sit somewhere it never was, and no gesture can mean that.
    private static func finite(_ value: CGFloat, named name: String) -> CGFloat {
        if !value.isFinite {
            preconditionFailure("\(name) is not a finite number: \(value)")
        }
        return value
    }
}
