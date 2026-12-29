import Testing

@testable import TouchbaraSystem

@Suite("Missing symbol check")
struct PrivateFrameworkTests {
    @Test("no error when every symbol was found")
    func noErrorWhenAllFound() {
        let checks: [(name: String, found: Bool)] = [(name: "A", found: true), (name: "B", found: true)]
        #expect(PrivateFramework.missingSymbolError(checks) == nil)
    }

    @Test("the missing symbols are named together in one error")
    func namesEveryMissingSymbol() {
        let error = PrivateFramework.missingSymbolError([
            (name: "A", found: true), (name: "B", found: false), (name: "C", found: false)
        ])
        #expect(error?.description.contains("B, C") == true)
        #expect(error?.description.contains("A") == false)
    }
}
