import CryptoKit
import Foundation
import TouchbaraCore

/// The fingerprint of a macro button: the SHA-256 of its canonical form, as 64 lowercase hex digits. An approval
/// stores this text, and the press compares it with the fingerprint of the action as it is now.
public enum MacroFingerprint {
    /// The SHA-256 of `bytes`, as 64 lowercase hex digits.
    public static func sha256Hex(_ bytes: Data) -> String {
        SHA256.hash(data: bytes).map { String(format: "%02x", $0) }.joined()
    }

    /// The fingerprint of `action` for the Works in list `worksIn`: the SHA-256 of its canonical bytes.
    public static func digest(of action: BarAction, worksIn: [String]) -> String {
        sha256Hex(MacroCanonicalForm.bytes(of: action, worksIn: worksIn))
    }
}
