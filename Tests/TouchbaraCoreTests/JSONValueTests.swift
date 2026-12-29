import Foundation
import Testing

@testable import TouchbaraCore

/// A value read from the file keeps its kind, so a key this version does not use is written back
/// as it was read.
@Suite("JSON values kept from the file")
struct JSONValueTests {
    /// Input: an object holding a null, a true, a fraction, a text, a list of a whole number and a
    /// text, and an object. Expected: each value decodes to its own case. Why: a kept key keeps its
    /// kind, so it is written back as it was read.
    @Test("each JSON kind decodes to its own case")
    func eachKindDecodesToItsCase() throws {
        let json = #"{"n":null,"b":true,"x":1.5,"s":"text","a":[1,"a"],"o":{"k":false}}"#
        let values = try JSONDecoder().decode([String: JSONValue].self, from: Data(json.utf8))
        let expected: [String: JSONValue] = [
            "n": .null,
            "b": .bool(true),
            "x": .number(1.5),
            "s": .string("text"),
            "a": .array([.number(1), .string("a")]),
            "o": .object(["k": .bool(false)])
        ]
        #expect(values == expected)
    }

    /// Input: the bare number `1` and the bare word `true`. Expected: `1` is a number and `true` is
    /// a bool, never the other way round. Why: a boolean is not a number, so a kept flag stays a
    /// flag.
    @Test("a whole number is a number, and true is never read as a number")
    func numbersAndBooleansStayApart() throws {
        let one = try decodeValue("1")
        let flag = try decodeValue("true")
        #expect(one == .number(1))
        #expect(flag == .bool(true))
        #expect(flag != .number(1))
    }

    /// Input: an object holding a list of each kind of value, encoded and then decoded. Expected:
    /// the decoded value equals the one that was encoded. Why: a kept value is written and read
    /// back without change.
    @Test("a value encodes and decodes back to the same value")
    func valueRoundTrips() throws {
        let value: JSONValue = .object(["list": .array([.null, .bool(false), .number(2.25), .string("x")])])
        let data = try JSONEncoder().encode(value)
        let decoded = try JSONDecoder().decode(JSONValue.self, from: data)
        #expect(decoded == value)
    }

    /// Decodes a bare JSON value, such as `1` or `true`.
    private func decodeValue(_ json: String) throws -> JSONValue {
        try JSONDecoder().decode(JSONValue.self, from: Data(json.utf8))
    }
}
