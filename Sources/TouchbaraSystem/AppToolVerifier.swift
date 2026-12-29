import Darwin
import Foundation
import Security

/// Why the app's command tool did not pass its check. Each case is a refusal, so nothing runs (fail closed).
public enum AppToolVerificationError: Error, Equatable, Sendable {
    /// No regular file is at the path, or its signature could not be read.
    case unreadable
    /// The requirement text is one the system cannot read. A broken pin refuses every press.
    case invalidRequirement
    /// The file fails the requirement: it is unsigned, or it has another identifier or team.
    case failedCheck(OSStatus)
}

/// Checks the app's command tool against its pinned signing requirement before every run. The check follows a link to
/// the real file and returns that file's path. A run starts the returned path, so the file that is checked is the file
/// that runs, and a run never starts the link.
public protocol AppToolVerifying: Sendable {
    /// Returns the real path of the tool at `link` once that file satisfies `requirement`. Throws when it does not, or
    /// when it cannot be checked at all.
    func verifiedPath(for link: String, requirement: String) throws -> String
}

/// The live check. It reads the signature of the file with Security.framework and keeps no state, so each call checks
/// the file as it is at that moment.
public struct AppToolVerifier: AppToolVerifying {
    /// The checks that `codesign --verify --strict` makes: every architecture, and the strict rules.
    private static let flags = SecCSFlags(
        rawValue: UInt32(kSecCSCheckAllArchitectures) | UInt32(kSecCSStrictValidate))

    public init() {}

    /// The requirement that pins a tool to its identifier and its team, under Apple's developer ID chain. For Herdr's
    /// tool it is identifier dev.herdr.app with team 2W9652Q7QR. The text matches the designated requirement that
    /// `codesign -d -r-` prints for the installed app.
    ///
    /// - Parameters:
    ///   - identifier: the signing identifier the tool must carry.
    ///   - team: the team identifier the tool must carry.
    /// - Returns: the requirement text.
    public static func requirement(identifier: String, team: String) -> String {
        "identifier \"\(identifier)\" and anchor apple generic and "
            + "certificate 1[field.1.2.840.113635.100.6.2.6] /* exists */ and "
            + "certificate leaf[field.1.2.840.113635.100.6.1.13] /* exists */ and "
            + "certificate leaf[subject.OU] = \"\(team)\""
    }

    /// Resolves `link` to its real file, checks that file against `requirement`, and returns the real path.
    ///
    /// - Parameters:
    ///   - link: the path of the tool, which may be a link.
    ///   - requirement: the requirement text that the real file must satisfy.
    /// - Returns: the path of the real file, after it passes the check.
    /// - Throws: an `AppToolVerificationError` when the file is not a regular file, cannot be read, does not satisfy
    ///   the requirement, or when the requirement text cannot be read.
    public func verifiedPath(for link: String, requirement: String) throws -> String {
        let real = URL(fileURLWithPath: link).resolvingSymlinksInPath().path
        guard Self.isRegularFile(atPath: real) else {
            throw AppToolVerificationError.unreadable
        }
        var staticCode: SecStaticCode?
        guard
            SecStaticCodeCreateWithPath(URL(fileURLWithPath: real) as CFURL, [], &staticCode)
                == errSecSuccess,
            let code = staticCode
        else {
            throw AppToolVerificationError.unreadable
        }
        var pinned: SecRequirement?
        guard SecRequirementCreateWithString(requirement as CFString, [], &pinned) == errSecSuccess,
            let pin = pinned
        else {
            throw AppToolVerificationError.invalidRequirement
        }
        let status = SecStaticCodeCheckValidity(code, Self.flags, pin)
        guard status == errSecSuccess else {
            throw AppToolVerificationError.failedCheck(status)
        }
        return real
    }

    /// True when the path names a regular file: not a folder, a pipe or a device. The path has no links left in it.
    private static func isRegularFile(atPath path: String) -> Bool {
        var info = stat()
        guard stat(path, &info) == 0 else { return false }
        return (info.st_mode & S_IFMT) == S_IFREG
    }
}
