import Foundation

/// Pip's two feet, cut from the concept picture so they can step (the owner, 29 Nov 2026, picked "real little steps").
///
/// The near foot, drawn over his body, steps by tipping its toes up about its heel: lifting it would bare the cut at the
/// back of his leg. The far foot, mostly under his belly and drawn behind him, steps by lifting up behind it. Pure.
public enum PipFeet {
    /// One foot at a moment.
    public struct Foot: Sendable, Equatable {
        /// Up behind his belly, in his close-up's pixels (`pip-from-van.jpg`): the far foot's step.
        public var lift: Double
        /// Toes tipped up about the heel, in radians: the near foot's step.
        public var tilt: Double

        public init(lift: Double = 0, tilt: Double = 0) {
            self.lift = lift
            self.tilt = tilt
        }

        /// Down, as the picture has it.
        public static let planted = Foot()
    }

    /// Both feet at a moment.
    public struct Pair: Sendable, Equatable {
        public var near: Foot
        public var far: Foot

        public init(near: Foot, far: Foot) {
            self.near = near
            self.far = far
        }

        /// Standing: both planted.
        public static let still = Pair(near: .planted, far: .planted)
    }

    /// The most a step does: the near foot's toes up by about 17°, the far foot up 12 of his close-up's pixels.
    public static let maxTilt = 0.3
    public static let maxLift = 12.0
    /// Held up, a kick of each foot this often (seconds): quicker than any step.
    static let kickPeriod = 0.32

    /// Both tucked up, in the air.
    public static let tucked = Pair(near: Foot(tilt: 0.8 * maxTilt), far: Foot(lift: 0.8 * maxLift))

    /// One stride, `phase` 0 to 1 and repeating: the near foot steps in its first half while the far one stands, then
    /// the far one steps. Both are down at 0 and at a half.
    public static func stepping(phase: Double) -> Pair {
        guard phase.isFinite else { return .still }
        let within = phase - phase.rounded(.down)
        if within < 0.5 {
            return Pair(near: Foot(tilt: maxTilt * sin(.pi * within / 0.5)), far: .planted)
        }
        return Pair(near: .planted, far: Foot(lift: maxLift * sin(.pi * (within - 0.5) / 0.5)))
    }

    /// Held up off the ground: they kick in turn, quicker than a step.
    public static func kicking(at time: Double) -> Pair {
        guard time.isFinite else { return .still }
        return stepping(phase: time / kickPeriod)
    }

    /// Part of the way from standing to `pair`: easing into and out of a walk, a hop's take-off and landing.
    public static func scaled(_ pair: Pair, by amount: Double) -> Pair {
        let k = amount.isFinite ? min(1, max(0, amount)) : 0
        return Pair(
            near: Foot(lift: pair.near.lift * k, tilt: pair.near.tilt * k),
            far: Foot(lift: pair.far.lift * k, tilt: pair.far.tilt * k)
        )
    }
}
