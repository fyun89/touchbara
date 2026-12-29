import Foundation
import Testing
import TouchbaraCore

@testable import TouchbaraSystem

/// The check of the app's command tool before a run. Each test names its input, what is expected and why. Planted files
/// and links live in a fresh folder per test. The system tools are read for their signature and never run.
@Suite("The app's command tool passes its signing check before a run")
struct AppToolVerifierTests {
    /// The requirement that pins Herdr's tool: its identifier and its team, under Apple's developer ID chain.
    private let herdrRequirement = AppToolVerifier.requirement(
        identifier: "dev.herdr.app", team: "2W9652Q7QR")

    /// The requirement that a system tool satisfies: its identifier, under Apple's anchor. No team is set on it.
    private let trueRequirement = "identifier \"com.apple.true\" and anchor apple"

    /// Input: the pin text built for Herdr's identifier and team. Expected: the text is the designated requirement that
    /// `codesign -d -r-` prints for the installed Herdr tool. Why: the pin must match the signed tool, or every press
    /// would be refused. This test records the text that was read from the tool.
    @Test("the Herdr pin is the designated requirement the installed tool carries")
    func herdrPinIsTheDesignatedRequirement() {
        let designated =
            "identifier \"dev.herdr.app\" and anchor apple generic and "
            + "certificate 1[field.1.2.840.113635.100.6.2.6] /* exists */ and "
            + "certificate leaf[field.1.2.840.113635.100.6.1.13] /* exists */ and "
            + "certificate leaf[subject.OU] = \"2W9652Q7QR\""
        #expect(herdrRequirement == designated)
    }

    /// Input: a planted file with a #! line and no signature, checked under the Herdr pin. Expected: the check refuses
    /// it. Why: an unsigned file has nothing to match the pin, so it must never run as the app's tool.
    @Test("an unsigned planted file is refused")
    func unsignedPlantedFileIsRefused() throws {
        try withTemporaryDirectory { folder in
            let planted = try writeScript("#!/bin/sh\nexit 0\n", named: "herdr-app", in: folder)
            #expect(refusal(of: planted.path, under: herdrRequirement) == .failedCheck(errSecCSUnsigned))
        }
    }

    /// Input: the same planted file, checked under the Herdr pin. Expected: the refusal is a failed check, not an
    /// invalid requirement. Why: the pin text must parse for the check to mean anything. A refusal that blamed the text
    /// would hide a broken pin behind a planted file.
    @Test("the Herdr pin text parses, so an unsigned file fails the check rather than the pin")
    func herdrPinParsesForAnUnsignedFile() throws {
        try withTemporaryDirectory { folder in
            let planted = try writeScript("#!/bin/sh\nexit 0\n", named: "herdr-app", in: folder)
            let error = try #require(refusal(of: planted.path, under: herdrRequirement))
            #expect(error.isFailedCheck)
        }
    }

    /// Input: a copy of /usr/bin/true, which carries Apple's signature with the identifier com.apple.true, checked
    /// under the Herdr pin. Expected: the check fails on the requirement. Why: the pin names the identifier, so a copy
    /// of an Apple tool, which is validly signed, is still not Herdr's tool.
    @Test("a copy of an Apple system tool is refused by the identifier pin")
    func copyOfAppleToolIsRefusedByTheIdentifierPin() throws {
        try withTemporaryDirectory { folder in
            let copy = folder.appending(path: "herdr-app").path
            try FileManager.default.copyItem(atPath: "/usr/bin/true", toPath: copy)
            #expect(refusal(of: copy, under: herdrRequirement) == .failedCheck(errSecCSReqFailed))
        }
    }

    /// Input: a link to the planted unsigned file, checked under the Herdr pin. Expected: the check refuses it. Why:
    /// the check follows the link to the real file, so a link cannot make an unsigned file pass.
    @Test("a link to a refused file is refused")
    func linkToRefusedFileIsRefused() throws {
        try withTemporaryDirectory { folder in
            let planted = try writeScript("#!/bin/sh\nexit 0\n", named: "planted", in: folder)
            let link = folder.appending(path: "herdr-app").path
            try FileManager.default.createSymbolicLink(atPath: link, withDestinationPath: planted.path)
            #expect(refusal(of: link, under: herdrRequirement) != nil)
        }
    }

    /// Input: a path with no file at it, checked under the Herdr pin. Expected: the refusal is unreadable. Why: a
    /// missing tool is refused, never guessed at, and the refusal says the file could not be read.
    @Test("a missing path is refused as unreadable")
    func missingPathIsRefusedAsUnreadable() throws {
        try withTemporaryDirectory { folder in
            let missing = folder.appending(path: "herdr-app").path
            #expect(refusal(of: missing, under: herdrRequirement) == .unreadable)
        }
    }

    /// Input: a folder, not a file, checked under the Herdr pin. Expected: the refusal is unreadable. Why: a folder can
    /// be a bundle with a valid signature, but the app's tool is a file, so a folder is never accepted as the tool.
    @Test("a folder is refused as unreadable, since the tool must be a file")
    func folderIsRefusedAsUnreadable() throws {
        try withTemporaryDirectory { folder in
            #expect(refusal(of: folder.path, under: herdrRequirement) == .unreadable)
        }
    }

    /// Input: a link to /usr/bin/true, checked under the requirement of its identifier, com.apple.true. Expected: the
    /// check passes and returns the path of the real file, /usr/bin/true. Why: the path returned is the one a run
    /// starts, so a run never starts the link itself.
    @Test("a link to a system tool passes its own identifier and returns the real file, not the link")
    func linkReturnsTheResolvedRealFile() throws {
        try withTemporaryDirectory { folder in
            let link = folder.appending(path: "true-link").path
            try FileManager.default.createSymbolicLink(atPath: link, withDestinationPath: "/usr/bin/true")
            let verified = try AppToolVerifier().verifiedPath(for: link, requirement: trueRequirement)
            #expect(verified == "/usr/bin/true")
            #expect(verified != link)
        }
    }

    /// Input: /usr/bin/true checked under a requirement text the system cannot parse. Expected: the refusal is an
    /// invalid requirement. Why: a broken pin must refuse every press, and it must say so rather than pass.
    @Test("a requirement text the system cannot parse is refused as an invalid requirement")
    func unparsableRequirementIsRefused() {
        let error = refusal(of: "/usr/bin/true", under: "identifier \"unterminated")
        #expect(error == .invalidRequirement)
    }

    /// Input: a link first pointing at /usr/bin/true, which passes, then re-pointed at the planted unsigned file,
    /// checked again. Expected: the second check refuses the file. Why: each press checks the file again and nothing
    /// is kept from the first check, so a link changed after a good check is refused on the next press.
    @Test("each check reads the link again, so a link repointed to a planted file is refused")
    func checkIsNeverCached() throws {
        try withTemporaryDirectory { folder in
            let link = folder.appending(path: "herdr-app").path
            try FileManager.default.createSymbolicLink(atPath: link, withDestinationPath: "/usr/bin/true")
            #expect(
                try AppToolVerifier().verifiedPath(for: link, requirement: trueRequirement) == "/usr/bin/true"
            )
            try FileManager.default.removeItem(atPath: link)
            let planted = try writeScript("#!/bin/sh\nexit 0\n", named: "planted", in: folder)
            try FileManager.default.createSymbolicLink(atPath: link, withDestinationPath: planted.path)
            #expect(refusal(of: link, under: trueRequirement) != nil)
        }
    }
}

/// The refusal a check gives for `link` under `requirement`, or nil when the check passes. An error that is not a
/// refusal is recorded as an issue, so a test never passes on an unexpected error.
private func refusal(of link: String, under requirement: String) -> AppToolVerificationError? {
    do {
        _ = try AppToolVerifier().verifiedPath(for: link, requirement: requirement)
        return nil
    } catch let error as AppToolVerificationError {
        return error
    } catch {
        Issue.record("the check threw something other than a refusal: \(error)")
        return nil
    }
}

extension AppToolVerificationError {
    /// True when the check ran and the file failed it. A missing file or a bad requirement is not a failed check.
    fileprivate var isFailedCheck: Bool {
        if case .failedCheck = self { return true }
        return false
    }
}
