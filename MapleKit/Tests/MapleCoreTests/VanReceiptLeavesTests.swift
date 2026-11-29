import Testing
@testable import MapleCore

@Suite("The van's receipt: the leaves the session brought home")
struct VanReceiptLeavesTests {
    @Test("It says how many leaves went into the basket, one or many, and calmly when there were none")
    func line() {
        #expect(VanReceiptLeaves.line(leaves: 12) == "12 leaves into the basket")
        #expect(VanReceiptLeaves.line(leaves: 1) == "1 leaf into the basket")
        #expect(VanReceiptLeaves.line(leaves: 0) == "No leaves this time")
        #expect(VanReceiptLeaves.line(leaves: -3) == "No leaves this time")
        for count in [0, 1, 12] {
            let words = VanReceiptLeaves.line(leaves: count).lowercased()
            #expect(!words.contains("!") && !words.contains("fail") && !words.contains("quit") && !words.contains("lost"))
        }
    }
}
