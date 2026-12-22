import Foundation

/// A spring that follows a target (spec `2026-11-30-pip-alive-design.md` §2.2): it trails behind, overshoots a little
/// and settles within about half a second. It's worked out from the time alone: over the 0.8 s before the moment
/// asked for, in fixed steps, starting in step with the target (its value and speed). The spring forgets faster than
/// that window, so the same moment always gives the same value, near enough to one that remembered for ever. Pure.
public struct PipSpring: Sendable, Equatable {
    /// How many times a second it would swing.
    public let frequency: Double
    /// 1 settles without overshooting; less overshoots.
    public let damping: Double

    public init(frequency: Double, damping: Double) {
        self.frequency = frequency
        self.damping = damping
    }

    public static let ear = PipSpring(frequency: 3.0, damping: 0.4)
    public static let tail = PipSpring(frequency: 2.0, damping: 0.5)
    public static let arm = PipSpring(frequency: 3.5, damping: 0.6)
    /// His squash and stretch: the belly wobble.
    public static let squash = PipSpring(frequency: 4.0, damping: 0.35)
    /// Where his eyes look: quick, about a tenth of a second, and never past the spot.
    public static let eyes = PipSpring(frequency: 6.0, damping: 1.0)

    /// How far back a spring looks, and its step.
    public static let window = 0.8
    public static let step = 1.0 / 240

    /// How many steps `seconds` takes, each at most `step` long. A whole number of steps is that many however the
    /// seconds round: one frame taking 192 and the next 193 read the move at different moments, and what followed it
    /// flickered between them.
    static func steps(over seconds: Double) -> Int {
        max(1, Int((seconds / step - 1e-6).rounded(.up)))
    }

    /// Where each spring is at `time`, following its own target: `target(s)` gives every target at time `s`, in the
    /// springs' order. It never looks back before `since` (an act's start), where it begins in step with its targets.
    /// A value that isn't a number counts as 0.
    public static func follow(_ springs: [PipSpring], at time: Double, since: Double = -.infinity, target: (Double) -> [Double]) -> [Double] {
        guard time.isFinite else { return target(time.isNaN ? 0 : time).map(sane) }
        let begin = max(time - window, since.isFinite ? since : time - window)
        guard begin < time else { return target(time).map(sane) }
        let count = steps(over: time - begin)
        let h = (time - begin) / Double(count)
        return run(springs, targets: (0 ... count).map { target(begin + Double($0) * h) }, step: h)
    }

    /// Where each spring is at the last of `targets`, which are sampled `step` seconds apart (`targets[k][i]` is spring
    /// `i`'s target at sample `k`). Each starts in step with its first samples, its value and its speed. Its speed is
    /// the middle one of the first three steps' speeds, so a target that jumps right where it starts (a turn, say) is
    /// not read as one moving hundreds of degrees a second, which the spring would still show a frame later. Given
    /// `start`, each starts there instead of at its first target (still at its target's speed). A value that isn't a
    /// number counts as 0.
    public static func run(_ springs: [PipSpring], targets: [[Double]], step: Double, start: [Double]? = nil) -> [Double] {
        guard let first = targets.first else { return [] }
        var x = first.map(sane)
        if let start {
            for i in x.indices where i < start.count { x[i] = sane(start[i]) }
        }
        guard targets.count > 1, step.isFinite, step > 0 else { return x }
        var v = zip(targets[1].map(sane), first.map(sane)).map { ($0 - $1) / step }
        if targets.count > 3 {
            v = v.indices.map { i in
                let speeds = (0 ..< 3).map { k in
                    i < targets[k].count && i < targets[k + 1].count ? (sane(targets[k + 1][i]) - sane(targets[k][i])) / step : 0
                }
                return speeds.sorted()[1]
            }
        }
        for goal in targets.dropFirst() {
            for i in springs.indices where i < x.count && i < goal.count {
                let w = 2 * Double.pi * springs[i].frequency
                let pull = w * w * (sane(goal[i]) - x[i]) - 2 * springs[i].damping * w * v[i]
                v[i] += pull * step
                x[i] += v[i] * step
            }
        }
        return x
    }

    private static func sane(_ value: Double) -> Double {
        value.isFinite ? value : 0
    }
}
