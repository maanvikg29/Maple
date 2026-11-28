import Foundation

/// How lively the tree looks: 0.4…1 (spec §4.8). It came from the last seven nights' sleep, which Maple no longer
/// reads (no sleep in Maple, 28 Nov 2026), so the tree is always at full vitality; DEBUG `-MapleDemoVitality` can still
/// show a quiet tree. Nothing is ever removed from the tree.
public struct Vitality: Sendable, Equatable {
    /// Below this the tree is quiet (VoiceOver adds "Resting.").
    public static let quietThreshold = 0.55
    public static let minimum = 0.4

    public let value: Double

    public init(value: Double) {
        self.value = min(1, max(Self.minimum, value))
    }

    public var isQuiet: Bool { value < Self.quietThreshold }
}
