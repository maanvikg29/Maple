import Foundation

/// Follow-through (spec `2026-11-30-pip-alive-design.md` §2.2). His ears, arms and tail go where a move puts them,
/// and on top of that they trail behind what carries them, like springs: they overshoot a little and settle within
/// about half a second. His ears ride on his head and his arms on his chest, so they lag when those move. When he speeds
/// up or slows down going up or down (a take-off, a landing), his ears and arms are flung the other way and his belly
/// wobbles; going across (setting off, stopping), his tail swings and he squashes a little. His eyes follow where the
/// move looks, quickly, so a new spot takes about a tenth of a second. His head, chest and face are as the move has
/// them. A move's own swings, however quick, are never damped. Everything is worked out from the time alone
/// (`PipSpring`), and nothing passes its limit. Pure.
public enum PipFollow {
    /// One moment of a move, as designed.
    public struct Motion: Sendable, Equatable {
        public var body: PipBody
        /// Across the picture, in its pixels.
        public var x: Double
        /// Up off the ground, in the picture's pixels.
        public var lift: Double
        public var stretchX: Double
        public var stretchY: Double
        /// 1 facing right as drawn, -1 facing left.
        public var facing: Double

        public init(body: PipBody = .rest, x: Double = 0, lift: Double = 0, stretchX: Double = 1, stretchY: Double = 1, facing: Double = 1) {
            self.body = body
            self.x = x
            self.lift = lift
            self.stretchX = stretchX
            self.stretchY = stretchY
            self.facing = facing
        }
    }

    /// The most he squashes and stretches (spec §2.1).
    public static let squashLimit = 0.14
    public static let stretchLimit = 0.08

    /// Radians his ears and arms are flung for each px/s² he speeds up going up (up flings them down), his ears up to
    /// `earMost`: a landing at full speed would throw them at their limit so fast that they stopped there in a frame.
    static let earFling = 1.2e-5
    static let earMost = 24 * PipCurve.degree
    static let armFling = 0.6e-5
    /// Radians his tail swings for each px/s² he speeds up going forward (it swings back), up to `tailMost`.
    static let tailFling = 3e-5
    static let tailMost = 6 * PipCurve.degree
    /// How much he squashes for each px/s² he speeds up or slows down going across, or speeds up going up (a landing),
    /// up to `squashMost`.
    static let squashFling = 6e-6
    static let squashMost = 0.03
    /// Speeding up is measured over this long either side of a moment.
    static let reach = 0.05

    private static let springs: [PipSpring] = [.ear, .ear, .arm, .arm, .tail, .squash, .eyes, .eyes]

    /// The move at `time` with follow-through. It never looks back before `since` (the move's start), where it begins
    /// in step with the move.
    public static func through(at time: Double, since: Double = -.infinity, until: Double = .infinity, _ motion: (Double) -> Motion) -> Motion {
        let now = motion(time)
        guard time.isFinite else { return now }
        let start = since.isFinite ? since : -Double.infinity
        let begin = max(time - PipSpring.window, start)
        // Under half a spring step since the start no spring has moved yet: he is the move itself. (It also keeps
        // the samples either side of each moment to a few dozen however close to `since` a frame lands.)
        guard time - begin >= PipSpring.step / 2 else { return now }
        let count = PipSpring.steps(over: time - begin)
        let h = (time - begin) / Double(count)
        let pad = max(1, Int((reach / h).rounded()))
        let span = Double(pad) * h
        // Sampled a little either side of the window, to measure speeding up; the move itself is never asked for a
        // moment before `since`. Before it, the move is carried back in a straight line at the speed it has at `since`
        // (read from the move at `since`, `span` and `2 span` after it, which is exact for a steady speed or a steady
        // speeding up). A move already under way is then not read as a sudden shove at its start (which flung his tail,
        // ears and belly in its first frame), and one at rest there, such as a fall from the moment he is let go, is
        // carried back standing still, so its speeding up is flung from its first frame.
        let first = start.isFinite ? motion(start) : now
        var speed = (x: 0.0, lift: 0.0)
        if start.isFinite {
            let one = motion(start + span)
            let two = motion(start + 2 * span)
            func atStart(_ value: (Motion) -> Double) -> Double {
                (4 * (value(one) - value(first)) - (value(two) - value(first))) / (2 * span)
            }
            speed = (atStart { $0.x }, atStart { $0.lift })
        }
        func sample(_ at: Double) -> Motion {
            guard start.isFinite, at < start else { return motion(at) }
            var before = first
            before.x = first.x + speed.x * (at - start)
            before.lift = first.lift + speed.lift * (at - start)
            return before
        }
        let samples = (-pad ... count + pad).map { k in sample(begin + Double(k) * h) }
        func speedingUp(_ k: Int, _ value: (Motion) -> Double) -> Double {
            let change = value(samples[k + 2 * pad]) - 2 * value(samples[k + pad]) + value(samples[k])
            return change.isFinite ? change / (span * span) : 0
        }
        let targets = (0 ... count).map { k -> [Double] in
            let s = samples[k + pad]
            let up = speedingUp(k) { $0.lift }
            let ears = min(earMost, max(-earMost, earFling * up))
            let forward = s.facing * speedingUp(k) { $0.x }
            // Each spring follows what carries its part, plus the fling; the part's own move is added afterwards.
            return [
                s.body.head - ears,
                s.body.head + ears,
                s.body.chest + armFling * up,
                s.body.chest + armFling * up,
                -min(tailMost, max(-tailMost, tailFling * forward)),
                1 - min(squashMost, squashFling * (abs(forward) + max(0, up))),
                s.body.gaze.x,
                s.body.gaze.y,
            ]
        }
        // From the move's start the springs begin in step with the move itself, unflung, as the first moment (before
        // any spring has moved) shows him; otherwise his ears and arms would jump by the fling from it to the next.
        let opening = samples[pad].body
        let unflung = begin <= start ? [opening.head, opening.head, opening.chest, opening.chest, 0, 1, opening.gaze.x, opening.gaze.y] : nil
        let value = PipSpring.run(springs, targets: targets, step: h, start: unflung)
        var out = now
        out.body.nearEar = PipCurve.soft(now.body.nearEar + value[0] - now.body.head, limit: PipLimits.ear)
        out.body.farEar = PipCurve.soft(now.body.farEar + value[1] - now.body.head, limit: PipLimits.ear)
        out.body.nearArm = PipCurve.soft(now.body.nearArm + value[2] - now.body.chest, limit: PipLimits.arm)
        out.body.farArm = PipCurve.soft(now.body.farArm + value[3] - now.body.chest, limit: PipLimits.arm)
        out.body.tail = PipCurve.soft(now.body.tail + value[4], limit: PipLimits.tail)
        let squash = (now.stretchY - 1) + (value[5] - 1)
        out.stretchY = 1 + PipCurve.soft(squash, limit: squash < 0 ? squashLimit : stretchLimit)
        out.stretchX = now.stretchX - 0.6 * (out.stretchY - now.stretchY)
        out.body.gaze = PipGaze(x: value[6], y: value[7]).clamped()
        // Over the last 0.3 s before `until` the follow-through fades, so a move that ends at rest ends exactly there.
        let keep = 1 - PipCurve.smoother(PipCurve.part(time, until - 0.3, until))
        if keep < 1 {
            func fade(_ designed: Double, _ followed: Double) -> Double {
                PipCurve.mix(designed, followed, keep)
            }
            out.body.nearEar = fade(now.body.nearEar, out.body.nearEar)
            out.body.farEar = fade(now.body.farEar, out.body.farEar)
            out.body.nearArm = fade(now.body.nearArm, out.body.nearArm)
            out.body.farArm = fade(now.body.farArm, out.body.farArm)
            out.body.tail = fade(now.body.tail, out.body.tail)
            out.stretchX = fade(now.stretchX, out.stretchX)
            out.stretchY = fade(now.stretchY, out.stretchY)
            out.body.gaze = PipGaze(x: fade(now.body.gaze.x, out.body.gaze.x), y: fade(now.body.gaze.y, out.body.gaze.y))
        }
        return out
    }

    /// A home pose at `time` with follow-through: only his bending parts, his eyes and his squash and stretch change;
    /// where he is, his size, his feet and which way he faces are as `pose` has them.
    public static func pose(at time: Double, since: Double = -.infinity, until: Double = .infinity, _ pose: (Double) -> PipHomePose) -> PipHomePose {
        var out = pose(time)
        let moved = through(at: time, since: since, until: until) { t in
            let p = pose(t)
            return Motion(body: p.body, x: p.x, lift: p.lift, stretchX: p.stretchX, stretchY: p.stretchY, facing: p.facesLeft ? -1 : 1)
        }
        out.body = moved.body
        out.stretchX = moved.stretchX
        out.stretchY = moved.stretchY
        return out
    }
}
