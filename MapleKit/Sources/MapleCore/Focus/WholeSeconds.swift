import Foundation

/// Seconds as a whole number, safely: `Int(_:)` traps on a number that is infinite, missing (NaN) or past `Int.max`,
/// which a damaged ledger's dates or planned length can produce.
enum WholeSeconds {
    /// Far beyond any real session (about 292 million years), and safe to add to.
    static let limit = Int.max / 1024

    /// `seconds` rounded, from 0 up to `limit`; 0 when it isn't a number.
    static func of(_ seconds: Double) -> Int {
        guard !seconds.isNaN else { return 0 }
        guard seconds < Double(limit) else { return limit }
        return max(0, Int(seconds.rounded()))
    }
}
