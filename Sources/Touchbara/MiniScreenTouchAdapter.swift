import AppKit
import TouchbaraCore

/// The mini screen's touch adapter: the glue between the three mini screen views, which only draw, and the pure rules
/// that decide what a touch means. It reads the click and pan recognizers on the map, on the strip and on the
/// notch, feeds each touch to the rule it belongs to, and passes every `MiniScreenCommand` the rules return to
/// `onCommand`, in order. It decides nothing the rules decide: it posts no event, raises no window, moves no
/// pointer, and a gesture can send neither a click nor a key, since a command has no such case. Exactly one
/// touch is followed at a time, and only a direct touch may begin a swipe on the map. Main thread only.
final class MiniScreenTouchAdapter: NSObject, NSGestureRecognizerDelegate {
    /// Receives every command the touches produce, in order. Main thread.
    var onCommand: (MiniScreenCommand) -> Void = { _ in }

    /// Called when a grip drag ends or is cancelled, after its last `.resize`, so the controller can save the
    /// width.
    var onResizeEnded: () -> Void = {}

    /// Called when a direct touch, or a mouse or trackpad press, is offered to a recognizer on the panel, so the
    /// controller can stop a coast under way at once. Returns true when it stopped one, so the map's tap raises
    /// nothing. Main thread.
    var onNewTouch: () -> Bool = { false }

    /// What a touch on the map lands on. While nil, touches on the map are ignored.
    var surface: (any MiniScreenTouchSurface)?

    /// The map's projection, which is the display and the map's width. While nil, touches on the map and on
    /// the grip are ignored. A new value ends a swipe on the map under way, with the rule as it stands, and
    /// rebuilds the map rule. A grip drag is left alone, since the controller sets a new projection for every
    /// width a drag resizes to while the finger is still down: the drag goes on from the width and the screen
    /// x it began with, and reads the display's width at each step.
    var projection: MiniScreenProjection? {
        didSet {
            guard projection != oldValue else { return }
            endMapSwipe()
            rebuildMapRule()
        }
    }

    /// The side of the screen the panel is on. A new value ends any touch on the hide button or on the notch,
    /// and rebuilds the notch rule, which is built for one side.
    var side: MiniScreenSide {
        didSet {
            guard side != oldValue else { return }
            endRuleControlTouch()
            rebuildNotchRule()
        }
    }

    /// The adapter on the three views of the panel on `side`. It builds the six recognizers and the notch
    /// rule, and the map rule comes from `projection`, which is nil until a caller sets one. The recognizers
    /// hold this adapter and its delegate weakly, so whoever keeps the adapter alive keeps the gestures
    /// working.
    init(map: MiniScreenMapView, strip: MiniScreenStripView, notch: MiniScreenNotchView, side: MiniScreenSide)
    {
        self.map = map
        self.strip = strip
        self.notch = notch
        self.notchRule = MiniScreenNotchRule(side: side, threshold: BarTheme.editDragThreshold)
        self.side = side
        super.init()
        attachRecognizers()
    }

    /// Ends every touch under way: a swipe on the map sends its `.cancelSwipe` and fades its trail, a grip drag
    /// restores the width the map had when the finger went down and tells the controller the drag is over,
    /// and a touch on the hide button or on the notch is dropped. Nothing is under way afterwards, so the
    /// callbacks that follow of a touch that has ended are ignored. The controller calls this when the panel
    /// hides, the bar hides or the mini screen turns off.
    func cancelAllTouches() {
        let stream = activeStream
        activeStream = nil
        switch stream {
        case .mapPan:
            cancelMapSwipe()
        case .gripPan:
            endGripDrag(restoringStartWidth: true)
        case .ruleControlPan:
            dropRuleControlTouch()
        case .none:
            break
        }
        directStreams.removeAll()
    }

    /// What the adapter is following: the one stream whose callbacks it acts on. While one is under way,
    /// every other stream is ignored, so exactly one touch is followed at a time.
    private enum Stream {
        /// A swipe on the map, which only a direct touch may begin.
        case mapPan
        /// A drag on the resize grip of the strip, which resizes the map.
        case gripPan
        /// A touch that went down on the hide button or on the notch, which the notch rule follows.
        case ruleControlPan
    }

    /// The stream under way, or nil when no touch is followed. Every callback of a stream is ignored unless
    /// it is this stream, so a stream that has ended leaves nothing behind.
    private var activeStream: Stream?

    /// The recognizers whose stream began with a direct touch, by identity. Only the map's pan reads this
    /// set, and it reads it to keep a mouse press-and-move from beginning a swipe.
    private var directStreams: Set<ObjectIdentifier> = []

    /// Whether the touch that went down last stopped a coast, as the controller answered. The map's tap and pan
    /// read it, so a tap that stopped a coast raises nothing, and a drag from it still swipes.
    private var stoppedCoastAtTouchDown = false

    /// The time of the event whose touch-down was last answered. A second offer of that same event keeps the answer.
    private var answeredEventTime: TimeInterval?

    /// The rule for taps and swipes on the map, built from `projection`. Nil while there is no projection, so
    /// a touch on the map is then ignored.
    private var mapRule: MiniScreenTouchRule?

    /// The rule for the hide button and for the notch. Both controls share this one value, since they are
    /// never on screen together, and it is built for `side`.
    private var notchRule: MiniScreenNotchRule

    /// The map width the grip drag began with, in map points. A drag keeps it for its whole length, so a
    /// projection the drag brings in itself leaves the drag where it was. It means nothing while no grip drag
    /// is under way.
    private var gripStartWidth: CGFloat = 0
    /// The screen x of the grip where the drag began, so the drag is measured in screen points.
    private var gripStartScreenX: CGFloat = 0
    /// The width the grip drag sent as its last `.resize`, so a drag sends one resize per change of width
    /// only.
    private var lastResizeWidth: CGFloat = 0

    /// The map, whose taps raise windows and whose swipes scroll.
    private let map: MiniScreenMapView
    /// The strip, whose grip resizes the map and whose hide button hides the panel.
    private let strip: MiniScreenStripView
    /// The notch, whose tap shows the panel again.
    private let notch: MiniScreenNotchView

    /// The map's pan recognizer, kept so the delegate can tell it apart from the other five, since it is the
    /// only stream a mouse may not begin. The initializer builds it, so it is nil only while the adapter is
    /// being built.
    private var mapPanRecognizer: NSPanGestureRecognizer?

    /// Builds the six recognizers, one click and one pan on each of the three views, and puts each on its
    /// view. Every recognizer takes direct touches only and asks this adapter about its streams. The views
    /// own them.
    private func attachRecognizers() {
        let mapClick = NSClickGestureRecognizer(target: self, action: #selector(handleMapClick(_:)))
        let mapPan = NSPanGestureRecognizer(target: self, action: #selector(handleMapPan(_:)))
        let stripClick = NSClickGestureRecognizer(target: self, action: #selector(handleStripClick(_:)))
        let stripPan = NSPanGestureRecognizer(target: self, action: #selector(handleStripPan(_:)))
        let notchClick = NSClickGestureRecognizer(target: self, action: #selector(handleNotchClick(_:)))
        let notchPan = NSPanGestureRecognizer(target: self, action: #selector(handleNotchPan(_:)))
        mapPanRecognizer = mapPan
        let recognizers: [NSGestureRecognizer] = [
            mapClick, mapPan, stripClick, stripPan, notchClick, notchPan
        ]
        for recognizer in recognizers {
            recognizer.allowedTouchTypes = .direct
            recognizer.delegate = self
        }
        mapPan.minimumNumberOfTouches = 1
        mapPan.maximumNumberOfTouches = 1
        stripPan.minimumNumberOfTouches = 1
        stripPan.maximumNumberOfTouches = 1
        notchPan.minimumNumberOfTouches = 1
        notchPan.maximumNumberOfTouches = 1
        map.addGestureRecognizer(mapClick)
        map.addGestureRecognizer(mapPan)
        strip.addGestureRecognizer(stripClick)
        strip.addGestureRecognizer(stripPan)
        notch.addGestureRecognizer(notchClick)
        notch.addGestureRecognizer(notchPan)
    }

    /// A tap on the map: the map rule takes the touch down and lifts it at the same point, so a tap on an
    /// outline raises that window and a tap on empty ground raises nothing. A tap that stopped a coast raises
    /// nothing either. No trail is shown for a tap, and a tap is handled in this one call, so it never takes a
    /// stream.
    @objc private func handleMapClick(_ recognizer: NSClickGestureRecognizer) {
        guard recognizer.state == .ended else { return }
        guard activeStream == nil, let surface, var rule = mapRule else { return }
        let point = recognizer.location(in: map)
        var commands = rule.began(at: point, on: surface, stoppedCoast: stoppedCoastAtTouchDown)
        commands += rule.ended(at: point, on: surface)
        mapRule = rule
        send(commands)
        forget(recognizer)
    }

    /// One pan on the map: a swipe. Its callbacks are ignored while another stream is under way, and a
    /// callback of a pan that is no longer the one under way is ignored too.
    @objc private func handleMapPan(_ recognizer: NSPanGestureRecognizer) {
        switch recognizer.state {
        case .began:
            beginMapPan(recognizer)
        case .changed:
            moveMapPan(recognizer)
        case .ended:
            endMapPan(recognizer)
        case .cancelled, .failed:
            cancelMapPan(recognizer)
        default:
            break
        }
    }

    /// The pan has begun: the swipe starts at the point where the finger went down, which is where the trail
    /// begins too, and the rule is given the first movement at once, so a swipe that has already passed the
    /// threshold is one.
    private func beginMapPan(_ recognizer: NSPanGestureRecognizer) {
        guard activeStream == nil, let surface, var rule = mapRule else { return }
        activeStream = .mapPan
        let start = startPoint(of: recognizer, in: map)
        let now = recognizer.location(in: map)
        map.trailBegan(at: start)
        var commands = rule.began(at: start, on: surface, stoppedCoast: stoppedCoastAtTouchDown)
        commands += rule.moved(to: now, on: surface)
        mapRule = rule
        map.trailMoved(to: now)
        send(commands)
    }

    /// The finger moved: the rule scrolls the window under the touch-down point, and the trail follows the
    /// finger.
    private func moveMapPan(_ recognizer: NSPanGestureRecognizer) {
        guard activeStream == .mapPan, let surface, var rule = mapRule else { return }
        let point = recognizer.location(in: map)
        let commands = rule.moved(to: point, on: surface)
        mapRule = rule
        map.trailMoved(to: point)
        send(commands)
    }

    /// The finger lifted: the rule applies its last movement and ends a swipe it accepted, the trail fades,
    /// and the stream is over, so no other stream begins until this one is done. A surface or a rule taken
    /// away while the finger is down ends the swipe as a cancel does, so the stream is never left under way.
    private func endMapPan(_ recognizer: NSPanGestureRecognizer) {
        guard activeStream == .mapPan else { return }
        guard let surface, var rule = mapRule else {
            activeStream = nil
            forget(recognizer)
            cancelMapSwipe()
            return
        }
        let point = recognizer.location(in: map)
        let commands = rule.ended(at: point, on: surface)
        mapRule = rule
        activeStream = nil
        forget(recognizer)
        send(commands)
        map.trailEnded()
    }

    /// The pan was cancelled or failed, which the system does when it takes the touch: the swipe ends without
    /// a raise, the trail fades, and the stream is over.
    private func cancelMapPan(_ recognizer: NSPanGestureRecognizer) {
        guard activeStream == .mapPan else { return }
        activeStream = nil
        forget(recognizer)
        cancelMapSwipe()
    }

    /// A tap on the strip: the notch rule takes the touch in the region it landed in, so a tap on the hide
    /// button hides the panel and a tap on the grip does nothing.
    @objc private func handleStripClick(_ recognizer: NSClickGestureRecognizer) {
        guard recognizer.state == .ended, activeStream == nil else { return }
        let point = recognizer.location(in: strip)
        var commands = notchRule.began(at: point, in: stripRegion(at: point))
        commands += notchRule.ended(at: point)
        send(commands)
        forget(recognizer)
    }

    /// A pan on the strip: where the finger went down decides what it is, and only its later callbacks
    /// follow.
    @objc private func handleStripPan(_ recognizer: NSPanGestureRecognizer) {
        switch recognizer.state {
        case .began:
            beginStripPan(recognizer)
        case .changed, .ended, .cancelled, .failed:
            followStripPan(recognizer)
        default:
            break
        }
    }

    /// A pan on the strip has begun: on the grip it is a drag that resizes the map, and only while there is a
    /// projection to resize on. On the hide button it is a touch the notch rule follows. Anywhere else the
    /// pan is left alone, so no stream is taken and its later callbacks change nothing.
    private func beginStripPan(_ recognizer: NSPanGestureRecognizer) {
        guard activeStream == nil else { return }
        let start = startPoint(of: recognizer, in: strip)
        if strip.gripFrame.contains(start), let projection {
            beginGripDrag(recognizer, startWidth: projection.mapWidth)
        } else if strip.hideFrame.contains(start) {
            followNotchPan(recognizer, view: strip, region: .hide, control: strip.hideFrame)
        }
    }

    /// The pan after its first callback: a grip drag goes on as a drag, and a touch on the hide button goes
    /// on as a touch the notch rule follows. A pan that took no stream has nothing under way, so nothing
    /// happens.
    private func followStripPan(_ recognizer: NSPanGestureRecognizer) {
        switch activeStream {
        case .gripPan:
            stepGripDrag(recognizer)
        case .ruleControlPan:
            followNotchPan(recognizer, view: strip, region: .hide, control: strip.hideFrame)
        case .mapPan, .none:
            break
        }
    }

    /// A pan on the notch: the notch rule follows the touch from where it went down, so a move inward past
    /// the threshold shows the panel, and so does a tap.
    @objc private func handleNotchPan(_ recognizer: NSPanGestureRecognizer) {
        followNotchPan(recognizer, view: notch, region: .notch, control: notch.bounds)
    }

    /// A tap on the notch: the notch rule takes the touch in the notch, so the tap shows the panel.
    @objc private func handleNotchClick(_ recognizer: NSClickGestureRecognizer) {
        guard recognizer.state == .ended, activeStream == nil else { return }
        let point = recognizer.location(in: notch)
        var commands = notchRule.began(at: point, in: .notch)
        commands += notchRule.ended(at: point)
        send(commands)
        forget(recognizer)
    }

    /// One pan on a control the notch rule follows: the hide button, or the notch. The touch-down point
    /// decides whether the rule takes the touch at all, since only a touch that began on the control is
    /// followed, and the rule then follows it until it lifts or is cut short. A pan that moved past the
    /// threshold does nothing on lift, which is the rule's own decision.
    private func followNotchPan(
        _ recognizer: NSPanGestureRecognizer, view: NSView, region: MiniScreenRegion, control: CGRect
    ) {
        let point = recognizer.location(in: view)
        switch recognizer.state {
        case .began:
            let start = startPoint(of: recognizer, in: view)
            guard activeStream == nil, control.contains(start) else { return }
            activeStream = .ruleControlPan
            var commands = notchRule.began(at: start, in: region)
            commands += notchRule.moved(to: point)
            send(commands)
        case .changed:
            guard activeStream == .ruleControlPan else { return }
            send(notchRule.moved(to: point))
        case .ended:
            guard activeStream == .ruleControlPan else { return }
            let commands = notchRule.ended(at: point)
            activeStream = nil
            forget(recognizer)
            send(commands)
        case .cancelled, .failed:
            guard activeStream == .ruleControlPan else { return }
            activeStream = nil
            forget(recognizer)
            send(notchRule.cancelled())
        default:
            break
        }
    }

    /// The grip drag begins: the drag is measured from the touch-down point in screen coordinates, since the
    /// panel moves under the finger while the grip is dragged, and a point in view coordinates would drift
    /// with it. The width the map had then is remembered, and the first resize is sent at once.
    private func beginGripDrag(_ recognizer: NSPanGestureRecognizer, startWidth: CGFloat) {
        guard let touchX = screenX(of: recognizer) else { return }
        activeStream = .gripPan
        gripStartWidth = startWidth
        gripStartScreenX = touchX - recognizer.translation(in: strip).x
        lastResizeWidth = startWidth
        sendResize(recognizer)
    }

    /// The grip drag goes on, lifts or is cut short. Every callback of a stream that is not the one under way
    /// is ignored, so a drag of another stream leaves the grip alone. The drag ends here on lift, on a cancel
    /// or on `cancelAllTouches()`, and no projection change gets in its way: it ends the same whatever the
    /// projection has become.
    private func stepGripDrag(_ recognizer: NSPanGestureRecognizer) {
        switch recognizer.state {
        case .changed:
            sendResize(recognizer)
        case .ended:
            sendResize(recognizer)
            endGripDrag(restoringStartWidth: false)
            forget(recognizer)
        case .cancelled, .failed:
            endGripDrag(restoringStartWidth: true)
            forget(recognizer)
        default:
            break
        }
    }

    /// The map width the drag has reached, and the last `.resize` of the drag: the width `MiniScreenSizing`
    /// gives for the drag measured in screen points from the grip's touch-down x, on the display's width the
    /// projection holds now, which is why a drag goes on across projection changes. It is sent only when it
    /// differs from the width sent last, so a drag that rests sends nothing, and the width is remembered
    /// either way. With no projection at all the step sends nothing and the drag waits for its lift.
    private func sendResize(_ recognizer: NSPanGestureRecognizer) {
        guard let projection, let touchX = screenX(of: recognizer) else { return }
        let dragX = touchX - gripStartScreenX
        let width = MiniScreenSizing.widthAfterGripDrag(
            startWidth: gripStartWidth, dragX: dragX, side: side, displayWidth: projection.display.width)
        guard width != lastResizeWidth else { return }
        lastResizeWidth = width
        send([.resize(width: width)])
    }

    /// The grip drag is over: the controller is told the drag is over, after the drag's last resize, so it
    /// can save the width the map ended at. On a lift the map keeps the width the drag reached, since the
    /// lift is the drag's last word, and only when the drag is cut short, which the system or the controller
    /// does, does the map go back to the width it had when the finger went down, and then only if the drag
    /// had moved it.
    private func endGripDrag(restoringStartWidth: Bool) {
        activeStream = nil
        if restoringStartWidth, lastResizeWidth != gripStartWidth {
            send([.resize(width: gripStartWidth)])
        }
        onResizeEnded()
    }

    /// A swipe under way is cut short: the map rule cancels it, which ends a swipe it accepted, and the trail
    /// fades. Nothing is raised, and no stream is under way afterwards.
    private func cancelMapSwipe() {
        guard var rule = mapRule else { return }
        let commands = rule.cancelled()
        mapRule = rule
        map.trailEnded()
        send(commands)
    }

    /// A touch on the hide button or on the notch is dropped, which is what a new side does to it: the notch
    /// rule forgets the touch, and nothing is sent, since a touch that is cut short commands nothing. The
    /// commands it returns are always none, so the result is dropped on purpose here.
    private func dropRuleControlTouch() {
        _ = notchRule.cancelled()
    }

    /// The touch a new projection ends: a swipe on the map, measured on the projection that is going away,
    /// so it ends with the rule as it stands, before the new one is built. A grip drag is not ended here,
    /// since a drag brings in a new projection of its own on every resize it sends and goes on until it
    /// lifts. A touch on the hide button or on the notch has nothing to do with the projection.
    private func endMapSwipe() {
        guard activeStream == .mapPan else { return }
        activeStream = nil
        cancelMapSwipe()
    }

    /// A touch on the hide button or on the notch ends when the side changes, since the notch rule is built
    /// for one side and the touch was taken on another.
    private func endRuleControlTouch() {
        guard activeStream == .ruleControlPan else { return }
        activeStream = nil
        dropRuleControlTouch()
    }

    /// The map rule on the projection as it stands now: nil while there is no projection, so a touch on the
    /// map is ignored, and a rule where a movement of `BarTheme.editDragThreshold` map points is a swipe.
    private func rebuildMapRule() {
        mapRule = projection.map {
            MiniScreenTouchRule(projection: $0, threshold: BarTheme.editDragThreshold)
        }
    }

    /// The notch rule for `side`, where a movement of `BarTheme.editDragThreshold` points inward shows the
    /// panel.
    private func rebuildNotchRule() {
        notchRule = MiniScreenNotchRule(side: side, threshold: BarTheme.editDragThreshold)
    }

    /// Every command a rule returned, one at a time, in the order the rules returned them.
    private func send(_ commands: [MiniScreenCommand]) {
        for command in commands {
            onCommand(command)
        }
    }

    /// The point where the touch went down, in `view`'s coordinates: the point the recognizer reports now,
    /// less the distance it has moved. A pan's `.began` arrives after the finger has already moved a little,
    /// so the point it reports is not the touch-down point, and the rules work from the touch-down point.
    private func startPoint(of recognizer: NSPanGestureRecognizer, in view: NSView) -> CGPoint {
        let now = recognizer.location(in: view)
        let shift = recognizer.translation(in: view)
        return CGPoint(x: now.x - shift.x, y: now.y - shift.y)
    }

    /// The region of the strip that `point` lands in: the hide button, the grip, or a point of the strip that
    /// is neither, which the notch rule leaves alone.
    private func stripRegion(at point: CGPoint) -> MiniScreenRegion {
        if strip.hideFrame.contains(point) {
            return .hide
        }
        if strip.gripFrame.contains(point) {
            return .grip
        }
        return .outside
    }

    /// The screen x of the touch on the strip, or nil when the strip is in no window and there is no screen
    /// to measure the grip drag on. A point with no view is a point in window coordinates, which is what a
    /// window turns to the screen from.
    private func screenX(of recognizer: NSPanGestureRecognizer) -> CGFloat? {
        guard let window = strip.window else { return nil }
        return window.convertPoint(toScreen: recognizer.location(in: nil)).x
    }

    /// The recognizer has no stream of its own under way any more, so its direct-touch mark goes and the next
    /// stream it begins is decided by its first event alone.
    private func forget(_ recognizer: NSGestureRecognizer) {
        directStreams.remove(ObjectIdentifier(recognizer))
    }

    /// Tells the controller that a touch or a mouse press went down, and keeps its answer for the map's rules. A
    /// touch is offered to every recognizer on the panel, so one event may come more than once, and only its first
    /// offer is answered. NSTouch has no timestamp and its identity is reused, so the event's time is the key. An
    /// event without a time is always answered.
    private func noteTouchDown(eventTime: TimeInterval?) {
        if let eventTime, eventTime == answeredEventTime { return }
        answeredEventTime = eventTime
        stoppedCoastAtTouchDown = onNewTouch()
    }

    /// Whether a stream may begin with this event, which AppKit asks with the first event of every stream.
    /// The answer is always yes: every recognizer takes the streams it is offered, and the map's pan reads
    /// the marks left here. The decision is taken from the event the stream began with and from its type,
    /// since a subtype may only be read on a mouse event, and a stream whose first event is a plain mouse
    /// event is not a touch, so its mark goes here: a mouse stream is never a touch. A plain mouse press is still
    /// offered to the controller as a touch, so a press on the panel stops a coast under way, as a touch does.
    func gestureRecognizer(
        _ recognizer: NSGestureRecognizer, shouldAttemptToRecognizeWith event: NSEvent
    ) -> Bool {
        if Self.isDirect(event) {
            directStreams.insert(ObjectIdentifier(recognizer))
        } else if event.type == .leftMouseDown {
            directStreams.remove(ObjectIdentifier(recognizer))
            noteTouchDown(eventTime: event.timestamp)
        }
        return true
    }

    /// Whether a recognizer may take this touch, which AppKit asks of every touch it offers. The answer is
    /// always yes: the mark a direct touch leaves here is what the map's pan reads, so the touch's own type
    /// is enough. A direct touch also tells the controller, so a coast under way stops at once, and the controller's
    /// answer is kept for the map's rules.
    func gestureRecognizer(_ recognizer: NSGestureRecognizer, shouldReceive touch: NSTouch) -> Bool {
        if touch.type == .direct {
            directStreams.insert(ObjectIdentifier(recognizer))
            noteTouchDown(eventTime: NSApp.currentEvent?.timestamp)
        }
        return true
    }

    /// Whether a recognizer may begin its stream now, which is the gate on the map's pan. Only that one
    /// stream is held back: it begins only for a stream that began with a direct touch, and the marks the two
    /// methods above leave are how that is known. The grip, the hide button and the notch take a mouse as
    /// well as a touch, so they begin whenever AppKit offers them a stream, and a plain mouse press-and-move
    /// over the map therefore never begins a swipe.
    func gestureRecognizerShouldBegin(_ recognizer: NSGestureRecognizer) -> Bool {
        guard let mapPan = mapPanRecognizer, recognizer === mapPan else { return true }
        return directStreams.contains(ObjectIdentifier(recognizer))
    }

    /// Whether `event` is a direct touch: a touch event of its own kind, or a left mouse event whose subtype
    /// says it came from a finger. Only the subtype of a mouse event may be read, so every other kind of
    /// event is not a touch.
    private static func isDirect(_ event: NSEvent) -> Bool {
        switch event.type {
        case .directTouch:
            return true
        case .leftMouseDown, .leftMouseDragged, .leftMouseUp:
            return event.subtype == .touch
        default:
            return false
        }
    }
}
