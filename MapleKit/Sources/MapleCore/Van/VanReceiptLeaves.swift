import Foundation

/// The van's receipt line for the leaves a session brought home (syrup van design §6.7, step 5): the same number Pip's
/// end film counts into the basket (`LeafEarnings.leaves(of:tuning:)`). Pure.
public enum VanReceiptLeaves {
    /// "12 leaves into the basket", "1 leaf into the basket", or "No leaves this time" after an early end.
    public static func line(leaves: Int) -> String {
        switch leaves {
        case ...0: "No leaves this time"
        case 1: "1 leaf into the basket"
        default: "\(leaves) leaves into the basket"
        }
    }
}
