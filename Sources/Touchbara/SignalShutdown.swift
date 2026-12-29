import Dispatch
import Foundation

/// Runs a handler when SIGINT, SIGTERM or SIGHUP arrives (SIGHUP when the Terminal window that started the app closes).
/// The default action of each signal is ignored first, so the process does not end before the handler has restored the
/// Dock and the Touch Bar. A dispatch source receives the signals on the main queue, where it is safe to call AppKit and
/// the restore code. Main thread only.
final class SignalShutdown {
    private var sources: [DispatchSourceSignal] = []

    func install(_ handler: @escaping () -> Void) {
        for number in [SIGINT, SIGTERM, SIGHUP] {
            _ = signal(number, SIG_IGN)
            let source = DispatchSource.makeSignalSource(signal: number, queue: .main)
            source.setEventHandler(handler: handler)
            source.resume()
            sources.append(source)
        }
    }
}
