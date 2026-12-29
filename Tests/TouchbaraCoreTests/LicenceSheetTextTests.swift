import Testing

@testable import TouchbaraCore

/// The text the licence sheet shows behind "View Licence": the licence notice, a blank line, then the full licence
/// text read from the copy the build puts in the app bundle. Without that copy the sheet shows the address of the full
/// text in its place. The rule is pure, so these tests need neither a window nor a bundle.
@Suite("Licence sheet text")
struct LicenceSheetTextTests {
    /// The sentence the sheet shows in place of the full licence text when the bundle holds no copy of it.
    static let addressSentence =
        "The full text of the licence is at https://www.gnu.org/licenses/agpl-3.0.txt."

    /// Input: `licenceSheetText(bundledLicence: nil)`, the case of a run from `swift run` or the tests, where the
    /// bundle holds no LICENSE file. Expected: the notice, a blank line, then the address sentence. Why: the sheet
    /// still has to say where the full licence is when there is no copy to show.
    @Test("without a bundled copy the sheet shows the notice and the address of the full text")
    func missingCopyShowsTheAddress() {
        #expect(
            AboutContent.licenceSheetText(bundledLicence: nil)
                == AboutContent.licenceText + "\n\n" + Self.addressSentence)
    }

    /// Input: `licenceSheetText(bundledLicence:)` with "" and with "  \n\t", copies that hold nothing but blank space.
    /// Expected: the notice, a blank line, then the address sentence, the same as for a missing copy. Why: an empty
    /// file is a broken copy, and a blank licence under the notice would look like the licence is missing.
    @Test("a blank bundled copy counts as missing")
    func blankCopyCountsAsMissing() {
        for blank in ["", "  \n\t"] {
            #expect(
                AboutContent.licenceSheetText(bundledLicence: blank)
                    == AboutContent.licenceText + "\n\n" + Self.addressSentence)
        }
    }

    /// Input: `licenceSheetText(bundledLicence:)` with a copy of "FULL LICENCE\nline two\n". Expected: the notice, a
    /// blank line, then exactly that copy. Why: the sheet shows the licence a recipient gets, word for word, with
    /// nothing trimmed out of it.
    @Test("a bundled copy follows the notice word for word")
    func bundledCopyFollowsTheNotice() {
        let copy = "FULL LICENCE\nline two\n"
        #expect(
            AboutContent.licenceSheetText(bundledLicence: copy) == AboutContent.licenceText + "\n\n" + copy)
    }

    /// Input: a copy whose first line starts with spaces, as the title line of the official text does. Expected: the
    /// sheet keeps those spaces. Why: trimming the copy would change the text the recipient reads, so the file is
    /// shown as it is and only the notice is written by the app.
    @Test("a bundled copy keeps the leading spaces of its first line")
    func bundledCopyKeepsLeadingSpaces() {
        let copy = "                    GNU AFFERO GENERAL PUBLIC LICENSE\n"
        #expect(AboutContent.licenceSheetText(bundledLicence: copy).hasSuffix("\n\n" + copy))
    }

    /// Input: `licenceSheetText(bundledLicence:)` with any copy, here "FULL". Expected: the text starts with the notice
    /// and a blank line. Why: the reader meets the program, the copyright and the version before the full text.
    @Test("the notice comes before the full text")
    func noticeComesFirst() {
        #expect(
            AboutContent.licenceSheetText(bundledLicence: "FULL").hasPrefix(AboutContent.licenceText + "\n\n")
        )
    }

    /// Input: `licenceText`. Expected: text that names "version 3 of the GNU Affero General Public License" and holds
    /// neither "any later version" nor "at your option". Why: the program is licensed under AGPL-3.0-only, so the
    /// notice must name version 3 and must not offer any version after it.
    @Test("the notice names version 3 and never offers a later version")
    func noticeNamesVersionThreeOnly() {
        #expect(AboutContent.licenceText.contains("version 3 of the GNU Affero General Public License"))
        #expect(!AboutContent.licenceText.contains("any later version"))
        #expect(!AboutContent.licenceText.contains("at your option"))
    }

    /// Input: `fullLicenceAddress`. Expected: "https://www.gnu.org/licenses/agpl-3.0.txt". Why: the sheet names this
    /// address when it has no copy of the licence, and it is the GNU copy of the text the bundled file holds.
    @Test("the full licence address is the GNU copy of the AGPL-3.0 text")
    func fullLicenceAddressIsTheGNUCopy() {
        #expect(AboutContent.fullLicenceAddress == "https://www.gnu.org/licenses/agpl-3.0.txt")
    }

    /// Input: the sheet text with no copy, and with a copy. Expected: each text starts with the notice, and not one
    /// character is an em-dash (U+2014). Why: the house rule keeps em-dashes out of every word the app shows, and the
    /// check only means something when it runs on the real text.
    @Test("the sheet text holds no em-dash with or without a copy")
    func sheetTextHoldsNoEmDash() {
        let emDash: Character = "\u{2014}"
        for text in [
            AboutContent.licenceSheetText(bundledLicence: nil),
            AboutContent.licenceSheetText(bundledLicence: "FULL")
        ] {
            #expect(text.hasPrefix(AboutContent.licenceText))
            #expect(!text.contains(emDash))
        }
    }
}
