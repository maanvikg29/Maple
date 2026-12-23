import Foundation
import Testing
@testable import MapleCore

@Suite("Pip's fall from the maple when a session ends early: him, his basket, its leaves and the dust")
struct PipMovesTests {
    private let degree = Double.pi / 180

    /// The fall at 120 frames a second, and a little past its end.
    private func frames() -> [(time: Double, pose: PipPose)] {
        stride(from: 0.0, through: PipFall.seconds + 0.2, by: 1.0 / 120).map { ($0, PipFall.pose(at: $0)) }
    }

    /// How many times `values` change sign, leaving out values too small to see.
    private func signChanges(_ values: [Double]) -> Int {
        let signs = values.filter { abs($0) > 0.05 * degree }.map { $0 > 0 }
        return zip(signs, signs.dropFirst()).filter { $0 != $1 }.count
    }

    // MARK: Pip

    @Test("He never turns over as a whole: a pose is where he is, his squash, his feet and his body")
    func noTurn() {
        let labels = Mirror(reflecting: PipPose.seated).children.compactMap(\.label)
        #expect(labels.sorted() == ["body", "feet", "squash", "x", "y"])
        let pose = PipPose(x: 1, y: 2, squash: 0.9, feet: PipFeet.tucked, body: .rest)
        #expect(pose.x == 1 && pose.y == 2 && pose.squash == 0.9 && pose.feet == PipFeet.tucked && pose.body == .rest)
        #expect(PipPose.seated == PipPose(x: 0, y: 0, squash: 1, feet: .still, body: .rest))
    }

    @Test("It starts where he sits and ends on the grass at rest and content; out of range it holds its first or last frame")
    func ends() {
        #expect(PipFall.pose(at: 0) == .seated)
        #expect(PipFall.pose(at: -3) == .seated)
        #expect(PipFall.pose(at: .nan) == .seated)
        let end = PipFall.pose(at: PipFall.seconds)
        #expect(end.x == PipFall.landingX && end.y == PipFall.landingY)
        #expect(end.squash == 1 && end.feet == .still)
        var rest = PipBody.rest
        rest.face = end.body.face
        #expect(end.body == rest)
        #expect(end.body.face.main == .content)
        #expect(PipFall.pose(at: 99) == end)
    }

    @Test("Nothing passes its limit; he squashes no more than the fall's 25% and stretches no more than 8%")
    func limits() {
        for (time, pose) in frames() {
            #expect(pose.body.isWithinLimits, "at \(time)")
            #expect(pose.squash >= 0.75 - 1e-9 && pose.squash <= 1.08, "at \(time): \(pose.squash)")
        }
    }

    @Test("Nothing jumps or kinks from one frame to the next at 120 a second, his squash and head shake included")
    func smooth() {
        let all = frames().map { (time: $0.time, pose: PipMapleChecks.pose($0.pose.body, squash: $0.pose.squash)) }
        let kinks = PipMapleChecks.kinks(all)
        #expect(kinks.isEmpty, "\(kinks.prefix(5).joined(separator: "; "))")
    }

    @Test("Nor by where the frames fall: by the measure of everything he does at home, on two grids, his paw's cross-fade with it")
    func noSnaps() {
        PipNoSnaps.check("the fall", from: 0, through: PipFall.seconds + 2.5 / 120) { time in
            let pose = PipFall.pose(at: time)
            var scene = PipScene(pose: PipMapleChecks.pose(pose.body, squash: pose.squash))
            scene.handingOver = PipFall.pawOut(at: time)
            return scene
        }
    }

    @Test("His faces in turn: as drawn, surprised as he wobbles and drops, oops with its sweat drop once he's down, content once he has shaken it off")
    func faces() {
        let all = frames()
        #expect(PipMapleChecks.faces(all.map(\.pose.body.face)) == [.asDrawn, .surprised, .oops, .content])
        // It starts as he is up again: his eyes begin to change at 1.35 s, inside the blink that changes them.
        #expect(PipFall.pose(at: 1.34).body.face.main == .surprised && PipFall.pose(at: 1.35 + PipBlink.length).body.face.main == .oops)
        #expect(all.filter { $0.time > 1.45 && $0.time < 2.75 }.allSatisfy { $0.pose.body.face.main.sweat })
    }

    @Test("He drops feet first along the old path, never turning: arms up, ears flared, feet tucked, looking down, onto the grass at 1.05 s")
    func drop() {
        let mid = PipFall.pose(at: 0.7)
        #expect(mid.feet.near.tilt > 0.1 && mid.feet.far.lift > 4)
        #expect(mid.body.nearArm < -15 * degree && mid.body.farArm < -15 * degree)
        #expect(mid.body.nearEar > 5 * degree && mid.body.farEar < -5 * degree)
        #expect(mid.body.gaze.y > 0.4)
        #expect(mid.body.face.main == .surprised)
        // Quicker as he goes: half way through the drop he is a quarter of the way down.
        #expect(abs(PipFall.pose(at: 0.65).y - 232.5) < 1e-6 && abs(PipFall.pose(at: 0.65).x - 100) < 1e-6)
        var last = -1.0
        for (time, pose) in frames() {
            #expect(pose.y >= last - 1e-9, "at \(time)")
            last = pose.y
            if time < 1.04 { #expect(pose.y < PipFall.landingY, "at \(time)") }
            if time >= 1.05 {
                #expect(pose.x == PipFall.landingX && pose.y == PipFall.landingY && pose.feet == .still, "at \(time)")
            }
        }
    }

    @Test("He wobbles in the fork before he slips: his head one way and then the other, his arms waving")
    func wobble() {
        let before = frames().filter { $0.time < 0.25 }.map(\.pose.body)
        #expect(before.map(\.head).max()! > 3 * degree && before.map(\.head).min()! < -3 * degree)
        #expect(before.map(\.nearArm).min()! < -8 * degree && before.map(\.farArm).max()! > 4 * degree)
    }

    @Test("He lands in the big squash with the dust, and his belly springs back and wobbles before he stands still")
    func landing() {
        let all = frames()
        let landing = all.filter { $0.time >= 1.05 && $0.time <= 1.35 }.map(\.pose.squash)
        #expect(abs(landing.min()! - 0.75) < 0.002)
        #expect(abs(PipFall.pose(at: 1.2).squash - 0.75) < 1e-9)
        // His head nods with the squash and his ears flop.
        #expect(PipFall.pose(at: 1.2).body.head > 4 * degree)
        #expect(all.contains { $0.time > 1.05 && $0.time < 1.45 && $0.pose.body.nearEar < -4 * degree && $0.pose.body.farEar > 4 * degree })
        let belly = all.filter { $0.time > 1.35 && $0.time < 1.85 }.map(\.pose.squash)
        #expect(belly.max()! > 1.03 && belly.min()! < 0.99)
        #expect(all.filter { $0.time >= 1.86 }.allSatisfy { $0.pose.squash == 1 })
        #expect(PipFall.dust(at: 1.2).filter { $0.opacity > 0.05 }.count >= 4)
    }

    @Test("Up again he stands dazed, his head wobbling side to side less and less; then shakes it off, ears flapping, and is still")
    func dazed() {
        let all = frames()
        let wobble = all.filter { $0.time > 1.35 && $0.time < 2.4 }
        #expect(signChanges(wobble.map(\.pose.body.head)) >= 3)
        let early = wobble.filter { $0.time < 1.7 }.map { abs($0.pose.body.head) }.max()!
        let late = wobble.filter { $0.time > 2.0 }.map { abs($0.pose.body.head) }.max()!
        #expect(early > 3 * degree && late < early / 2)
        let shake = all.filter { $0.time > 2.4 && $0.time < 2.8 }
        #expect(signChanges(shake.map(\.pose.body.head)) >= 4)
        #expect(shake.map { abs($0.pose.body.head) }.max()! > 5 * degree)
        #expect(signChanges(all.filter { $0.time > 2.4 && $0.time < 3.0 }.map(\.pose.body.nearEar)) >= 3)
        #expect(all.filter { $0.time > 2.85 }.allSatisfy { abs($0.pose.body.head) < 0.01 * degree })
    }

    // MARK: The basket

    /// Where the pail's middle is, from Pip's seat.
    private func pailMiddle(_ time: Double) -> (x: Double, y: Double) {
        let pail = PipFall.pail(at: time)
        return (PipFall.pailX + pail.x, PipFall.pailY + pail.y)
    }

    /// How far the top of the pail's handle is from where his figure draws the paw that holds it, `PipFall.pawOut`'s
    /// reaching one: bent with his body and squashed about his feet, as `VanFilmStage` draws him. The numbers are his
    /// close-up's: his grip (636, 430), his feet (500, 690) and the middle of his square (495, 425), at the maple's 0.61.
    private func fromPaw(_ time: Double) -> Double {
        let pip = PipFall.pose(at: time)
        let grip = PipBend(body: pip.body, limb: .farArm).forward(PipBendPoint(636, 430))
        let paw = (
            x: pip.x + 0.61 * (5 + (grip.x - 500) * (1 + (1 - pip.squash) * 0.5)),
            y: pip.y + 0.61 * (265 + (grip.y - 690) * pip.squash)
        )
        // The handle's top from the pail's middle, upright: (446, 295) from (494, 476) in his square.
        let middle = pailMiddle(time)
        return hypot(middle.x - 0.61 * 48 - paw.x, middle.y - 0.61 * 181 - paw.y)
    }

    @Test("The basket stays in his paw, upright, until he slips, then flies off on its own, turns over and lands on its side")
    func pail() {
        #expect(PipFall.pail(at: 0) == .hanging)
        #expect(PipFall.pail(at: .nan) == .hanging)
        // In his paw it hangs from it, upright.
        for step in 0 ..< 30 {
            let time = Double(step) / 100
            #expect(fromPaw(time) < 0.5, "at \(time)")
            #expect(PipFall.pail(at: time).turn == 0)
        }
        // On its way down it is upside down for a moment, so the leaves pour out.
        let turns = stride(from: 0.3, through: 1.3, by: 0.01).map { PipFall.pail(at: $0).turn }
        #expect(turns.contains { cos($0) < -0.95 })
        // It ends on the grass to Pip's right, lying on its side with its mouth toward him, and stays there.
        let end = PipFall.pail(at: PipFall.seconds)
        let middle = pailMiddle(PipFall.seconds)
        #expect(middle.x > PipFall.landingX + 150)
        #expect(middle.y > PipFall.landingY && middle.y < PipFall.groundTop + 120)
        #expect(sin(end.turn) < -0.95)
        #expect(PipFall.pail(at: PipFall.seconds + 4) == end)
        // It is never below the grass.
        for step in 0 ... Int(PipFall.seconds * 100) {
            #expect(pailMiddle(Double(step) / 100).y < PipFall.groundTop + 120)
        }
    }

    @Test("His far paw is out holding the basket, and stays out, empty and raised with his other arm, until he lands; then it comes in gently inside the squash")
    func pawHoldsThePail() {
        for step in 0 ... 105 {
            #expect(PipFall.pawOut(at: Double(step) / 100) == 1, "at \(Double(step) / 100)")
        }
        #expect(PipFall.pawOut(at: 1.35) == 0 && PipFall.pawOut(at: PipFall.seconds) == 0)
        #expect(PipFall.pawOut(at: .nan) == 1)
        let easing = stride(from: 1.05, through: 1.36, by: 1.0 / 120).map { PipFall.pawOut(at: $0) }
        #expect(zip(easing, easing.dropFirst()).allSatisfy { $1 <= $0 && $0 - $1 < 0.15 })
    }

    @Test("The basket and the paw that holds it stay together until he lets go, wherever his wobble and his arms going up put it")
    func pailAtHisPaw() {
        for time in stride(from: 0.0, through: 0.34, by: 1.0 / 240) {
            #expect(fromPaw(time) < 0.5, "at \(time): \(fromPaw(time))")
            #expect(PipFall.pail(at: time).turn == 0, "at \(time)")
        }
        // His arm goes up and takes the basket with it.
        let rise = PipFall.pose(at: 0.34).y - PipFall.pail(at: 0.34).y
        #expect(rise > 3, "\(rise)")
        // Nothing jumps as he lets go: it leaves from his paw.
        let (held, flung) = (PipFall.pail(at: 0.34 - 1e-6), PipFall.pail(at: 0.34 + 1e-6))
        #expect(hypot(held.x - flung.x, held.y - flung.y) < 0.02)
    }

    @Test("The basket empties as its leaves pour out: lying on the grass it is not still heaped full")
    func pailEmpties() {
        #expect(PipFall.heapLeft(at: 0, from: 8) == 8)
        #expect(PipFall.heapLeft(at: 0.3, from: 5) == 5)
        #expect(PipFall.heapLeft(at: PipFall.seconds, from: 8) == 0)
        #expect(PipFall.heapLeft(at: 1.0, from: 0) == 0 && PipFall.heapLeft(at: .nan, from: 8) == 8)
        // It only goes down, and each leaf that has left the pail's mouth has left the heap.
        let left = stride(from: 0.0, through: PipFall.seconds, by: 0.01).map { PipFall.heapLeft(at: $0, from: 8) }
        #expect(zip(left, left.dropFirst()).allSatisfy { $1 <= $0 })
        for time in stride(from: 0.0, through: PipFall.seconds, by: 0.05) {
            let out = PipFall.spill(at: time).filter { $0.opacity > 0 }.count
            if out == PipFall.spillCount { #expect(PipFall.heapLeft(at: time, from: 8) == 0, "at \(time)") }
            if out == 0 { #expect(PipFall.heapLeft(at: time, from: 8) == 8, "at \(time)") }
        }
    }

    @Test("The leaves come out of the pail's mouth as it tips, never before")
    func spillStart() {
        let count = PipFall.spillCount
        #expect(count >= 16)
        #expect(PipFall.spill(at: 0).count == count)
        #expect(PipFall.spill(at: 0.4).allSatisfy { $0.opacity == 0 })
        for index in 0 ..< count {
            // The first moment each one shows, it is at the pail's mouth.
            guard let first = stride(from: 0.0, through: PipFall.seconds, by: 1.0 / 240)
                .first(where: { PipFall.spill(at: $0)[index].opacity > 0 }) else {
                Issue.record("Leaf \(index) never comes out")
                continue
            }
            let leaf = PipFall.spill(at: first)[index]
            let mouth = PipFall.mouth(at: first)
            #expect(hypot(leaf.x - mouth.x, leaf.y - mouth.y) < 45)
        }
    }

    @Test("They flutter down, side to side and tilting, and land scattered over the grass, where they stay")
    func spillFall() {
        let count = PipFall.spillCount
        let times = stride(from: 0.0, through: PipFall.seconds, by: 1.0 / 60).map { $0 }
        var swaying = 0
        for index in 0 ..< count {
            let path = times.map { PipFall.spill(at: $0)[index] }.filter { $0.opacity > 0 }
            // Side to side: its sideways movement changes direction on the way down.
            let steps = zip(path, path.dropFirst()).map { $1.x - $0.x }.filter { abs($0) > 0.01 }
            if zip(steps, steps.dropFirst()).contains(where: { $0 * $1 < 0 }) { swaying += 1 }
            // Never through the grass.
            #expect(path.allSatisfy { $0.y <= PipFall.groundBottom + 0.001 })
        }
        #expect(swaying >= count - 2)
        // Down by the end, on the grass, and still.
        let end = PipFall.spill(at: PipFall.seconds)
        #expect(end == PipFall.spill(at: PipFall.seconds + 5))
        for leaf in end {
            #expect(leaf.opacity == 1)
            #expect(leaf.y >= PipFall.groundTop - 0.001 && leaf.y <= PipFall.groundBottom + 0.001)
            #expect(leaf.x > PipFall.grassLeft && leaf.x < PipFall.grassRight)
            #expect((0 ..< 3).contains(leaf.colour))
            #expect(leaf.size > 0.5 && leaf.size < 1.3)
        }
        // Scattered, not in a heap.
        #expect(end.map(\.x).max()! - end.map(\.x).min()! > 350)
        #expect(PipFall.spill(at: 0.9) == PipFall.spill(at: 0.9))
        #expect(PipFall.spill(at: .nan) == PipFall.spill(at: 0))
    }

    @Test("A puff of dust where he lands, and a smaller one where the pail lands, gone soon after")
    func dust() {
        #expect(PipFall.dust(at: 0.9).allSatisfy { $0.opacity == 0 })
        let after = PipFall.dust(at: 1.2).filter { $0.opacity > 0.05 }
        #expect(after.count >= 4)
        // At his feet.
        #expect(after.allSatisfy { abs($0.y - (PipFall.landingY + 150)) < 120 })
        #expect(PipFall.dust(at: 2.4).allSatisfy { $0.opacity == 0 })
        #expect(PipFall.dust(at: 1.35).allSatisfy { $0.radius > 0 && $0.opacity <= 1 })
    }
}
