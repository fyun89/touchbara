import AppKit
import QuartzCore
import TouchbaraCore

/// The thin line under the pin's symbol, which shows how long is left of the return time by shrinking from its whole
/// width to nothing. It takes no mouse and VoiceOver never sees it: it only shows the time, and the pin's own words
/// carry the state. The line is its one layer, with its anchor at the left edge and its middle, so it shrinks toward
/// the left. It starts hidden, since a bar with no running countdown has nothing to show.
final class CountdownLineView: NSView {
    /// The layer that draws the line. It always fills the width of the view, so a smaller scale is a shorter line
    /// that keeps the same left edge.
    private let lineLayer = CALayer()
    /// The key the shrink animation is added under.
    private static let shrinkKey = "countdown"

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        wantsLayer = true
        isHidden = true
        setAccessibilityElement(false)
        lineLayer.backgroundColor = BarTheme.countdownColour.cgColor
        lineLayer.anchorPoint = CGPoint(x: 0, y: 0.5)
        lineLayer.frame = bounds
        layer?.addSublayer(lineLayer)
    }

    required init?(coder: NSCoder) {
        fatalError("CountdownLineView is created in code only")
    }

    /// The line never takes the mouse: a pointer over it reaches the pin, or the bar behind.
    override func hitTest(_ point: NSPoint) -> NSView? {
        nil
    }

    /// Keeps the line filling the view: the caller sets the frame, and the view is not flipped, so only its size is
    /// the line's size.
    override func layout() {
        super.layout()
        keepLineFilled()
    }

    override func setFrameSize(_ newSize: NSSize) {
        super.setFrameSize(newSize)
        keepLineFilled()
    }

    /// Shows how long is left: nil hides the line, and with no motion to show, or while the countdown stands still,
    /// the line is full and still. Otherwise it starts at `countdown.fraction` of its width and shrinks in a line to
    /// nothing over `countdown.secondsLeft`, and no time left at all shows nothing and moves no more.
    func show(_ countdown: ReturnCountdown?, reduceMotion: Bool) {
        lineLayer.removeAllAnimations()
        guard let countdown else {
            isHidden = true
            return
        }
        isHidden = false
        guard !reduceMotion, countdown.isMoving else {
            standAt(scale: 1)
            return
        }
        guard countdown.secondsLeft > 0 else {
            standAt(scale: 0)
            return
        }
        shrink(to: countdown)
    }

    /// The line filling the view's width, at any time, with nothing animated.
    private func keepLineFilled() {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        lineLayer.frame = bounds
        CATransaction.commit()
    }

    /// The line starting at `countdown.fraction` of its width and shrinking to nothing over the seconds left. The
    /// model transform is set first, inside a transaction that disables actions, so only the animation moves the line.
    private func shrink(to countdown: ReturnCountdown) {
        let from = CGFloat(countdown.fraction)
        standAt(scale: from)
        let move = CABasicAnimation(keyPath: "transform.scale.x")
        move.fromValue = from
        move.toValue = CGFloat(0)
        move.duration = countdown.secondsLeft
        move.timingFunction = CAMediaTimingFunction(name: .linear)
        move.fillMode = .forwards
        move.isRemovedOnCompletion = false
        lineLayer.add(move, forKey: Self.shrinkKey)
    }

    /// Sets the scale of the line with nothing animated.
    private func standAt(scale: CGFloat) {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        lineLayer.transform = CATransform3DMakeScale(scale, 1, 1)
        CATransaction.commit()
    }
}
