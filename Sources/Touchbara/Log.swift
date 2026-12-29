import Foundation
import TouchbaraSystem
import os

/// The app's log channel. Errors the user must act on also appear in the status menu.
enum Log {
    static let app = Logger(subsystem: "dev.touchbara.app", category: "app")
}

extension Error {
    /// The text shown to the user for this error. System errors describe themselves, other errors use their
    /// system text.
    var touchbaraMessage: String {
        if let systemError = self as? SystemError {
            return systemError.description
        }
        return localizedDescription
    }
}
