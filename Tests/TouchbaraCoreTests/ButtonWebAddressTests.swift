import Foundation
import Testing

@testable import TouchbaraCore

/// The web address a builder target becomes: a typed address without a scheme gets
/// "https://", only http and https addresses with a host are kept, and every other scheme is refused.
@Suite("Web addresses of the button builder")
struct ButtonWebAddressTests {
    /// Input: "github.com", with no scheme. Expected: the address https://github.com. Why: a typed address
    /// without a scheme gets https.
    @Test("an address without a scheme gets https")
    func schemeLessAddressGetsHTTPS() throws {
        let url = try #require(ButtonWebAddress.url(from: "github.com"))
        #expect(url.absoluteString == "https://github.com")
    }

    /// Input: " http://example.com/docs ", with spaces at both edges. Expected: the http address, trimmed,
    /// with its scheme kept. Why: spaces typed at the edges are not part of the address, and an http address
    /// is not turned into https.
    @Test("the edges are trimmed and an http address keeps its scheme")
    func edgesAreTrimmedAndHTTPKept() throws {
        let url = try #require(ButtonWebAddress.url(from: "  http://example.com/docs  "))
        #expect(url.absoluteString == "http://example.com/docs")
    }

    /// Input: "example.com:8443", a host with a port and no scheme. Expected: https://example.com:8443. Why:
    /// a colon followed by digits is a port, so the text has no scheme of its own and gets https.
    @Test("a host with a port and no scheme is an address")
    func hostWithPortIsAnAddress() throws {
        let url = try #require(ButtonWebAddress.url(from: "example.com:8443"))
        #expect(url.absoluteString == "https://example.com:8443")
    }

    /// Input: "file:///etc", "javascript:x", "mailto:someone@example.com" and "ftp://example.com". Expected:
    /// nil for each. Why: every other scheme is refused, since a file, a script or a mail link can start
    /// an app or a file.
    @Test("any scheme other than http and https is refused")
    func otherSchemesAreRefused() {
        for text in ["file:///etc", "javascript:x", "mailto:someone@example.com", "ftp://example.com"] {
            #expect(ButtonWebAddress.url(from: text) == nil, "\(text) must be refused")
        }
    }

    /// Input: "", " ", "https://" and "git hub.com". Expected: nil for each. Why: an empty text has nothing
    /// to open, an address with no host opens nothing, and a space is not part of a host.
    @Test("an empty text, a text with no host and a text with a space are refused")
    func emptyNoHostAndSpacedAreRefused() {
        for text in ["", "   ", "https://", "git hub.com"] {
            #expect(ButtonWebAddress.url(from: text) == nil, "\(text) must be refused")
        }
    }
}
