import AppKit
import CoreGraphics
import TouchbaraCore
import TouchbaraSystem

/// Shows the swipe's dot through `MiniScreenDotWindow`. The session and the router work in top-left global points, and
/// the dot window takes AppKit's bottom-left points, so each point is converted on the way through `BarGeometry`.
/// Main thread only.
final class MiniScreenDotPresenter: MiniScreenDotDisplaying {
    private let dot = MiniScreenDotWindow.make()

    /// The dot's window number, which the mini screen counts as click-through when it reads the window list.
    var windowNumber: CGWindowID? {
        CGWindowID(exactly: dot.windowNumber)
    }

    func begin(displayFrame: CGRect) {
        dot.begin(onScreen: BarGeometry.appKitFrame(for: displayFrame))
    }

    func follow(at centre: CGPoint) {
        dot.follow(at: BarGeometry.appKitFrame(for: CGRect(origin: centre, size: .zero)).origin)
    }

    func finish() {
        dot.finish()
    }

    func cancel() {
        dot.cancel()
    }
}
