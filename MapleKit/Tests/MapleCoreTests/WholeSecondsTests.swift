import Testing
@testable import MapleCore

@Suite("Seconds as a whole number, whatever a damaged file says")
struct WholeSecondsTests {
    @Test("Ordinary times round; nothing is below zero; huge, infinite or missing numbers never trap")
    func whole() {
        #expect(WholeSeconds.of(59.6) == 60)
        #expect(WholeSeconds.of(-5) == 0)
        #expect(WholeSeconds.of(-.infinity) == 0)
        #expect(WholeSeconds.of(-1e300) == 0)
        #expect(WholeSeconds.of(.nan) == 0)
        #expect(WholeSeconds.of(.infinity) == WholeSeconds.limit)
        #expect(WholeSeconds.of(1e300) == WholeSeconds.limit)
        #expect(WholeSeconds.of(Double(Int.max)) == WholeSeconds.limit)
    }
}
