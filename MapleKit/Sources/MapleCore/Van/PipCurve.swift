import Foundation

/// The small curves Pip's moves are made of (spec `2026-11-30-pip-alive-design.md` §2). Pure.
enum PipCurve {
    /// One degree, in radians.
    static let degree = Double.pi / 180

    /// How far `t` is through the stretch from `from` to `to`: 0 before it, 1 after.
    static func part(_ t: Double, _ from: Double, _ to: Double) -> Double {
        guard to > from else { return t < from ? 0 : 1 }
        return min(1, max(0, (t - from) / (to - from)))
    }

    /// Slow out of 0 and slow into 1.
    static func ease(_ u: Double) -> Double {
        let v = min(1, max(0, u))
        return v * v * (3 - 2 * v)
    }

    /// As `ease`, and smooth in its speed too, so nothing starts or stops with a jolt.
    static func smoother(_ u: Double) -> Double {
        let v = min(1, max(0, u))
        return v * v * v * (v * (6 * v - 15) + 10)
    }

    static func mix(_ a: Double, _ b: Double, _ u: Double) -> Double {
        a + (b - a) * u
    }

    /// 0, up to 1 in the middle, 0 again, rounded; 0 outside 0...1.
    static func bump(_ u: Double) -> Double {
        u > 0 && u < 1 ? sin(.pi * u) : 0
    }

    /// 0 before `from`, easing up to 1 over its first `edge` seconds, and back down to 0 over the last `edge` seconds
    /// before `to`.
    static func window(_ t: Double, _ from: Double, _ to: Double, edge: Double) -> Double {
        ease(part(t, from, from + edge)) * (1 - ease(part(t, to - edge, to)))
    }

    /// The part of `value` after the point, from 0 up to but not including 1. A value that isn't a number is 0.
    static func frac(_ value: Double) -> Double {
        let part = value - value.rounded(.down)
        return part.isFinite && part < 1 ? part : 0
    }

    /// `value` itself up to 70% of `limit`, then eased so it never quite reaches `limit`, with no corner where it starts
    /// easing. A value that isn't a number is 0.
    static func soft(_ value: Double, limit: Double) -> Double {
        guard value.isFinite, limit > 0 else { return 0 }
        let knee = 0.7 * limit
        let size = abs(value)
        guard size > knee else { return value }
        let room = limit - knee
        return (knee + room * tanh((size - knee) / room)) * (value < 0 ? -1 : 1)
    }

    /// A fixed number from 0 up to 1 for each index and purpose.
    static func unit(_ index: Int, _ salt: Int) -> Double {
        FallingLeaves.unit(index, 211, salt)
    }
}
