import Foundation
import MapleStorage
import Testing
@testable import MapleCore
@testable import MapleServices

/// A ledger whose highest sequence number is the largest there is: a damaged file.
private final class LastSeqAtTheTop: FocusLedgerStore {
    private let base = MemoryLedgerStore()
    func append(_ event: FocusEvent) throws { try base.append(event) }
    func readOpen(now: Date) -> [FocusEvent]? { base.readOpen(now: now) }
    func readAll() -> [FocusEvent]? { base.readAll() }
    func lastSeq(of writer: FocusWriter) -> Int? { Int.max }
}

@Suite("A damaged ledger never crashes the writer")
struct LedgerOverflowTests {
    @Test("A sequence number at the very top writes nothing instead of overflowing")
    func seqAtTheTop() {
        let writer = LedgerWriter(
            store: LastSeqAtTheTop(), time: ManualFocusTime(wall: Date(timeIntervalSinceReferenceDate: 0)), deviceID: UUID(),
            writer: .app, source: .preview
        )
        #expect(throws: LedgerWriter.SequenceUnknown.self) { try writer.write(.shieldApplied, session: UUID()) }
    }
}
