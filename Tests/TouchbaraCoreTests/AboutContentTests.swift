import Foundation
import Testing

@testable import TouchbaraCore

/// The words of the General tab that talk about the app itself: the version line at the top of the
/// tab, the licence and warranty lines of the About group, the "Coming soon" words beside the disabled
/// buttons, and the licence notice and full licence text behind "View Licence". Every test compares whole
/// strings, so the wording of the window only changes here on purpose.
@Suite("About content")
struct AboutContentTests {
    /// The em-dash that the house rules keep out of the code, the comments and every word of the app.
    static let emDash: Character = "\u{2014}"

    /// Input: `versionLine(shortVersion: "0.1.0", build: "1")`, the two parts a released app has. Expected:
    /// "Version 0.1.0 (1)". Why: this is the version line the General tab shows at its top, and
    /// the build number in brackets is what tells two releases of the same version apart.
    @Test("the two parts give the version and the build in brackets")
    func bothParts() {
        #expect(AboutContent.versionLine(shortVersion: "0.1.0", build: "1") == "Version 0.1.0 (1)")
    }

    /// Input: `versionLine(shortVersion: "0.1.0", build: nil)`. Expected: "Version 0.1.0" with no brackets
    /// at all. Why: a build that was never numbered still has a version, and naming it alone says more than
    /// leaving the line empty or showing an empty pair of brackets.
    @Test("only the short version leaves out the brackets")
    func onlyShortVersion() {
        #expect(AboutContent.versionLine(shortVersion: "0.1.0", build: nil) == "Version 0.1.0")
    }

    /// Input: `versionLine(shortVersion: nil, build: "1")`. Expected: "Build 1". Why: "Version" with nothing
    /// behind it reads as a broken sentence, so a run that only carries a build number says what that number
    /// is instead.
    @Test("only the build says Build and then the number")
    func onlyBuild() {
        #expect(AboutContent.versionLine(shortVersion: nil, build: "1") == "Build 1")
    }

    /// Input: `versionLine(shortVersion: nil, build: nil)`. Expected: "Development build". Why: a run from
    /// the source carries neither number, and the line has to say that rather than show an empty label next
    /// to the app name.
    @Test("neither part gives the development build line")
    func neitherPart() {
        #expect(AboutContent.versionLine(shortVersion: nil, build: nil) == "Development build")
    }

    /// Input: `versionLine(shortVersion: "", build: "1")`, an empty short version beside a real build.
    /// Expected: "Build 1", the same line as when the short version is nil. Why: an unreadable bundle key
    /// arrives as an empty string, and a hole where the version belongs would read as a bug in the window.
    @Test("an empty short version counts as missing")
    func emptyShortVersionCountsAsMissing() {
        #expect(AboutContent.versionLine(shortVersion: "", build: "1") == "Build 1")
    }

    /// Input: `versionLine(shortVersion: "0.1.0", build: "")`, a real version beside an empty build.
    /// Expected: "Version 0.1.0" with no trailing space and no empty brackets. Why: the same rule for the
    /// second part, so neither empty part leaves punctuation of a missing number behind.
    @Test("an empty build counts as missing")
    func emptyBuildCountsAsMissing() {
        #expect(AboutContent.versionLine(shortVersion: "0.1.0", build: "") == "Version 0.1.0")
    }

    /// Input: `versionLine(shortVersion: "", build: "")`, both parts empty. Expected: "Development build".
    /// Why: empty text and a missing part mean the same thing here, and two empties have to land on the
    /// same line as two nils.
    @Test("two empty parts give the development build line")
    func bothPartsEmpty() {
        #expect(AboutContent.versionLine(shortVersion: "", build: "") == "Development build")
    }

    /// Input: `licenceLine`. Expected: "AGPL-3.0-only licence. \u{00A9} Touchbara contributors.". Why: the licence
    /// was changed to AGPL-3.0-only, replacing the MIT licence, and the holder stays the
    /// contributors. The copyright sign is written as an escape so the source holds one encoding only.
    @Test("the licence line names AGPL-3.0-only and the contributors")
    func licenceLine() {
        #expect(AboutContent.licenceLine == "AGPL-3.0-only licence. \u{00A9} Touchbara contributors.")
    }

    /// Input: `warrantyLine`. Expected: "Provided as is, without warranty of any kind.". Why: this is the
    /// plain no-liability line the About group asks for, in the words a user reads rather than the
    /// whole capitalised paragraph of the licence.
    @Test("the warranty line is the plain no-liability sentence")
    func warrantyLine() {
        #expect(AboutContent.warrantyLine == "Provided as is, without warranty of any kind.")
    }

    /// Input: `comingSoon`. Expected: "Coming soon". Why: the disabled Updates button shows these words beside it, so
    /// the state is not told by dimming alone.
    @Test("the coming soon words are Coming soon")
    func comingSoon() {
        #expect(AboutContent.comingSoon == "Coming soon")
    }

    /// Input: `licenceText`. Expected: text that starts with the line "Touchbara". Why: the notice opens with the name
    /// of the program, which is the first thing a reader of the licence sheet looks for.
    @Test("the licence text starts with the name of the program")
    func licenceTextStarts() {
        #expect(AboutContent.licenceText.hasPrefix("Touchbara\n"))
    }

    /// Input: `licenceText`. Expected: text that holds "Copyright (c) 2026 Touchbara contributors". Why: the
    /// copyright line names the holder and the year, which is what the licence needs to
    /// be about this project.
    @Test("the licence text holds the copyright line of the contributors")
    func licenceTextHoldsTheCopyrightLine() {
        #expect(AboutContent.licenceText.contains("Copyright (c) 2026 Touchbara contributors"))
    }

    /// Input: `licenceText`. Expected: text that holds "This program is free software: you can redistribute it
    /// and/or modify it". Why: the opening of the free software paragraph gives the user the right to redistribute
    /// and change the program, so it cannot be missing from the notice.
    @Test("the licence text holds the opening of the free software paragraph")
    func licenceTextHoldsThePermissionParagraph() {
        let opening = "This program is free software: you can redistribute it and/or modify it"
        #expect(AboutContent.licenceText.contains(opening))
    }

    /// Input: `licenceText`. Expected: text that holds "under the terms of version 3 of the GNU Affero General
    /// Public License". Why: the notice names the one version the program is licensed under, so a reader sees that
    /// the licence is version 3 and no later version.
    @Test("the licence text names version 3 of the licence")
    func licenceTextNamesVersionThree() {
        let version = "under the terms of version 3 of the GNU Affero General Public License"
        #expect(AboutContent.licenceText.contains(version))
    }

    /// Input: `licenceText`. Expected: text that holds "but WITHOUT ANY WARRANTY". Why: the no-warranty sentence is
    /// the reason the program is free to give away, and a notice without it would not be the standard GNU notice the
    /// project ships.
    @Test("the licence text holds the disclaimer")
    func licenceTextHoldsTheDisclaimer() {
        #expect(AboutContent.licenceText.contains("but WITHOUT ANY WARRANTY"))
    }

    /// Input: `licenceText`. Expected: text that ends with "<https://www.gnu.org/licenses/>.". Why: the notice ends
    /// by saying where the full licence is, so the text never stops in the middle of a sentence.
    @Test("the licence text ends with the address of the GNU licences")
    func licenceTextEnds() {
        #expect(AboutContent.licenceText.hasSuffix("<https://www.gnu.org/licenses/>."))
    }

    /// Input: the two version lines, the licence line, the warranty line, "Coming soon" and every line of
    /// the licence text, split into its lines. Expected: not one of those lines holds an em-dash (U+2014).
    /// Why: the house rule is no em-dash anywhere, and these words reach the user exactly as stored here.
    @Test("no line of any About string holds an em-dash")
    func noAboutStringHoldsAnEmDash() {
        let strings = [
            AboutContent.versionLine(shortVersion: "0.1.0", build: "1"),
            AboutContent.versionLine(shortVersion: nil, build: nil),
            AboutContent.licenceLine,
            AboutContent.warrantyLine,
            AboutContent.comingSoon,
            AboutContent.licenceText
        ]
        let lines = strings.flatMap { $0.split(separator: "\n", omittingEmptySubsequences: false) }
        #expect(lines.allSatisfy { !$0.contains(Self.emDash) })
    }

    /// Input: `sourceCodeTitle`. Expected: "Source Code on GitHub". Why: the button that opens the project on GitHub is
    /// titled with what it opens, so the window and VoiceOver read the same words.
    @Test("the source code button is titled Source Code on GitHub")
    func sourceCodeTitle() {
        #expect(AboutContent.sourceCodeTitle == "Source Code on GitHub")
    }

    /// Input: `sourceCodeAddress`. Expected: "https://github.com/fyun89/touchbara". Why: the button opens the page of
    /// the public repository in the default browser, so the address is the one a reader of the project would open.
    @Test("the source code button opens the project page on GitHub")
    func sourceCodeAddress() {
        #expect(AboutContent.sourceCodeAddress == "https://github.com/fyun89/touchbara")
    }

    /// Input: `sourceCodeTitle` and `sourceCodeAddress`. Expected: neither holds an em-dash (U+2014). Why: the house
    /// rule is no em-dash anywhere, and the title reaches the user exactly as it is stored here.
    @Test("no source code string holds an em-dash")
    func noSourceCodeStringHoldsAnEmDash() {
        let strings = [AboutContent.sourceCodeTitle, AboutContent.sourceCodeAddress]
        #expect(strings.allSatisfy { !$0.contains(Self.emDash) })
    }

    /// Input: `buyACoffeeTitle`. Expected: "Buy Felix a coffee". Why: the support button is titled with what it opens,
    /// so the window and VoiceOver read the same words, for a reader who wants to buy the author a coffee.
    @Test("the support button is titled Buy Felix a coffee")
    func buyACoffeeTitle() {
        #expect(AboutContent.buyACoffeeTitle == "Buy Felix a coffee")
    }

    /// Input: `buyACoffeeAddress`. Expected: "https://buymeacoffee.com/touchbara". Why: the button opens the support
    /// page on Buy Me a Coffee in the default browser, so the address is the page a reader would open by hand.
    @Test("the support button opens the Buy Me a Coffee page")
    func buyACoffeeAddress() {
        #expect(AboutContent.buyACoffeeAddress == "https://buymeacoffee.com/touchbara")
    }

    /// Input: `buyACoffeeAddress`, read as a URL. Expected: an https link whose host is buymeacoffee.com. Why: the
    /// button hands the address to the browser only when it reads as a link, so a broken address would fail in the
    /// app and not in this test; the check catches it here first.
    @Test("the support address reads as an https link to buymeacoffee.com")
    func buyACoffeeAddressReadsAsALink() throws {
        let url = try #require(URL(string: AboutContent.buyACoffeeAddress))
        #expect(url.scheme == "https")
        #expect(url.host == "buymeacoffee.com")
    }

    /// Input: `buyACoffeeTitle` and `buyACoffeeAddress`. Expected: neither holds an em-dash (U+2014). Why: the house
    /// rule is no em-dash anywhere, and the title reaches the user exactly as it is stored here.
    @Test("no support button string holds an em-dash")
    func noBuyACoffeeStringHoldsAnEmDash() {
        let strings = [AboutContent.buyACoffeeTitle, AboutContent.buyACoffeeAddress]
        #expect(strings.allSatisfy { !$0.contains(Self.emDash) })
    }
}
