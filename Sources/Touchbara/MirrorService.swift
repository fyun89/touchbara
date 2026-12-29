import AppKit
import IOSurface
import TouchbaraCore
import TouchbaraSystem

/// The Touch Bar mirror. It turns the system's virtual Touch Bar on (saving the previous status first, through Core's
/// `MirrorController`), streams its picture, and forwards touches into it. It publishes one `State` for the bar to show.
/// Main thread only.
final class MirrorService {
    enum State: Equatable {
        case off
        case needsScreenRecording
        case waitingForPicture
        case noPicture
        case live
        case unavailable(String)
    }

    /// Every frame from the picture stream, on the main queue.
    var onFrame: ((IOSurfaceRef) -> Void)?
    private(set) var state: State = .off
    /// The last failure, for the menu. Nil after a success.
    private(set) var problem: String?

    /// How long the picture may take to arrive before the bar says there is none.
    static let pictureTimeout: TimeInterval = 3

    private let status: TouchBarStatusBridge
    private let controller: MirrorController
    private let picture = TouchBarFrameStream()
    private let touchInput: TouchInputPoster
    private var touchBarSize: CGSize?
    private var pictureTimer: Timer?

    init(
        status: TouchBarStatusBridge = TouchBarStatusBridge(),
        store: TouchBarStatusFileStore = TouchBarStatusFileStore(),
        touchInput: TouchInputPoster = TouchInputPoster()
    ) {
        self.status = status
        self.touchInput = touchInput
        controller = MirrorController(status: status, store: store)
    }

    /// Whether the mirror is on or waiting for its picture. Entering again while it is on changes nothing.
    private var isEntered: Bool {
        switch state {
        case .off, .unavailable:
            return false
        default:
            return true
        }
    }

    /// Turns the mirror on. The state says whether it is waiting for a picture, needs Screen Recording, or failed.
    func enter() {
        guard !isEntered else { return }
        if let reason = status.unavailableReason {
            return fail(reason)
        }
        // Checked before the status is changed, so a missing picture symbol never switches the system status on.
        if let reason = picture.unavailableReason {
            return fail(reason)
        }
        do {
            try controller.enter()
        } catch {
            return fail(error.touchbaraMessage)
        }
        touchBarSize = status.touchBarSize()
        guard ScreenRecordingPermission.isGranted else {
            ScreenRecordingPermission.request()
            return transition(to: .needsScreenRecording)
        }
        if let failure = picture.start(onFrame: { [weak self] surface in self?.frameArrived(surface) }) {
            // Fixed wording, symbol names and an error code, with no user data, so the log shows it as public.
            Log.app.error("\(failure.message, privacy: .public)")
            let restoreFailure = restoreSystemStatus(controller.leave)
            return fail(failure.message(restoreFailure: restoreFailure))
        }
        problem = touchInput.unavailableReason
        startPictureTimer()
        transition(to: .waitingForPicture)
    }

    /// Turns the mirror off and gives the system its previous Touch Bar status back. Safe when it is already off.
    func leave() {
        picture.stop()
        pictureTimer?.invalidate()
        pictureTimer = nil
        problem = restoreSystemStatus(controller.leave)
        transition(to: .off)
    }

    /// At launch: restores a status that a crashed run left behind.
    func recoverLeftover() {
        if let reason = status.unavailableReason {
            problem = reason
            return
        }
        problem = restoreSystemStatus(controller.recoverLeftover)
    }

    /// Forwards a touch at `viewPoint`, a point in the mirror view of size `viewSize`, into the Touch Bar.
    func touch(_ type: NSEvent.EventType, viewPoint: CGPoint, viewSize: CGSize) {
        guard state == .live, let size = touchBarSize,
            let point = TouchBarScaling.touchBarPoint(for: viewPoint, viewSize: viewSize, touchBarSize: size)
        else { return }
        do {
            try touchInput.post(type, at: point)
            problem = nil
        } catch {
            problem = error.touchbaraMessage
        }
    }

    /// A frame that arrives after the mirror was turned off is dropped, so the state cannot flip back to live.
    private func frameArrived(_ surface: IOSurfaceRef) {
        guard isEntered else { return }
        if state != .live {
            pictureTimer?.invalidate()
            pictureTimer = nil
            transition(to: .live)
        }
        onFrame?(surface)
    }

    private func startPictureTimer() {
        pictureTimer = Timer.scheduledTimer(withTimeInterval: Self.pictureTimeout, repeats: false) {
            [weak self] _ in
            self?.pictureTimedOut()
        }
    }

    private func pictureTimedOut() {
        pictureTimer = nil
        if state == .waitingForPicture {
            transition(to: .noPicture)
        }
    }

    /// Runs one restore of the system's Touch Bar status. Returns the failure text, or nil when the restore worked. A
    /// failure is logged here. The text can contain a file path, so the log keeps it private.
    private func restoreSystemStatus(_ restore: () throws -> Void) -> String? {
        do {
            try restore()
            return nil
        } catch {
            let message = error.touchbaraMessage
            Log.app.error("Restoring the Touch Bar status failed: \(message)")
            return message
        }
    }

    private func fail(_ reason: String) {
        problem = reason
        state = .unavailable(reason)
    }

    private func transition(to next: State) {
        state = next
    }
}
