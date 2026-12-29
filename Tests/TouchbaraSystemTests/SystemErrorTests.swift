import Testing

@testable import TouchbaraSystem

@Suite("System error text")
struct SystemErrorTests {
    @Test("a damaged file message names the file and gives no deletion advice")
    func damagedFileMessageHasNoDeletionAdvice() {
        let text = SystemError.unreadable("/tmp/reservation.json").description
        #expect(text.contains("/tmp/reservation.json"))
        #expect(!text.lowercased().contains("delete"))
    }

    @Test("the reservation's damaged file message still says no space is reserved")
    func reservationMessageKeepsItsWording() {
        let text = SystemError.unreadable("/tmp/reservation.json").description
        #expect(text.contains("no space is reserved"))
    }
}
