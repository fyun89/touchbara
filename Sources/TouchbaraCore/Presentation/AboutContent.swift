import Foundation

/// The words of the General tab that talk about the app itself: the version line at the top of the
/// tab, the licence and warranty lines of the About group, the words beside the buttons whose feature is
/// not ready yet, the licence notice and the rule for the full licence text behind "View Licence", and the
/// titles and addresses of the "Source Code on GitHub" and "Buy Felix a coffee" buttons. They are held here so the
/// wording of the window changes in one file, and so a test can compare whole strings without opening a window.
public enum AboutContent {
    /// The line at the top of the General tab, from `CFBundleShortVersionString` and `CFBundleVersion`. A
    /// part that is missing is left out of the line, so the line never shows a hole where a number belongs.
    ///
    /// - Parameters:
    ///   - shortVersion: the version of the app, or nil when the bundle has none.
    ///   - build: the build number of the app, or nil when the bundle has none.
    /// - Returns: "Version 0.1.0 (1)" when both parts are there, "Version 0.1.0" for the version alone,
    ///   "Build 1" for the build alone, and "Development build" when neither part is there.
    public static func versionLine(shortVersion: String?, build: String?) -> String {
        let version = Self.part(shortVersion)
        let number = Self.part(build)
        guard !version.isEmpty else {
            return number.isEmpty ? developmentBuild : "Build \(number)"
        }
        guard !number.isEmpty else {
            return "Version \(version)"
        }
        return "Version \(version) (\(number))"
    }

    /// The licence line of the About group: the licence and the holder. The licence is AGPL-3.0-only, the licence
    /// chosen in place of the MIT licence. The copyright sign is written as an escape, so the
    /// source holds one encoding only.
    public static let licenceLine = "AGPL-3.0-only licence. \u{00A9} Touchbara contributors."

    /// The plain no-liability line of the About group: the substance of the licence's warranty disclaimer, in the
    /// words a user reads rather than the capitalised paragraph of the licence text.
    public static let warrantyLine = "Provided as is, without warranty of any kind."

    /// The words beside a button that is disabled until its feature exists, so the state is not told by dimming alone.
    public static let comingSoon = "Coming soon"

    /// The title of the About button that opens the project's page on GitHub. The window and VoiceOver both read
    /// these words, so the button is named for what it opens.
    public static let sourceCodeTitle = "Source Code on GitHub"

    /// The address of the project's page on GitHub. The "Source Code on GitHub" button opens it in the default
    /// browser.
    public static let sourceCodeAddress = "https://github.com/fyun89/touchbara"

    /// The title of the support button that opens the page where a reader can buy Felix a coffee. The window and
    /// VoiceOver both read these words, so the button is named for what it opens.
    public static let buyACoffeeTitle = "Buy Felix a coffee"

    /// The address of the support page on Buy Me a Coffee. The "Buy Felix a coffee" button opens it in the default
    /// browser.
    public static let buyACoffeeAddress = "https://buymeacoffee.com/touchbara"

    /// The licence notice behind "View Licence", in the standard GNU short form for version 3 only: the program
    /// name, the copyright line, the sentence that gives the licence, the no-warranty sentence and the sentence that
    /// says where the full licence is. The paragraphs are separate lines of the text, with a blank line between them.
    /// The full licence text is not in the source: the sheet reads it from the copy the build puts in the app bundle.
    public static let licenceText: String = [
        "Touchbara",
        "Copyright (c) 2026 Touchbara contributors",
        "",
        freeSoftwareParagraph,
        "",
        warrantyParagraph,
        "",
        receiptParagraph
    ].joined(separator: "\n")

    /// The address of the full licence text, the GNU copy of the AGPL-3.0 text. The sheet names it when the app
    /// bundle holds no copy of the licence file, as in a run from `swift run`.
    public static let fullLicenceAddress = "https://www.gnu.org/licenses/agpl-3.0.txt"

    /// The text the licence sheet shows: the notice, a blank line, then the full licence text as the bundle holds
    /// it. A missing copy, or one that holds only blank space, gives the sentence that names `fullLicenceAddress`
    /// in its place, so the sheet always says where the full licence is.
    ///
    /// - Parameter bundledLicence: the text of the `LICENSE` file in the app bundle, or nil when there is none.
    /// - Returns: the notice and a blank line, then the bundled text exactly as the file holds it, or the address
    ///   sentence when there is no bundled text.
    public static func licenceSheetText(bundledLicence: String?) -> String {
        guard let bundled = bundledLicence, bundled.contains(where: { !$0.isWhitespace }) else {
            return licenceText + "\n\n" + "The full text of the licence is at \(fullLicenceAddress)."
        }
        return licenceText + "\n\n" + bundled
    }

    /// The line a run from the source shows, because a bundle built without a release holds neither a
    /// version nor a build number.
    private static let developmentBuild = "Development build"

    /// The paragraph that gives the right to redistribute and change the program under the licence. It is kept in
    /// several source lines joined with `+` so that no source line passes the line length.
    private static let freeSoftwareParagraph =
        "This program is free software: you can redistribute it and/or modify it under the terms "
        + "of version 3 of the GNU Affero General Public License, "
        + "as published by the Free Software Foundation."

    /// The no-warranty paragraph of the standard GNU notice.
    private static let warrantyParagraph =
        "This program is distributed in the hope that it will be useful, but WITHOUT ANY WARRANTY; "
        + "without even the implied warranty of MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE. "
        + "See the GNU Affero General Public License for more details."

    /// The paragraph that says where the full licence is, the last paragraph of the standard GNU notice.
    private static let receiptParagraph =
        "You should have received a copy of the GNU Affero General Public License "
        + "along with this program. If not, see <https://www.gnu.org/licenses/>."

    /// The part `value` adds to the version line. Nil and text of spaces only both mean the number is
    /// missing, because an unreadable bundle key arrives as empty text and both have to give the same line.
    private static func part(_ value: String?) -> String {
        value?.trimmingCharacters(in: .whitespaces) ?? ""
    }
}
