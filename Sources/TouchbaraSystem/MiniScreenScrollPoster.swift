import CoreGraphics

/// The phases of a scroll gesture, numbered as CoreGraphics numbers them: began 1, changed 2, ended 4.
enum MiniScreenScrollPhase: Int64 {
    case began = 1
    case changed = 2
    case ended = 4
}

/// The phases of the momentum coast after a flick, numbered as CoreGraphics numbers them: begin 1, continue 2, end 3.
enum MiniScreenMomentumPhase: Int64 {
    case begin = 1
    case continued = 2
    case ended = 3
}

/// Receives the events a poster builds. The app passes `CGEventSink`; tests pass a fake that records them.
public protocol EventSink {
    func post(_ event: CGEvent)
}

/// Posts each event through the HID event tap, the tap that also carries the keyboard's events.
public struct CGEventSink: EventSink {
    public init() {}

    public func post(_ event: CGEvent) {
        event.post(tap: .cghidEventTap)
    }
}

/// Builds and posts the events of one mini screen swipe and of its coast: a pointer move onto the spot, the scroll phases
/// there, and after a flick the momentum phases. Each scroll is a continuous pixel scroll that carries both axes in one
/// event: the vertical part on the first wheel, the horizontal part on the second. Every event carries `userDataMark`,
/// and every location is the spot in whole points, so the move, the scrolls and the coast use one point.
final class MiniScreenScrollPoster {
    /// The user-data value on every event this poster builds, "TMAP" in ASCII. The map and the notch ignore
    /// events that carry it, so a swipe does not feed back into the mini screen.
    static let userDataMark: Int64 = 0x544D_4150

    private let sink: any EventSink

    init(sink: any EventSink = CGEventSink()) {
        self.sink = sink
    }

    /// Posts a mouse-moved event that puts the pointer on `spot`, rounded to whole points.
    ///
    /// - Throws: `SystemError.refused` for a spot that is not finite, and then nothing is posted.
    func movePointer(to spot: CGPoint) throws {
        sink.post(try Self.pointerMoveEvent(at: spot))
    }

    /// Posts one phase of a vertical scroll at `spot`. `pixels` is the vertical distance; its sign sets the
    /// direction of the scroll.
    ///
    /// - Throws: `SystemError.refused` for a spot that is not finite, and then nothing is posted.
    func postScroll(_ phase: MiniScreenScrollPhase, pixels: Int32, at spot: CGPoint) throws {
        sink.post(try Self.scrollEvent(phase, pixels: pixels, at: spot))
    }

    /// The mouse-moved event that puts the pointer on `spot`, built and not posted. A move presses no button:
    /// the initializer asks for one, so the left button is named and the event is still only a move.
    static func pointerMoveEvent(at spot: CGPoint) throws -> CGEvent {
        let location = try wholePoints(spot)
        guard
            let event = CGEvent(
                mouseEventSource: nil, mouseType: .mouseMoved, mouseCursorPosition: location,
                mouseButton: .left)
        else {
            throw SystemError.failed("Creating a pointer move")
        }
        event.setIntegerValueField(.eventSourceUserData, value: userDataMark)
        return event
    }

    /// The vertical scroll event for one phase, built and not posted. Its horizontal part is zero. Its location is the
    /// spot in whole points.
    static func scrollEvent(_ phase: MiniScreenScrollPhase, pixels: Int32, at spot: CGPoint) throws -> CGEvent
    {
        try scrollEvent(phase, deltaX: 0, deltaY: pixels, at: spot)
    }

    /// The scroll event for one phase with both axes in one event, built and not posted. `deltaY` is the vertical part
    /// and `deltaX` the horizontal part, both in whole pixels. Its location is the spot in whole points.
    static func scrollEvent(
        _ phase: MiniScreenScrollPhase, deltaX: Int32, deltaY: Int32, at spot: CGPoint
    ) throws -> CGEvent {
        let event = try wheelEvent(deltaX: deltaX, deltaY: deltaY, at: spot)
        event.setIntegerValueField(.scrollWheelEventScrollPhase, value: phase.rawValue)
        return event
    }

    /// The momentum event for one phase of a coast, built and not posted. It carries the same wheel values as a scroll
    /// and the momentum phase in place of the scroll phase, because a coast follows a lift and has no scroll phase.
    /// Its location is the spot in whole points.
    static func momentumEvent(
        _ phase: MiniScreenMomentumPhase, deltaX: Int32, deltaY: Int32, at spot: CGPoint
    ) throws -> CGEvent {
        let event = try wheelEvent(deltaX: deltaX, deltaY: deltaY, at: spot)
        event.setIntegerValueField(.scrollWheelEventMomentumPhase, value: phase.rawValue)
        return event
    }

    /// The wheel event that carries both axes, with the fields that every scroll and momentum event shares: continuous,
    /// the user-data mark and the location. Built and not posted.
    private static func wheelEvent(deltaX: Int32, deltaY: Int32, at spot: CGPoint) throws -> CGEvent {
        let location = try wholePoints(spot)
        guard
            let event = CGEvent(
                scrollWheelEvent2Source: nil, units: .pixel, wheelCount: 2, wheel1: deltaY, wheel2: deltaX,
                wheel3: 0)
        else {
            throw SystemError.failed("Creating a scroll event")
        }
        event.setIntegerValueField(.scrollWheelEventIsContinuous, value: 1)
        event.setIntegerValueField(.eventSourceUserData, value: userDataMark)
        event.location = location
        return event
    }

    /// The spot rounded to whole points.
    ///
    /// - Throws: `SystemError.refused` when either coordinate is not finite.
    static func wholePoints(_ spot: CGPoint) throws -> CGPoint {
        guard spot.x.isFinite, spot.y.isFinite else {
            throw SystemError.refused("The pointer spot is not a point on the screen, so nothing is sent")
        }
        return CGPoint(x: spot.x.rounded(), y: spot.y.rounded())
    }
}
