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
}
