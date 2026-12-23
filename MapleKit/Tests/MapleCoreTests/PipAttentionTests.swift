import Foundation
import Testing
@testable import MapleCore

@Suite("What catches Pip's eye: a finger near him, a leaf falling past, and facing left he still looks at it")
struct PipAttentionTests {
    private let degree = Double.pi / 180

    @Test("A touch near him catches his eye for 1.5 s: his eyes first, then his head")
    func touch() throws {
        let attention = PipAttention(touches: [PipAttention.Touch(x: 1480, y: 1320, at: 50)])
        let seen = try #require(attention.look(at: 50.4, from: .rest))
        #expect(seen.weight == 1 && seen.head == 1 && seen.gaze.x > 0.6 && seen.gaze.y < -0.3)
        // His eyes go first: just after the touch his head is still his own.
        let early = PipIdle.pose(at: 50.1, attention: attention).body
        let own = PipIdle.pose(at: 50.1).body
        #expect(early.head == own.head && early.gaze != own.gaze)
        // Then his head follows, 0.15 s behind his eyes.
        let later = PipIdle.pose(at: 50.6, attention: attention).body
        let lookedAt = try #require(attention.look(at: 50.45, from: .rest))
        let breath = -0.5 * degree * sin(2 * .pi * 50.6 / 3.4)
        #expect(abs(later.head - (6 * degree * lookedAt.gaze.y + breath)) < 1e-9)
        // After 1.5 s he goes back to his own looks.
        #expect(attention.look(at: 51.5, from: .rest) == nil)
        #expect(PipIdle.pose(at: 51.8, attention: attention) == PipIdle.pose(at: 51.8))
    }

    @Test("A touch too far from him, or before it happened, changes nothing")
    func farTouch() {
        let far = PipAttention(touches: [PipAttention.Touch(x: 300, y: 400, at: 50)])
        #expect(far.look(at: 50.5, from: .rest) == nil)
        #expect(PipIdle.pose(at: 50.5, attention: far) == PipIdle.pose(at: 50.5))
        let near = PipAttention(touches: [PipAttention.Touch(x: 1400, y: 1400, at: 50)])
        #expect(near.look(at: 49.9, from: .rest) == nil)
        #expect(near.look(at: .nan, from: .rest) == nil)
    }

    @Test("Facing left, he looks at a touch on his far side, not away from it")
    func facingLeft() throws {
        var left = PipHomePose.rest
        left.facesLeft = true
        let ahead = PipAttention(touches: [PipAttention.Touch(x: 950, y: 1450, at: 10)])
        let behind = PipAttention(touches: [PipAttention.Touch(x: 1420, y: 1450, at: 10)])
        // Facing left, a touch to his left is ahead of him (his gaze's x is ahead in his own picture).
        #expect(try #require(ahead.look(at: 10.3, from: left)).gaze.x > 0.5)
        #expect(try #require(behind.look(at: 10.3, from: left)).gaze.x < -0.5)
        // Facing right, the same touches are the other way round.
        #expect(try #require(ahead.look(at: 10.3, from: .rest)).gaze.x < -0.5)
        #expect(try #require(behind.look(at: 10.3, from: .rest)).gaze.x > 0.5)
    }

    @Test("A falling leaf passing close catches his eye for a moment, at most once every 6 s; his head joins in when it's above him")
    func leaves() {
        let attention = PipAttention(ambienceStart: 1000)
        let eyes = (x: PipHome.standX, y: PipHome.standY - 182)
        var starts: [Double] = []
        var wasLooking = false
        var lookingFor = 0.0
        for t in stride(from: 1000.0, through: 1300, by: 0.05) {
            guard let seen = attention.look(at: t, from: .rest) else {
                wasLooking = false
                continue
            }
            if !wasLooking { starts.append(t); lookingFor = 0 }
            wasLooking = true
            lookingFor += 0.05
            #expect(lookingFor <= PipAttention.leafSeconds + 0.06)
            // He looks at a leaf: one of home's leaves lies along his gaze.
            let aimed = VanAmbience.leaves(at: t - 1000).contains { leaf in
                let dx = leaf.x - eyes.x
                let dy = leaf.y - eyes.y
                let length = max(1, hypot(dx, dy))
                return length <= PipAttention.leafReach + 200 && (dx * seen.gaze.x + dy * seen.gaze.y) / (length * max(1e-9, hypot(seen.gaze.x, seen.gaze.y))) > 0.95
            }
            #expect(aimed, "at \(t)")
            // His head only follows a leaf above him.
            #expect(seen.head == 0 || seen.gaze.y < 0, "at \(t)")
        }
        #expect(starts.count >= 5)
        for (a, b) in zip(starts, starts.dropFirst()) {
            #expect(b - a >= PipAttention.leafEvery - 0.06)
        }
        // Without home's moving picture there are no leaves to follow.
        #expect(PipAttention.none.look(at: 1012, from: .rest) == nil)
    }

    @Test("A second touch takes his eyes from the first without a jump")
    func secondTouch() {
        let first = PipAttention.Touch(x: 1480, y: 1320, at: 50)
        let second = PipAttention.Touch(x: 950, y: 1450, at: 50.5)
        let attention = PipAttention(touches: [first, second])
        let gazes = stride(from: 50.3, through: 50.8, by: 1.0 / 240).map { PipIdle.pose(at: $0, attention: attention).body.gaze }
        for (a, b) in zip(gazes, gazes.dropFirst()) {
            #expect(hypot(b.x - a.x, b.y - a.y) < 0.2)
        }
        #expect(gazes[0].x > 0.6 && gazes[gazes.count - 1].x < -0.5)
    }

    @Test("Asked for several moments at once, he looks just as he does one at a time")
    func severalAtOnce() {
        let attention = PipAttention(touches: [PipAttention.Touch(x: 1400, y: 1400, at: 30)], ambienceStart: 0)
        let times = [30.1, 29.95, 31.2, 12.3, 55.0]
        #expect(attention.looks(atEach: times, from: .rest) == times.map { attention.looks(at: $0, from: .rest) })
    }

    @Test("Any time at all makes a frame of him idling, whenever he was touched and whenever home's leaves began")
    func oddTimes() {
        let odd = [1e300, -1e300, 1e298, 3.3e35, Double.greatestFiniteMagnitude, -.greatestFiniteMagnitude, .infinity, -.infinity, .nan, 1.2e9, -3]
        // Touches at each of them; and home's leaves falling since each of them.
        let touches = odd.map { PipAttention.Touch(x: 1400, y: 1400, at: $0) }
        let attentions = [PipAttention.none] + (odd + [0]).map { PipAttention(touches: touches, ambienceStart: $0) }
        for time in odd {
            for evening in [false, true] {
                for attention in attentions {
                    let pose = PipIdle.pose(at: time, evening: evening, attention: attention)
                    // An angle that isn't a number is not within its limit.
                    #expect(pose.body.isWithinLimits && pose.stretchX.isFinite && pose.stretchY.isFinite, "at \(time)")
                    #expect(pose.body.gaze.x.isFinite && pose.body.gaze.y.isFinite, "at \(time)")
                    #expect(pose == PipIdle.pose(at: time, evening: evening, attention: attention), "at \(time)")
                    for look in attention.looks(at: time, from: .rest) {
                        #expect(look.weight >= 0 && look.weight <= 1 && look.head >= 0 && look.head <= 1, "at \(time)")
                    }
                }
                #expect(PipIdle.blinkingPose(at: time, evening: evening).body.isWithinLimits, "at \(time)")
                #expect(PipIdle.body(at: time, evening: evening).isWithinLimits, "at \(time)")
                let changes = PipIdle.faceChanges(around: time, evening: evening)
                #expect(changes.allSatisfy { $0.isFinite }, "at \(time)")
                _ = PipBlink.isClosed(at: time, avoiding: changes + odd)
            }
        }
    }
}
