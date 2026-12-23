import Foundation
import Testing
@testable import MapleCore

@Suite("Follow-through: his ears, arms, tail, squash and eyes trail behind his moves and settle")
struct PipFollowTests {
    private let degree = Double.pi / 180

    @Test("Standing still, nothing trails: the pose is as the move has it")
    func still() {
        var body = PipBody()
        body.nearEar = 0.1
        body.tail = -0.05
        body.head = 0.04
        body.gaze = PipGaze(x: 0.3, y: -0.2)
        let motion = PipFollow.Motion(body: body, x: 300)
        let out = PipFollow.through(at: 5, since: 0) { _ in motion }
        #expect(abs(out.body.nearEar - 0.1) < 1e-9 && abs(out.body.tail + 0.05) < 1e-9)
        #expect(abs(out.body.gaze.x - 0.3) < 1e-9 && abs(out.body.gaze.y + 0.2) < 1e-9)
        #expect(out.body.head == 0.04 && out.x == 300 && abs(out.stretchY - 1) < 1e-12)
    }

    @Test("When his head nods, his ears lag behind it, then catch up")
    func earsLagTheHead() {
        let nod: (Double) -> PipFollow.Motion = { t in
            var body = PipBody()
            body.head = 6 * Double.pi / 180 * PipCurve.ease(PipCurve.part(t, 1, 1.15))
            return PipFollow.Motion(body: body)
        }
        let during = PipFollow.through(at: 1.1, since: 0, nod)
        #expect(during.body.nearEar < -0.5 * degree && during.body.farEar < -0.5 * degree)
        #expect(during.body.head == nod(1.1).body.head)
        let after = PipFollow.through(at: 1.8, since: 0, nod)
        #expect(abs(after.body.nearEar) < 0.3 * degree && abs(after.body.farEar) < 0.3 * degree)
    }

    @Test("A hop flings his ears down as he takes off, and lets them float up at the top")
    func hopFlingsEars() {
        let hop: (Double) -> PipFollow.Motion = { t in
            let u = PipCurve.part(t, 1, 1.5)
            return PipFollow.Motion(lift: 85 * 4 * u * (1 - u))
        }
        let takeOff = PipFollow.through(at: 1.06, since: 0, hop)
        #expect(takeOff.body.nearEar < -1 * degree && takeOff.body.farEar > 1 * degree)
        #expect(takeOff.body.nearArm > 0.5 * degree && takeOff.body.farArm > 0.5 * degree)
        let top = PipFollow.through(at: 1.3, since: 0, hop)
        #expect(top.body.nearEar > 0 && top.body.farEar < 0)
    }

    @Test("Stopping short swings his tail forward and squashes him, either way he faces, and he settles in half a second")
    func stopSwingsTail() {
        for facing in [1.0, -1.0] {
            let run: (Double) -> PipFollow.Motion = { t in
                PipFollow.Motion(x: facing * 520 * min(t, 1), facing: facing)
            }
            let stopping = PipFollow.through(at: 1.05, since: 0, run)
            #expect(stopping.body.tail > 1 * degree, "facing \(facing)")
            #expect(stopping.stretchY < 0.995 && stopping.stretchX > 1.002, "facing \(facing)")
            let settled = PipFollow.through(at: 1.55, since: 0, run)
            #expect(abs(settled.body.tail) < 0.5 * degree && abs(settled.stretchY - 1) < 0.003, "facing \(facing)")
        }
    }

    @Test("His eyes move to a new spot quickly, never instantly")
    func eyes() {
        let glance: (Double) -> PipFollow.Motion = { t in
            var body = PipBody()
            body.gaze = t < 1 ? .ahead : PipGaze(x: -0.8, y: -0.4)
            return PipFollow.Motion(body: body)
        }
        let first = PipFollow.through(at: 1 + 1.0 / 120, since: 0, glance)
        #expect(first.body.gaze.x > -0.4)
        let soon = PipFollow.through(at: 1.15, since: 0, glance)
        #expect(soon.body.gaze.x < -0.72)
    }

    @Test("However wild the move, nothing passes its limit")
    func limits() {
        let wild: (Double) -> PipFollow.Motion = { t in
            var body = PipBody()
            body.nearEar = 0.2 * sin(40 * t)
            body.nearArm = 0.4 * sin(31 * t)
            body.gaze = PipGaze(x: sin(50 * t), y: cos(43 * t))
            return PipFollow.Motion(body: body, x: 900 * sin(37 * t), lift: abs(400 * sin(23 * t)), stretchY: 1 + 0.1 * sin(29 * t))
        }
        for t in stride(from: 0.0, through: 3, by: 1.0 / 120) {
            let out = PipFollow.through(at: t, since: 0, wild)
            #expect(out.body.isWithinLimits, "at \(t)")
            #expect(out.stretchY >= 1 - PipFollow.squashLimit && out.stretchY <= 1 + PipFollow.stretchLimit, "at \(t)")
        }
    }

    @Test("It never looks back before `since`")
    func since() {
        let move: (Double) -> PipFollow.Motion = { t in PipFollow.Motion(lift: t < 1 ? 300 * abs(sin(9 * t)) : 0) }
        let out = PipFollow.through(at: 1.01, since: 1, move)
        #expect(abs(out.body.nearEar) < 1e-9 && abs(out.stretchY - 1) < 1e-9)
    }

    @Test("The same moment always gives the same pose, and nearby moments nearby poses")
    func pure() {
        let hop: (Double) -> PipFollow.Motion = { t in
            let u = PipCurve.part(t, 1, 1.5)
            return PipFollow.Motion(lift: 85 * 4 * u * (1 - u))
        }
        #expect(PipFollow.through(at: 1.237, since: 0, hop) == PipFollow.through(at: 1.237, since: 0, hop))
        let a = PipFollow.through(at: 1.237, since: 0, hop)
        let b = PipFollow.through(at: 1.237 + 1.0 / 120, since: 0, hop)
        #expect(abs(a.body.nearEar - b.body.nearEar) < 1 * degree)
    }

    @Test("Odd times give the move as designed")
    func oddTimes() {
        let motion = PipFollow.Motion(x: 10)
        #expect(PipFollow.through(at: .nan, since: 0) { _ in motion } == motion)
        #expect(PipFollow.through(at: .infinity, since: 0) { _ in motion } == motion)
    }

    @Test("A move's own quick swings come through whole: a running arm pump keeps its 20°")
    func ownSwingsKept() {
        let pump: (Double) -> PipFollow.Motion = { t in
            var body = PipBody()
            body.nearArm = 20 * Double.pi / 180 * sin(2 * .pi * 4.7 * t)
            return PipFollow.Motion(body: body)
        }
        let arms = stride(from: 1.0, through: 1.5, by: 1.0 / 240).map { PipFollow.through(at: $0, since: 0, pump).body.nearArm }
        #expect(arms.max()! > 19 * degree && arms.min()! < -19 * degree)
    }

    @Test("On a home pose only his bending parts, his eyes and his squash change; where he is stays")
    func homePose() {
        let hop: (Double) -> PipHomePose = { t in
            var pose = PipHomePose.rest
            pose.x = 1300
            pose.facesLeft = true
            let u = PipCurve.part(t, 1, 1.5)
            pose.lift = 85 * 4 * u * (1 - u)
            return pose
        }
        let out = PipFollow.pose(at: 1.06, since: 0, hop)
        let raw = hop(1.06)
        #expect(out.x == raw.x && out.y == raw.y && out.lift == raw.lift && out.facesLeft)
        #expect(out.feet == raw.feet && out.size == raw.size && out.shadow == raw.shadow)
        #expect(out.body.nearEar < -1 * degree)
    }

    @Test("Before `until` the follow-through fades out, so a move that stops just before its end still ends as designed")
    func fadesBeforeUntil() {
        // He stops short at 1 s and the move ends at 1.2 s, while his tail would still be swinging.
        let run: (Double) -> PipFollow.Motion = { t in PipFollow.Motion(x: 520 * min(t, 1)) }
        #expect(PipFollow.through(at: 1.199, since: 0, run).body.tail > 0.5 * degree)
        let ending = PipFollow.through(at: 1.2 - 1e-6, since: 0, until: 1.2, run)
        #expect(abs(ending.body.tail) < 1e-6 && abs(ending.stretchY - 1) < 1e-6 && abs(ending.stretchX - 1) < 1e-6)
        // Before its last 0.3 s it is as without an end.
        #expect(PipFollow.through(at: 0.85, since: 0, until: 1.2, run) == PipFollow.through(at: 0.85, since: 0, run))
    }

    @Test("A frame that lands just after `since` costs a few dozen samples, never more, and starts as the move has it")
    func justAfterSince() {
        // Each case: where the move starts, and the gap after it.
        let cases: [(Double, Double)] = [(3, 1e-3), (3, 1e-5), (3, 1e-9), (3, 1e-12), (0, Double.leastNonzeroMagnitude)]
        for (start, gap) in cases {
            var calls = 0
            let move: (Double) -> PipFollow.Motion = { t in
                calls += 1
                var body = PipBody()
                body.head = 5 * (t - start)
                return PipFollow.Motion(body: body, x: 300 * (t - start), lift: 50 * (t - start))
            }
            let time = start + gap
            let out = PipFollow.through(at: time, since: start, move)
            let counted = calls
            #expect(counted <= 300, "gap \(gap): \(counted) calls")
            let values = [out.body.head, out.body.chest, out.body.nearEar, out.body.farEar, out.body.nearArm, out.body.farArm,
                          out.body.tail, out.body.gaze.x, out.body.gaze.y, out.x, out.lift, out.stretchX, out.stretchY]
            #expect(values.allSatisfy { $0.isFinite }, "gap \(gap)")
            if gap < PipSpring.step / 2 { #expect(out == move(time), "gap \(gap)") }
            print("justAfterSince gap \(gap): \(counted) calls")
        }
    }

    @Test("Just under and just over the first half spring step the pose is the same, near enough")
    func continuousAcrossTheGuard() {
        let move: (Double) -> PipFollow.Motion = { t in
            let u = PipCurve.ease(PipCurve.part(t, 3, 5))
            var body = PipBody()
            body.head = 6 * Double.pi / 180 * u
            body.chest = 3 * Double.pi / 180 * u
            return PipFollow.Motion(body: body, x: 20 * u, lift: 10 * u)
        }
        let edge = 3 + PipSpring.step / 2
        let under = PipFollow.through(at: edge - 1e-7, since: 3, move)
        let over = PipFollow.through(at: edge + 1e-7, since: 3, move)
        let angles: [(Double, Double)] = [
            (under.body.nearEar, over.body.nearEar), (under.body.farEar, over.body.farEar),
            (under.body.nearArm, over.body.nearArm), (under.body.farArm, over.body.farArm),
            (under.body.tail, over.body.tail), (under.body.gaze.x, over.body.gaze.x), (under.body.gaze.y, over.body.gaze.y),
        ]
        for (a, b) in angles { #expect(abs(a - b) < 0.2 * degree) }
        #expect(abs(under.stretchX - over.stretchX) < 0.002 && abs(under.stretchY - over.stretchY) < 0.002)
    }

    @Test("The squash and stretch limits are the spec's numbers")
    func pinnedLimits() {
        #expect(PipFollow.squashLimit == 0.14)
        #expect(PipFollow.stretchLimit == 0.08)
    }

    @Test("On a home pose, which way he faces decides which way his tail swings")
    func poseReadsFacing() {
        func tail(facesLeft: Bool) -> Double {
            PipFollow.pose(at: 1.05, since: 0) { t in
                var pose = PipHomePose.rest
                pose.facesLeft = facesLeft
                pose.x = 520 * min(t, 1)
                return pose
            }.body.tail
        }
        let right = tail(facesLeft: false)
        let left = tail(facesLeft: true)
        #expect(abs(right) > 1 * degree && abs(left) > 1 * degree)
        #expect(right * left < 0)
    }

    @Test("A move already under way when it begins doesn't jolt him: its first frames are as smooth as the move")
    func startsInStep() {
        // Running up a slope at a steady 400 px/s across and 300 px/s up, from its very first moment.
        func motion(_ t: Double) -> PipFollow.Motion {
            PipFollow.Motion(x: 400 * (t - 10), lift: 300 * (t - 10))
        }
        let frames = (0 ... 60).map { PipFollow.through(at: 10 + Double($0) / 120, since: 10, motion) }
        for (a, b) in zip(frames, frames.dropFirst()) {
            #expect(abs(a.body.nearEar - b.body.nearEar) < 0.5 * degree && abs(a.body.farEar - b.body.farEar) < 0.5 * degree)
            #expect(abs(a.body.nearArm - b.body.nearArm) < 0.5 * degree && abs(a.body.farArm - b.body.farArm) < 0.5 * degree)
            #expect(abs(a.body.tail - b.body.tail) < 0.5 * degree)
            #expect(abs(a.stretchY - b.stretchY) < 0.005)
        }
        // At a steady speed nothing is flung at all.
        for frame in frames {
            #expect(abs(frame.body.tail) < 0.5 * degree && abs(frame.body.nearEar) < 0.5 * degree)
            #expect(abs(frame.stretchY - 1) < 0.005)
        }
        // A move that begins at rest and then sets off is still flung: his tail swings back as he speeds up.
        func settingOff(_ t: Double) -> PipFollow.Motion {
            PipFollow.Motion(x: 2000 * max(0, t - 10.1) * max(0, t - 10.1))
        }
        let swung = (0 ... 60).map { PipFollow.through(at: 10 + Double($0) / 120, since: 10, settingOff).body.tail }
        #expect(swung.min()! < -2 * degree)
    }

    @Test("Let go, his ears and arms are flung the fall's way from where they were, reaching the full fling within 1/24 s")
    func fallFromRestFlung() {
        // Let go at 10 s: at rest then, and falling faster and faster (3000 px/s², as `PipCarry` drops him).
        func fall(_ t: Double) -> PipFollow.Motion {
            let falling = max(0, t - 10)
            return PipFollow.Motion(lift: 600 - 1500 * falling * falling)
        }
        // From the first frame his ears and arms are flung the fall's way, further each frame, and within 1/24 s at
        // least as far as the speeding up read at that first moment (half the fall's). They start where he was, not
        // already flung: no part of him steps between two frames (`PipCarryTests.noSnaps`), and that rule wins over
        // a full fling in the very first frame. So this pins the fling's direction, growth and size, not its first
        // frame: it does not tell how a move is carried back before `since` (`startsInStep` covers a move under way).
        let ears = PipFollow.earFling * 1500
        let arms = PipFollow.armFling * 1500
        var last = (ear: 0.0, arm: 0.0)
        for k in 1 ... 6 {
            let time = 10 + Double(k) / 120
            let out = PipFollow.through(at: time, since: 10, fall)
            #expect(out.body.nearEar > last.ear && out.body.farEar < -last.ear, "at \(time): \(out.body.nearEar / degree)°")
            #expect(out.body.nearArm < last.arm && out.body.farArm < last.arm, "at \(time): \(out.body.nearArm / degree)°")
            last = (out.body.nearEar, out.body.nearArm)
            if k >= 5 {
                #expect(out.body.nearEar > ears && out.body.farEar < -ears, "at \(time): \(out.body.nearEar / degree)°")
                #expect(out.body.nearArm < -arms && out.body.farArm < -arms, "at \(time): \(out.body.nearArm / degree)°")
            }
        }
    }

    @Test("Every frame reads as many moments of the move before it, however its time rounds, so nothing flickers")
    func sameMomentsEveryFrame() {
        // From 0.8 s on there is a whole window to look back over. Two grids half a frame apart, as a screen may draw it.
        let reads = (120 ..< 600).flatMap { [Double($0) / 120, (Double($0) + 0.5) / 120] }.map { time -> Int in
            var calls = 0
            _ = PipFollow.through(at: time, since: 0) { t in
                calls += 1
                return PipFollow.Motion(x: t)
            }
            return calls
        }
        #expect(Set(reads).count == 1, "\(Set(reads).sorted())")
    }

    @Test("Landing at full speed flings his ears nearly to their limit, and they get there without a step")
    func hardLandingEars() {
        // Down 1500 px, from rest, then still: 3000 px/s as he lands.
        func ear(_ time: Double) -> Double {
            PipFollow.through(at: time, since: 0) { t in PipFollow.Motion(lift: max(0, 1500 - 1500 * t * t)) }.body.nearEar / degree
        }
        for shift in [0, 0.5 / 120] {
            let shown = stride(from: 0.6 + shift, through: 1.6, by: 1.0 / 120).map(ear)
            let changes = zip(shown, shown.dropFirst()).map { $1 - $0 }
            // As `PipNoSnaps` has it: how far a change is from the ones either side of it.
            let worst = (1 ..< changes.count - 1).map { abs(changes[$0] - (changes[$0 - 1] + changes[$0 + 1]) / 2) }.max()!
            #expect(worst < 0.9 * PipNoSnaps.stepLimit, "\(worst)°")
            #expect(shown.min()! < -0.9 * PipLimits.ear / degree, "\(shown.min()!)°")
        }
    }
}
