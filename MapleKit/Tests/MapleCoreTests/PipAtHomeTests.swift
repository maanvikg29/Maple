import Foundation
import Testing
@testable import MapleCore

extension PipScene {
    /// He is reaching for the hanging ladle behind him: his far paw is out while he faces left, away from it, with
    /// nothing in it. Something in his paw is within 20 px of it, and still there to see: at least 0.05 of its size and
    /// opacity.
    var reachesBehindHim: Bool {
        guard pose.facesLeft, handOut > 0.05 else { return false }
        let paw = pose.paw
        return !props.contains { hypot($0.x - paw.x, $0.y - paw.y) < 20 && $0.size >= 0.05 && $0.opacity >= 0.05 }
    }
}

@Suite("Pip at home: always a little alive, and the playful things he does")
struct PipAtHomeTests {
    private func frames(of act: PipAct, every step: Double = 1.0 / 60) -> [(time: Double, scene: PipScene)] {
        stride(from: 0, through: act.seconds, by: step).map { ($0, act.scene(at: $0)) }
    }

    private func shown(_ scene: PipScene, _ kind: PipProp.Kind) -> [PipProp] {
        scene.props.filter { $0.kind == kind && $0.opacity > 0.01 }
    }

    private func leaves(_ scene: PipScene) -> [PipProp] {
        scene.props.filter { prop in
            if case .leaf = prop.kind { return prop.opacity > 0.01 }
            return false
        }
    }

    // MARK: Standing

    @Test("Standing where the picture has him, nothing is moved: no props, the ladle on its knob, his eyes open")
    func rest() {
        let scene = PipScene.rest
        #expect(scene.pose.x == PipHome.standX && scene.pose.y == PipHome.standY)
        #expect(scene.pose.lift == 0 && scene.pose.turn == 0 && scene.pose.size == 1)
        #expect(scene.pose.stretchX == 1 && scene.pose.stretchY == 1)
        #expect(scene.pose.body == .rest)
        #expect(!scene.pose.body.face.main.eyesClosed && !scene.pose.facesLeft && scene.pose.shadow == 1)
        #expect(scene.props.isEmpty && scene.ladleTurn == nil && !scene.inBasket)
    }

    @Test("Always alive: on his spot he breathes, his head rising and falling, his tail swishes, his ear flicks and he looks about")
    func idle() {
        var tails: [Double] = []
        var flicks: [Double] = []
        var breaths: [Double] = []
        for step in 0 ..< 1200 {
            let pose = PipIdle.pose(at: Double(step) / 60)
            #expect(pose.x == PipHome.standX && pose.y == PipHome.standY && pose.lift == 0)
            #expect(pose.body.isWithinLimits && pose.body.chest == 0)
            tails.append(pose.body.tail)
            // His ears perk and droop together with his looks; what's left over is the far ear's flick.
            flicks.append(pose.body.farEar + pose.body.nearEar)
            breaths.append(pose.stretchY)
        }
        // The tail goes both ways, never far: its hidden edge must stay behind him.
        #expect(tails.min()! < -0.02 && tails.max()! > 0.02)
        #expect(tails.allSatisfy { abs($0) <= 0.05 })
        // The ear is still most of the time, and flicks now and then.
        #expect(flicks.filter { abs($0) < 1e-12 }.count > flicks.count / 2)
        #expect(flicks.contains { abs($0) > 0.06 })
        #expect(flicks.allSatisfy { abs($0) <= 0.13 })
        #expect(breaths.min()! < 0.997 && breaths.max()! > 1.003)
        #expect(breaths.allSatisfy { abs($0 - 1) <= 0.02 })
        // The same moment is always the same frame.
        #expect(PipIdle.pose(at: 3.21) == PipIdle.pose(at: 3.21))
        #expect(PipIdle.pose(at: .nan) == PipIdle.pose(at: 0))
    }

    @Test("Idle, his eyes go to a new spot every 2 to 4.5 s, quickly but never at once, and his head follows some looks",
          arguments: [false, true])
    func idleLooks(evening: Bool) throws {
        let step = 1.0 / 240
        // A minute with a face in the middle that closes his eyes.
        let shut = try #require(closedEyes(evening: evening, within: 300).first { $0.lowerBound > 30 })
        let frames = stride(from: shut.lowerBound - 30, through: shut.lowerBound + 30, by: step).map { (time: $0, body: PipIdle.body(at: $0, evening: evening)) }
        var starts: [Double] = []
        for index in 2 ..< frames.count {
            let a = frames[index - 2].body.gaze
            let b = frames[index - 1].body.gaze
            let c = frames[index].body.gaze
            let moved = hypot(c.x - b.x, c.y - b.y)
            // Between looks his eyes are exactly still.
            if moved > 0, hypot(b.x - a.x, b.y - a.y) == 0 { starts.append(frames[index - 1].time) }
            // Never at once: a move takes several frames.
            #expect(moved < 0.2, "at \(frames[index].time)")
        }
        #expect(starts.count >= 12)
        // Across a face that closes his eyes the next look waits until they are open: the only longer gaps, and not much
        // longer.
        for (a, b) in zip(starts, starts.dropFirst()) {
            let across = shut.lowerBound > a && shut.upperBound < b
            #expect(b - a >= 2 - 0.01 && b - a <= (across ? 7.2 : 4.5) + 0.01, "\(a) to \(b)")
        }
        // His head (less his breath) never moves in the first 0.14 s after his eyes do, follows some looks, within 6°.
        func tilt(_ t: Double) -> Double { PipIdle.body(at: t, evening: evening).head + 0.5 * degree * sin(2 * .pi * t / 3.4) }
        var followed = 0
        for start in starts {
            #expect(abs(tilt(start + 0.14) - tilt(start)) < 1e-9, "at \(start)")
            if abs(tilt(start + 0.5) - tilt(start)) > 0.5 * degree { followed += 1 }
        }
        #expect(followed >= 3)
        #expect(frames.allSatisfy { abs(tilt($0.time)) <= 6 * degree + 1e-9 })
    }

    @Test("Now and then a face passes: content or cheeky every 20 to 40 s; in the evening every 12 to 25 s, mostly sleepy")
    func idleFaces() {
        func passes(evening: Bool) -> [(time: Double, face: PipFace)] {
            var found: [(time: Double, face: PipFace)] = []
            var last = PipFace.asDrawn
            for t in stride(from: 0.0, through: 1200, by: 0.05) {
                let face = PipIdle.face(at: t, evening: evening).main
                // A change of open eyes passes through a blink; count a face once it holds.
                if face != last, face != .asDrawn, PipIdle.face(at: t + 0.2, evening: evening).main == face {
                    found.append((t, face))
                }
                last = face
            }
            return found
        }
        let day = passes(evening: false)
        #expect(day.count >= 25 && Set(day.map(\.face)).isSubset(of: [.content, .cheeky]))
        for (a, b) in zip(day, day.dropFirst()) {
            #expect(b.time - a.time >= 20 - 0.1 && b.time - a.time <= 40 + 0.1)
        }
        let evening = passes(evening: true)
        for (a, b) in zip(evening, evening.dropFirst()) {
            #expect(b.time - a.time >= 12 - 0.1 && b.time - a.time <= 25 + 0.1)
        }
        let sleepy = Double(evening.filter { $0.face == .sleepy }.count) / Double(evening.count)
        #expect(sleepy > 0.5 && sleepy < 0.85)
        // Most of the time he's as drawn.
        let drawn = stride(from: 0.0, through: 1200, by: 0.5).filter { PipIdle.face(at: $0, evening: false).main == .asDrawn }.count
        #expect(Double(drawn) / 2401 > 0.9)
    }

    @Test("His next passing face is known however soon it comes, so no blink lands on it or is cut short by it", arguments: [false, true])
    func nextFaceKnown(evening: Bool) {
        // One passing face starts in each stretch this long, some of them just after it begins.
        let every = evening ? 18.5 : 30.0
        var near = 0
        for index in 2 ..< 3000 {
            let begins = Double(index) * every
            // From inside the stretch its own face is known.
            let coming = PipIdle.faceChanges(around: begins + every / 2, evening: evening).filter { $0 > begins && $0 < begins + 0.45 }
            for change in coming {
                near += 1
                let known = PipIdle.faceChanges(around: begins - 0.01, evening: evening)
                #expect(known.contains { abs($0 - change) < 1e-6 }, "\(change) from \(begins - 0.01)")
                for t in stride(from: change - 0.3, to: change, by: 1.0 / 120) {
                    let face = PipIdle.blinkingPose(at: t, evening: evening).body.face.main
                    #expect(!face.eyesClosed, "blinks at \(t), \(change - t) s before a face")
                }
            }
        }
        #expect(near > 20, "\(near) faces just after a stretch began")
    }

    @Test("A place in the picture is on him or not, wherever he has gone")
    func contains() {
        let rest = PipHomePose.rest
        #expect(rest.contains(x: 1180, y: 1500))
        #expect(rest.contains(x: 1110, y: 1640))
        #expect(!rest.contains(x: 1400, y: 1500))
        #expect(!rest.contains(x: 1180, y: 1300))
        var away = rest
        away.x = 1560
        away.y = 1800
        #expect(away.contains(x: 1560, y: 1700))
        #expect(!away.contains(x: 1180, y: 1500))
        var up = rest
        up.lift = 200
        #expect(up.contains(x: 1180, y: 1300))
        #expect(!up.contains(x: 1180, y: 1640))
        #expect(!rest.contains(x: .nan, y: 1500))
    }

    // MARK: Every act

    @Test("Every act begins and ends with him standing as the picture has him", arguments: PipAct.allCases)
    func beginsAndEndsAtRest(act: PipAct) {
        #expect(act.seconds > 0.5)
        #expect(act.scene(at: 0) == .rest)
        #expect(act.scene(at: act.seconds) == .rest)
        #expect(act.scene(at: -4) == .rest)
        #expect(act.scene(at: act.seconds + 60) == .rest)
        #expect(act.scene(at: .nan) == .rest)
        #expect(act.scene(at: .infinity) == .rest)
    }

    @Test("No act makes him jump from place to place between frames, sink into the ground, or lose his shape",
          arguments: PipAct.allCases)
    func movesSmoothly(act: PipAct) {
        let frames = frames(of: act, every: 1.0 / 120)
        for (before, after) in zip(frames, frames.dropFirst()) {
            let a = before.scene.pose
            let b = after.scene.pose
            let moved = hypot(b.x - a.x, (b.y - b.lift) - (a.y - a.lift))
            #expect(moved < 14, "\(act) at \(after.time): moved \(moved)")
            #expect(abs(b.turn - a.turn) < 0.2, "\(act) at \(after.time)")
            #expect(abs(b.size - a.size) < 0.03, "\(act) at \(after.time)")
            #expect(abs(b.stretchY - a.stretchY) < 0.04, "\(act) at \(after.time)")
        }
        for frame in frames {
            let pose = frame.scene.pose
            #expect(pose.lift >= 0)
            #expect(pose.stretchX > 0.8 && pose.stretchX < 1.2 && pose.stretchY > 0.8 && pose.stretchY < 1.2)
            #expect(pose.size >= 0.55 && pose.size <= 1)
            #expect(pose.shadow >= 0 && pose.shadow <= 1)
            #expect(pose.x > 150 && pose.x < 1750 && pose.y > 1500 && pose.y < 1950)
            for prop in frame.scene.props {
                #expect(prop.opacity >= 0 && prop.opacity <= 1 && prop.size >= 0 && prop.size <= 1.6)
                #expect(prop.x.isFinite && prop.y.isFinite && prop.turn.isFinite)
            }
        }
    }

    @Test("The acts he does unprompted are the eight random ones: the hop and the dance wait for their cue")
    func unprompted() {
        #expect(Set(PipAct.unprompted) == [.juggle, .leafJump, .nap, .basket, .ladleTwirl, .rake, .stroll, .potter])
    }

    /// The frames in which he is walking: on the ground, between his stops, moving.
    private func walking(_ frames: [(time: Double, scene: PipScene)]) -> [(dx: Double, scene: PipScene)] {
        zip(frames, frames.dropFirst()).compactMap { before, after in
            let dx = after.scene.pose.x - before.scene.pose.x
            let dy = after.scene.pose.y - before.scene.pose.y
            guard hypot(dx, dy) > 0.6, after.scene.pose.lift < 12 else { return nil }
            return (dx, after.scene)
        }
    }

    @Test("A stroll: he hops out onto the grass and walks about it, step by step, stopping to look round, and comes home")
    func stroll() {
        // The owner, 28 Nov 2026: "have pip walk around like hes just stuck in one place with the animations".
        let frames = frames(of: .stroll)
        // He hops out past the bench at the start and home at the end; all the middle of it is out on the grass.
        let out = frames.filter { $0.time > 1.2 && $0.time < PipAct.stroll.seconds - 1.2 }
        #expect(out.allSatisfy { $0.scene.pose.x > 1450 })
        #expect(Double(out.count) / Double(frames.count) > 0.6)
        // Out there he walks, not hops: a long way, low to the ground.
        let steps = walking(out)
        let distance = zip(out, out.dropFirst()).reduce(0.0) { sum, pair in
            sum + hypot(pair.1.scene.pose.x - pair.0.scene.pose.x, pair.1.scene.pose.y - pair.0.scene.pose.y)
        }
        #expect(distance > 300)
        #expect(steps.count > out.count / 3)
        #expect(out.allSatisfy { $0.scene.pose.lift < 12 })
        // Step by step: he bobs up and down as he goes.
        let bobs = zip(steps, steps.dropFirst()).filter { $0.0.scene.pose.lift > 2 && $0.1.scene.pose.lift <= 2 }.count
        #expect(bobs >= 6)
        // He faces the way he walks.
        for step in steps where abs(step.dx) > 0.4 {
            #expect(step.scene.pose.facesLeft == (step.dx < 0))
        }
        // He stops to look round: a while out there without moving.
        let still = zip(out, out.dropFirst()).filter { hypot($0.1.scene.pose.x - $0.0.scene.pose.x, $0.1.scene.pose.y - $0.0.scene.pose.y) < 0.05 }
        #expect(still.count > 40)
        // Always on the lawn's top: the picture's own grass, not a box round it.
        #expect(out.allSatisfy { HomeGround.onLawn(x: $0.scene.pose.x, y: $0.scene.pose.y, margin: 8) })
    }

    @Test("Pottering: he walks along the van's floor to the cat, a heart pops up over it, and he walks back")
    func potter() {
        let frames = frames(of: .potter)
        // On the floor the whole time: no hops, never off it.
        #expect(frames.allSatisfy { $0.scene.pose.lift < 12 })
        #expect(frames.allSatisfy { $0.scene.pose.y > 1600 && $0.scene.pose.y < 1690 && $0.scene.pose.x > 1050 })
        #expect(frames.map(\.scene.pose.x).min()! < 1110)
        let steps = walking(frames)
        #expect(steps.contains { $0.dx < 0 } && steps.contains { $0.dx > 0 })
        for step in steps where abs(step.dx) > 0.4 {
            #expect(step.scene.pose.facesLeft == (step.dx < 0))
        }
        // A heart over the cat while he is by it.
        let hearts = frames.flatMap { shown($0.scene, .heart) }
        #expect(!hearts.isEmpty)
        #expect(hearts.allSatisfy { $0.x > 820 && $0.x < 1000 && $0.y < 1560 })
    }

    // MARK: The walk

    private let degree = Double.pi / 180

    /// When he comes to a stop on a walk and then stands there at least half a second: the first still frame after
    /// walking (not hopping: a hop covers more than 0.6 px a frame).
    private func stops(of act: PipAct) -> [Double] {
        let step = 1.0 / 240
        let frames = stride(from: 0.0, through: act.seconds, by: step).map { (time: $0, pose: act.rawPose(at: $0)) }
        var found: [Double] = []
        for index in 2 ..< frames.count - 1 {
            let p = frames[index - 2].pose
            let a = frames[index - 1].pose
            let b = frames[index].pose
            let c = frames[index + 1].pose
            let walking = hypot(a.x - p.x, a.y - p.y)
            guard walking > 0.2, walking < 0.6, a.lift < 1.5, hypot(b.x - a.x, b.y - a.y) < 0.6,
                  hypot(c.x - b.x, c.y - b.y) < 1e-9 else { continue }
            let later = act.rawPose(at: frames[index].time + 0.5)
            if hypot(later.x - b.x, later.y - b.y) < 1e-9 { found.append(frames[index].time) }
        }
        return found
    }

    @Test("Walking, he no longer rocks: no whole-body turn on a stroll or pottering")
    func walkNoRock() {
        for act in [PipAct.stroll, .potter] {
            #expect(stride(from: 0.0, through: act.seconds, by: 1.0 / 60).allSatisfy { act.pose(at: $0).turn == 0 }, "\(act)")
        }
    }

    @Test("Walking, his body dips as each foot lands, and his head bobs a moment after it")
    func walkHeadBobsAfterBody() {
        // The stroll's first leg begins at 1.15 s with a step every 0.42 s; at 1.57 s a foot lands.
        let landing = 1.57
        let lifts = [landing - 0.05, landing, landing + 0.05].map { PipAct.stroll.rawPose(at: $0).lift }
        #expect(lifts[1] < lifts[0] && lifts[1] < lifts[2])
        // Two steps apart his head's tilt toward each foot cancels, leaving the bob.
        func bob(_ t: Double) -> Double {
            (PipAct.stroll.rawPose(at: t).body.head + PipAct.stroll.rawPose(at: t + 0.42).body.head) / 2
        }
        #expect(bob(landing + 0.06) > bob(landing) && bob(landing + 0.06) > bob(landing + 0.12))
        #expect(abs(bob(landing + 0.06) - 1.5 * degree) < 0.2 * degree)
    }

    @Test("Walking, his near arm swings about 12° each way and his tail sways about 5°; his far paw rests")
    func walkArmsAndTail() {
        let leg = stride(from: 1.35, through: 2.31, by: 1.0 / 240).map { PipAct.stroll.pose(at: $0).body }
        let arms = leg.map(\.nearArm)
        #expect(arms.max()! - arms.min()! > 18 * degree && arms.allSatisfy { abs($0) < 14 * degree })
        let tails = leg.map(\.tail)
        #expect(tails.max()! - tails.min()! > 7 * degree && tails.allSatisfy { abs($0) < 8 * degree })
        #expect(leg.allSatisfy { abs($0.farArm) < 1.5 * degree })
        // He looks ahead where he's going while his eyes are open, before he shuts them contentedly at 1.5 s; shut,
        // they look nowhere.
        #expect(stride(from: 1.35, through: 1.4, by: 1.0 / 240).allSatisfy { PipAct.stroll.pose(at: $0).body.gaze.x > 0.5 })
        // And again once his eyes open, at 2.51 s, for the rest of the leg (it ends at 2.81 s).
        #expect(stride(from: 2.68, through: 2.8, by: 1.0 / 240).allSatisfy { PipAct.stroll.pose(at: $0).body.gaze.x > 0.5 })
        #expect(leg.filter(\.face.main.eyesClosed).allSatisfy { hypot($0.gaze.x, $0.gaze.y) < 0.3 })
    }

    @Test("Half a second after each stop, his ears, tail and arms are within 0.5° of the walk's, his squash within 0.3%")
    func walkSettlesAtStops() {
        for act in [PipAct.stroll, .potter] {
            let found = stops(of: act)
            #expect(!found.isEmpty, "\(act)")
            for stop in found {
                let t = stop + 0.5
                let followed = act.pose(at: t)
                let designed = act.rawPose(at: t)
                for (a, b) in [
                    (followed.body.nearEar, designed.body.nearEar), (followed.body.farEar, designed.body.farEar),
                    (followed.body.nearArm, designed.body.nearArm), (followed.body.farArm, designed.body.farArm),
                    (followed.body.tail, designed.body.tail),
                ] {
                    #expect(abs(a - b) < 0.5 * degree, "\(act) at \(t)")
                }
                #expect(abs(followed.stretchY - designed.stretchY) < 0.003, "\(act) at \(t)")
            }
        }
    }

    @Test("At a stop he looks round, eyes first and then his head, and looks ahead again as he sets off")
    func walkLooksRound() throws {
        // The stroll's first stop: under the van's side, where he looks up at the maple, for 1.3 s.
        let stop = try #require(stops(of: .stroll).first)
        let before = PipAct.stroll.pose(at: stop + 0.3).body
        #expect(before.gaze.y > -0.1 && abs(before.head) < 0.5 * degree)
        let eyesFirst = PipAct.stroll.pose(at: stop + 0.5).body
        #expect(eyesFirst.gaze.y < -0.5 && abs(eyesFirst.head) < 0.5 * degree)
        let looking = PipAct.stroll.pose(at: stop + 1.0).body
        #expect(looking.gaze.y < -0.6 && looking.head < -4 * degree && looking.nearEar > 1 * degree)
        let off = PipAct.stroll.pose(at: stop + 1.3 + 0.4).body
        #expect(off.gaze.y > -0.1 && off.gaze.x > 0.5)
    }

    @Test("Strolling and pottering faces: content mid-way along a longer leg and by the cat, eyes open to look round")
    func walkFaces() throws {
        #expect(PipAct.stroll.pose(at: 1.8).body.face.main == .content)
        let stop = try #require(stops(of: .stroll).first)
        #expect(PipAct.stroll.pose(at: stop + 1.0).body.face.main == .asDrawn)
        let cat = try #require(stops(of: .potter).first)
        #expect(PipAct.potter.pose(at: cat + 1.4).body.face.main == .content)
        #expect(PipAct.potter.pose(at: cat + 0.6).body.face.main == .asDrawn)
        #expect(PipAct.potter.pose(at: cat + 0.6).body.gaze.y > 0.4)
    }

    @Test("An act's pose is its scene's, and its moves can be asked for without its props")
    func poseWithoutProps() {
        for act in PipAct.allCases {
            for t in stride(from: 0.1, to: act.seconds, by: 0.7) {
                #expect(act.pose(at: t) == act.scene(at: t).pose, "\(act) at \(t)")
                let raw = act.rawPose(at: t)
                let pose = act.pose(at: t)
                #expect(raw.x == pose.x && raw.y == pose.y && raw.lift == pose.lift && raw.facesLeft == pose.facesLeft, "\(act) at \(t)")
            }
            #expect(act.rawPose(at: 0) == .rest && act.rawPose(at: act.seconds) == .rest && act.rawPose(at: .nan) == .rest)
        }
    }

    // MARK: The ground under him

    @Test("In every act, whenever his feet are down they are on something: the lawn, the van's floor or the bench",
          arguments: PipAct.allCases)
    func feetOnGround(act: PipAct) {
        for t in stride(from: 0.0, through: act.seconds, by: 1.0 / 60) {
            let scene = act.scene(at: t)
            let pose = scene.pose
            // In the air, or in the leaf basket (smaller).
            guard pose.lift < 0.5, pose.size == 1, !scene.inBasket else { continue }
            #expect(HomeGround.surface(x: pose.x, y: pose.y) != nil, "\(act) at \(t): (\(pose.x), \(pose.y))")
        }
    }

    @Test("On a stroll every step is on the lawn, and so is each place he stops")
    func strollOnLawn() {
        let found = stops(of: .stroll)
        #expect(found.count >= 2)
        for stop in found {
            let pose = PipAct.stroll.rawPose(at: stop)
            #expect(HomeGround.onLawn(x: pose.x, y: pose.y, margin: 20), "stop at \(stop): (\(pose.x), \(pose.y))")
        }
        for t in stride(from: 1.2, through: PipAct.stroll.seconds - 1.2, by: 1.0 / 60) {
            let pose = PipAct.stroll.rawPose(at: t)
            #expect(HomeGround.onLawn(x: pose.x, y: pose.y, margin: 8), "at \(t)")
        }
    }

    @Test("Raking, he stands on the lawn and every leaf lies on it, scattered and in the pile")
    func rakeOnLawn() {
        for t in stride(from: 1.0, through: 6.5, by: 0.1) {
            let scene = PipAct.rake.scene(at: t)
            #expect(HomeGround.onLawn(x: scene.pose.x, y: scene.pose.y, margin: 20), "at \(t)")
            let lying = leaves(scene)
            #expect(lying.count == 6, "at \(t)")
            for leaf in lying {
                #expect(HomeGround.onLawn(x: leaf.x, y: leaf.y, margin: 20), "leaf at \(t): (\(leaf.x), \(leaf.y))")
            }
        }
        // He faces the leaves: they are on his left, and he turns to them as he lands.
        #expect(PipAct.rake.scene(at: 3).pose.facesLeft)
        #expect(leaves(PipAct.rake.scene(at: 3)).allSatisfy { $0.x < PipAct.rake.scene(at: 3).pose.x })
    }

    // MARK: His far arms

    @Test("His two far-arm drawings cross-fade: there is never a second solid arm")
    func farArmsCrossFade() {
        for out in [0.0, 0.25, 0.5, 0.93, 1.0] {
            let arms = PipScene.farArms(handOut: out)
            #expect(abs(arms.resting + arms.reaching - 1) < 1e-12)
            #expect(arms.reaching == out)
        }
        #expect(PipScene.farArms(handOut: .nan).resting == 1 && PipScene.farArms(handOut: 7).reaching == 1)
        #expect(PipScene.farArms(handOut: -2).reaching == 0)
    }

    // MARK: Each act

    @Test("Tapped, he hops on the spot and three hearts pop up and fade")
    func hop() {
        let frames = frames(of: .hop)
        #expect(frames.map(\.scene.pose.lift).max()! > 50)
        #expect(frames.allSatisfy { $0.scene.pose.x == PipHome.standX && $0.scene.pose.y == PipHome.standY })
        #expect(frames.map { shown($0.scene, .heart).count }.max() == 3)
        // He squashes as he lands.
        #expect(frames.map(\.scene.pose.stretchY).min()! < 0.95)
        // The hearts rise.
        let first = frames.first { !shown($0.scene, .heart).isEmpty }!.scene.props[0]
        let later = frames.last { !shown($0.scene, .heart).isEmpty }!.scene.props[0]
        #expect(later.y < first.y - 30)
    }

    @Test("The happy dance: he sways both ways on his spot with little bounces, and music notes drift up")
    func dance() {
        let frames = frames(of: .dance)
        #expect(frames.map(\.scene.pose.body.chest).min()! < -0.05 && frames.map(\.scene.pose.body.chest).max()! > 0.05)
        #expect(frames.allSatisfy { $0.scene.pose.turn == 0 })
        #expect(frames.allSatisfy { abs($0.scene.pose.x - PipHome.standX) < 40 && $0.scene.pose.y == PipHome.standY })
        #expect(frames.map(\.scene.pose.lift).max()! > 8)
        #expect(frames.map { shown($0.scene, .note).count }.max()! >= 2)
    }

    @Test("He takes the ladle off its knob, spins it twice round in his paw and hangs it back just as it was")
    func ladleTwirl() {
        let frames = frames(of: .ladleTwirl)
        let turns = frames.compactMap(\.scene.ladleTurn)
        #expect(turns.count > frames.count / 2)
        #expect(turns.first! < 0.05)
        #expect(abs(turns.max()! - 4 * .pi) < 0.05)
        // It only ever turns one way.
        #expect(zip(turns, turns.dropFirst()).allSatisfy { $1 >= $0 - 1e-9 })
        // In his paw it is where it hangs: he stays by the cabinet.
        #expect(frames.allSatisfy { abs($0.scene.pose.x - PipHome.standX) < 12 })
    }

    @Test("Juggling: three leaves, one of each colour, go round above his paws")
    func juggle() {
        let frames = frames(of: .juggle)
        let middle = PipAct.juggle.scene(at: PipAct.juggle.seconds / 2)
        let three = leaves(middle)
        #expect(three.count == 3)
        #expect(Set(three.map(\.kind)) == [.leaf(0), .leaf(1), .leaf(2)])
        // Never two in the same place.
        #expect(hypot(three[0].x - three[1].x, three[0].y - three[1].y) > 20)
        #expect(hypot(three[1].x - three[2].x, three[1].y - three[2].y) > 20)
        for frame in frames {
            for leaf in leaves(frame.scene) {
                #expect(leaf.y < PipHome.standY - 70 && leaf.y > PipHome.standY - 330)
                #expect(abs(leaf.x - PipHome.standX) < 100)
            }
        }
        // They go higher than his head.
        #expect(frames.flatMap { leaves($0.scene) }.map(\.y).min()! < PipHome.standY - 270)
    }

    @Test("He runs out onto the grass, jumps for a falling leaf, catches it and brings it back")
    func leafJump() {
        let frames = frames(of: .leafJump)
        let out = frames.filter { $0.scene.pose.x > 1500 }
        #expect(!out.isEmpty)
        // The jump is out there, not on the way.
        #expect(out.map(\.scene.pose.lift).max()! > 120)
        #expect(frames.filter { $0.scene.pose.x < 1400 }.map(\.scene.pose.lift).max()! < 90)
        // One leaf: it falls first, then is in his paw.
        #expect(frames.allSatisfy { leaves($0.scene).count <= 1 })
        let falling = frames.filter { !leaves($0.scene).isEmpty }
        #expect(falling.first!.scene.props[0].y < 1300)
        // He faces the way he hops: left on the way home, right again at the end.
        let home = frames.filter { $0.time > PipAct.leafJump.seconds - 1.6 && $0.time < PipAct.leafJump.seconds - 0.6 }
        #expect(home.allSatisfy { $0.scene.pose.facesLeft })
        #expect(frames.filter { $0.time < 2 }.allSatisfy { !$0.scene.pose.facesLeft })
    }

    @Test("Raking: out on the grass he sweeps a rake back and forth, and the scattered leaves end up in one pile")
    func rake() {
        let frames = frames(of: .rake)
        let raking = frames.filter { !shown($0.scene, .rake).isEmpty }
        #expect(raking.count > frames.count / 2)
        #expect(raking.allSatisfy { $0.scene.pose.x > 1450 })
        // The rake is in his paw, and swings.
        let swing = raking.map { shown($0.scene, .rake)[0].turn }
        #expect(swing.max()! - swing.min()! > 0.25)
        for frame in raking {
            let rake = shown(frame.scene, .rake)[0]
            let paw = frame.scene.pose.paw
            #expect(abs(rake.x - paw.x) < 1e-9 && abs(rake.y - paw.y) < 1e-9)
        }
        func spread(_ scene: PipScene) -> Double {
            let all = leaves(scene)
            let cx = all.map(\.x).reduce(0, +) / Double(all.count)
            let cy = all.map(\.y).reduce(0, +) / Double(all.count)
            return all.map { hypot($0.x - cx, $0.y - cy) }.max()!
        }
        let before = raking.first!.scene
        let after = raking.last!.scene
        #expect(leaves(before).count >= 5 && leaves(after).count == leaves(before).count)
        #expect(spread(after) < spread(before) / 2)
        #expect(spread(after) < 45)
    }

    @Test("The nap: a yawn and a stretch, he nods off where he stands, sleeps with z's rising from his head, and wakes with a hop")
    func nap() {
        let act = PipAct.nap
        let frames = frames(of: act)
        // He stays at his spot, upright: no lying down by the cat any more.
        #expect(frames.allSatisfy { $0.scene.pose.x == PipHome.standX && $0.scene.pose.y == PipHome.standY && $0.scene.pose.turn == 0 })
        // The yawn: arms up, chest and head back, ^ ^ eyes and an o mouth.
        let yawn = act.pose(at: 0.45)
        #expect(yawn.body.nearArm < -15 * degree && yawn.body.chest < -3 * degree && yawn.body.head < -4 * degree)
        #expect(yawn.body.face.main == .yawn)
        // Nodding off: sleepy, his head sinking forward, his ears drooping.
        let nodding = act.pose(at: 1.5)
        #expect(nodding.body.face.main == .sleepy && nodding.body.head > 4 * degree && nodding.body.nearEar < -4 * degree)
        // Asleep for all the middle of it, his head rising and falling with each breath.
        let wakes = act.wakesAt!
        let middle = frames.filter { $0.time > 2.5 && $0.time < wakes - 0.4 }
        #expect(middle.allSatisfy { $0.scene.pose.body.face.main == .content })
        let heads = middle.map(\.scene.pose.body.head)
        #expect(heads.max()! <= 9 * degree && heads.max()! - heads.min()! > 1 * degree)
        let breaths = middle.map(\.scene.pose.stretchY)
        #expect(breaths.max()! - breaths.min()! > 0.02)
        #expect(middle.contains { !shown($0.scene, .zed).isEmpty })
        // The z's rise from his head, and only while he sleeps.
        for frame in frames {
            for zed in shown(frame.scene, .zed) {
                #expect(abs(zed.x - PipHome.standX) < 80 && zed.y < PipHome.standY - 220)
            }
        }
        #expect(frames.filter { !$0.scene.pose.body.face.main.eyesClosed }.allSatisfy { shown($0.scene, .zed).isEmpty })
        // Waking: his head pops up past level, his ears perk, his eyes open and blink, and a little hop.
        #expect(act.pose(at: wakes + 0.35).body.head < -1 * degree)
        #expect(act.pose(at: wakes + 0.35).body.nearEar > 2 * degree)
        #expect(act.pose(at: wakes + 0.38).body.face.main == .asDrawn)
        #expect(act.pose(at: wakes + 0.52).body.face.main == .content)
        #expect(act.pose(at: wakes + 0.8).body.face.main == .asDrawn)
        #expect(frames.filter { $0.time > wakes + 0.9 }.map(\.scene.pose.lift).max()! > 20)
        // It is the long one, and waking is the end of it.
        #expect(act.seconds >= 12)
        #expect(wakes > act.seconds - 2 && wakes < act.seconds)
        #expect(PipAct.allCases.filter { $0 != .nap }.allSatisfy { $0.wakesAt == nil && $0.seconds < 10 })
    }

    @Test("He lets go of the ladle to stretch, and has hold of it again before he is asleep")
    func napLetsGo() {
        let frames = frames(of: .nap, every: 1.0 / 120)
        // The ladle stays on its knob: whenever his far arm is more than 4° from rest his paw is off it.
        let raised = frames.filter { abs($0.scene.pose.body.farArm) > 4 * degree }
        #expect(raised.contains { $0.scene.pose.body.farArm < -15 * degree })
        for frame in raised {
            #expect(frame.scene.handOut < 0.05, "at \(frame.time): his arm is \(frame.scene.pose.body.farArm / degree)° up, his paw \(frame.scene.handOut) out")
        }
        // Once each way: off it as the yawn starts, back on it as he nods off, and holding it all the while he sleeps.
        let nodding = frames.filter { $0.time < 1.8 }.map(\.scene.handOut)
        let off = nodding.firstIndex(of: nodding.min()!)!
        #expect(zip(nodding[...off], nodding[...off].dropFirst()).allSatisfy { $1 <= $0 })
        #expect(zip(nodding[off...], nodding[off...].dropFirst()).allSatisfy { $1 >= $0 })
        #expect(frames.filter { $0.time >= 1.8 && $0.time <= PipAct.nap.wakesAt! + 0.6 }.allSatisfy { $0.scene.handOut == 1 })
    }

    @Test("Each z rises from the top of his sleeping head, wherever that is")
    func napZedsFromHisHead() {
        var risen = 0
        for frame in frames(of: .nap, every: 1.0 / 120) {
            let top = frame.scene.pose.headTop
            // Just come up: a z grows as it rises, from 0.55 of its size.
            for zed in shown(frame.scene, .zed) where zed.size < 0.58 {
                risen += 1
                #expect(hypot(zed.x - top.x, zed.y - top.y) < 12, "at \(frame.time): (\(zed.x), \(zed.y)), his head's top (\(top.x), \(top.y))")
            }
        }
        #expect(risen > 50)
    }

    @Test("The basket: he leaps into the leaf basket, pops up smaller with a leaf on his head, and leaps home")
    func basket() {
        let frames = frames(of: .basket)
        let inside = frames.filter(\.scene.inBasket)
        #expect(Double(inside.count) / Double(frames.count) > 0.4)
        for frame in inside {
            #expect(abs(frame.scene.pose.x - PipHome.basketX) < 60)
            #expect(frame.scene.pose.size < 0.75)
        }
        // Standing at home he is never behind the basket's front, and he is his own size.
        #expect(frames.filter { $0.scene.pose.x > 900 }.allSatisfy { !$0.scene.inBasket })
        // The leap is high, and he stays upright in it: no somersault (the owner, 29 Nov 2026: "remove pip doing rotation").
        #expect(frames.map(\.scene.pose.lift).max()! > 250)
        #expect(frames.map { abs($0.scene.pose.turn) }.max()! < 0.2)
        // Popped up, a leaf sits on his head.
        let up = inside.filter { $0.scene.pose.y < PipHome.basketY + 5 && $0.scene.pose.lift == 0 }
        #expect(!up.isEmpty)
        #expect(up.contains { frame in
            leaves(frame.scene).contains { $0.inFront && abs($0.x - frame.scene.pose.x) < 30 && $0.y < frame.scene.pose.y - 130 }
        })
    }

    @Test("Each act's faces come in the spec's order", arguments: [
        (PipAct.hop, [PipFace.surprised, .happy, .asDrawn]),
        (PipAct.juggle, [PipFace.asDrawn, .focused, .happy, .asDrawn]),
        (PipAct.leafJump, [PipFace.asDrawn, .surprised, .happy, .asDrawn]),
        (PipAct.basket, [PipFace.cheeky, .asDrawn, .happy, .asDrawn]),
        (PipAct.ladleTwirl, [PipFace.cheeky, .asDrawn]),
        (PipAct.dance, [PipFace.happy, .asDrawn]),
        (PipAct.rake, [PipFace.asDrawn, .focused, .content, .asDrawn]),
        (PipAct.nap, [PipFace.yawn, .sleepy, .content, .asDrawn, .content, .asDrawn]),
    ])
    func facesInOrder(act: PipAct, faces: [PipFace]) {
        #expect(act.faces.keys.map(\.face) == faces)
        let keys = act.faces.keys
        #expect(zip(keys, keys.dropFirst()).allSatisfy { $1.time - $0.time >= 0.15 })
        // Back to his own face well before the end, so he ends as the picture has him.
        #expect(keys.last!.time <= act.seconds - 0.2)
    }

    @Test("Twirling the ladle, his head and eyes follow its bowl round while his far paw turns it")
    func ladleBody() {
        // The bowl is up at 0.953 s and down again at 1.3 s.
        #expect(PipAct.ladleTwirl.pose(at: 0.953).body.gaze.y < -0.3)
        #expect(PipAct.ladleTwirl.pose(at: 1.3).body.gaze.y > 0.3)
        #expect(PipAct.ladleTwirl.pose(at: 1.45).body.head > 3 * degree)
        let busy = stride(from: 0.5, through: 2.2, by: 1.0 / 120).map { PipAct.ladleTwirl.pose(at: $0) }
        // His far paw turns it (spec §2.5: "His paw turns the ladle"): his arm circles twice, with the ladle.
        #expect(busy.allSatisfy { $0.turn == 0 })
        let arms = busy.map(\.body.farArm)
        #expect(arms.max()! > 10 * degree && arms.min()! < -10 * degree)
        // Out to the side at a quarter turn (0.74 s), and through the middle when the bowl is straight up (0.953 s)
        // and straight down again (1.3 s).
        #expect(PipAct.ladleTwirl.rawPose(at: 0.74).body.farArm > 10 * degree)
        #expect(abs(PipAct.ladleTwirl.rawPose(at: 0.953).body.farArm) < 2 * degree)
        #expect(abs(PipAct.ladleTwirl.rawPose(at: 1.3).body.farArm) < 2 * degree)
        #expect(busy.allSatisfy { $0.body.face.main == .cheeky })
    }

    @Test("Dancing he sways from the waist, bops his head, waves his near arm, flops his ears and wags his tail, happy")
    func danceBody() {
        let moving = stride(from: 0.5, through: 2.5, by: 1.0 / 120).map { PipAct.dance.pose(at: $0).body }
        #expect(moving.map(\.chest).max()! > 3 * degree && moving.map(\.chest).min()! < -3 * degree)
        #expect(moving.map(\.head).max()! - moving.map(\.head).min()! > 8 * degree)
        #expect(moving.map(\.nearArm).min()! < -18 * degree)
        #expect(moving.map(\.nearEar).max()! - moving.map(\.nearEar).min()! > 8 * degree)
        #expect(moving.map(\.tail).max()! - moving.map(\.tail).min()! > 9 * degree)
        #expect(moving.allSatisfy { $0.face.main == .happy })
    }

    @Test("Raking, his far paw pulls each sweep with the rake in it, his head looks down at the leaves, and he grips it")
    func rakeBody() {
        let sweeping = stride(from: 1.4, through: 5.6, by: 1.0 / 120).map { PipAct.rake.scene(at: $0) }
        let arms = sweeping.map(\.pose.body.farArm)
        #expect(arms.max()! - arms.min()! > 20 * degree)
        #expect(sweeping.allSatisfy { $0.pose.body.head > 4 * degree && $0.pose.body.gaze.y > 0.5 })
        #expect(sweeping.allSatisfy { $0.handOut == 1 && $0.pose.turn == 0 })
        #expect(PipAct.rake.pose(at: 3).body.face.main == .focused)
        #expect(PipAct.rake.pose(at: 6.0).body.face.main == .content)
    }

    @Test("The rake's tines are on the lawn all the while it is out and his feet are down, and reach every leaf's way to the pile")
    func rakeHeadOnLawn() {
        var reach = (left: Double.infinity, right: -Double.infinity)
        var inAir = 0
        // It is at its full size from 1.2 to 6.2 s, his proud hop at the end included.
        for t in stride(from: 1.2, through: 6.2, by: 1.0 / 120) {
            let scene = PipAct.rake.scene(at: t)
            let rake = shown(scene, .rake)[0]
            #expect(scene.pose.facesLeft && rake.size > 0.999, "at \(t)")
            for point in PipRake.ground(x: rake.x, y: rake.y, turn: rake.turn, size: rake.size) {
                if scene.pose.lift == 0 {
                    #expect(HomeGround.onLawn(x: point.x, y: point.y), "at \(t): (\(point.x), \(point.y))")
                    reach = (min(reach.left, point.x), max(reach.right, point.x))
                } else {
                    // Off the grass with him, but never over the van: right of x 1390 its lowest is the front tyre's
                    // foot, at y 1618.
                    inAir += 1
                    #expect(point.x > 1390 && point.y > 1620, "in the air at \(t): (\(point.x), \(point.y))")
                }
            }
        }
        #expect(inAir > 0)
        let lying = (leaves(PipAct.rake.scene(at: 1.25)) + leaves(PipAct.rake.scene(at: 5.75))).map(\.x)
        #expect(reach.left < lying.min()! && reach.right > lying.max()!)
    }

    @Test("The rake's own measurements")
    func rakeDrawing() {
        // Gripped 12 px from the top of its handle, so the handle's top is at his fist, not across his cheek.
        #expect(PipRake.grip == 12 && PipRake.length == 300)
        // As its picture has it: the outer tines end 42 px either side, 270 px down, and the middle one 290 px down.
        let straight = PipRake.ground(x: 100, y: 100, turn: 0)
        #expect(straight.count == 7)
        #expect(straight.map(\.y).min()! == 100 + 258 && straight.map(\.y).max()! == 100 + 278)
        #expect(straight.map(\.x).min()! == 100 - 42 && straight.map(\.x).max()! == 100 + 42)
        // Turned a quarter turn clockwise on the screen, its head is to the left of his paw.
        let turned = PipRake.ground(x: 100, y: 100, turn: .pi / 2)
        #expect(turned.allSatisfy { $0.x < 100 - 250 })
    }

    @Test("To dance he lets go of the ladle once and takes hold again once: his far paw never flickers")
    func danceLetsGo() throws {
        let out = stride(from: 0.0, through: PipAct.dance.seconds, by: 1.0 / 120).map { PipAct.dance.scene(at: $0).handOut }
        #expect(out.first == 1)
        let first = try #require(out.firstIndex(of: 0))
        let last = try #require(out.lastIndex(of: 0))
        #expect(Double(last - first) / 120 > PipAct.dance.seconds - 1.0)
        #expect(out[first ... last].allSatisfy { $0 == 0 })
        #expect(zip(out[...first], out[...first].dropFirst()).allSatisfy { $1 <= $0 + 1e-9 })
        #expect(zip(out[last...], out[last...].dropFirst()).allSatisfy { $1 >= $0 - 1e-9 })
        #expect(PipAct.dance.scene(at: PipAct.dance.seconds - 0.02).handOut > 0.9)
    }

    @Test("Tapped, he hops with his ears perking at the top and his arms up a little, looking at the hearts")
    func hopBody() {
        let top = PipAct.hop.pose(at: 0.41).body
        #expect(top.nearEar > 3 * degree && top.farEar < -3 * degree)
        #expect(top.nearArm < -5 * degree && top.farArm < -5 * degree)
        // He looks at the first heart, which is beside him at the height of his eyes, not up at the sky.
        #expect(top.head < -1 * degree && top.gaze.x > 0.5 && abs(top.gaze.y) < 0.5)
        #expect(PipAct.hop.pose(at: 0.41).body.face.main == .surprised)
        #expect(PipAct.hop.pose(at: 0.9).body.face.main == .happy)
    }

    @Test("Juggling, his eyes follow the leaves round and his head follows his eyes; his arms toss and catch")
    func juggleBody() {
        // Leaf 0 is tossed at 1.2 s: it is at the top of its throw at 1.56 s and low between his paws at 2.184 s.
        let high = PipAct.juggle.pose(at: 1.56).body
        #expect(high.gaze.y < -0.6)
        #expect(PipAct.juggle.pose(at: 1.56 + 0.15).body.head < -3 * degree)
        let low = PipAct.juggle.pose(at: 2.184).body
        #expect(low.gaze.y > 0.5)
        let busy = stride(from: 1.0, through: 3.8, by: 1.0 / 120).map { PipAct.juggle.pose(at: $0).body }
        #expect(busy.map(\.nearArm).min()! < -10 * degree && busy.map(\.farArm).min()! < -6 * degree)
        #expect(busy.allSatisfy { $0.face.main == .focused || $0.face.main.eyesClosed })
        #expect(stride(from: 0.0, through: PipAct.juggle.seconds, by: 1.0 / 60).allSatisfy { PipAct.juggle.pose(at: $0).turn == 0 })
    }

    @Test("The leaf jump: he leans right back and looks up, follows the leaf down, jumps arms up, wiggles his head when he has it")
    func leafJumpBody() {
        let watching = PipAct.leafJump.pose(at: 1.5).body
        #expect(watching.chest < -3 * degree && watching.head < -6 * degree && watching.gaze.y < -0.5)
        let top = PipAct.leafJump.pose(at: 2.35).body
        #expect(top.nearArm < -15 * degree && top.farArm < -15 * degree && top.chest < -2 * degree)
        let wiggle = stride(from: 3.0, through: 3.8, by: 1.0 / 120).map { PipAct.leafJump.pose(at: $0).body }
        #expect(wiggle.map(\.head).max()! - wiggle.map(\.head).min()! > 6 * degree)
        #expect(wiggle.map(\.nearEar).max()! - wiggle.map(\.nearEar).min()! > 8 * degree)
        #expect(PipAct.leafJump.pose(at: 1.9).body.face.main == .surprised)
        #expect(PipAct.leafJump.pose(at: 2.6).body.face.main == .happy)
        #expect(stride(from: 0.0, through: PipAct.leafJump.seconds, by: 1.0 / 60).allSatisfy { PipAct.leafJump.pose(at: $0).turn == 0 })
    }

    @Test("He holds the caught leaf in his reaching paw, which comes out to grip it and goes back after")
    func leafJumpGrip() {
        #expect(PipAct.leafJump.scene(at: 1.2).handOut == 0)
        for t in stride(from: 2.4, through: 4.9, by: 0.05) {
            let scene = PipAct.leafJump.scene(at: t)
            #expect(scene.handOut == 1, "at \(t)")
            let leaf = leaves(scene)[0]
            let paw = scene.pose.paw
            #expect(abs(leaf.x - paw.x) < 1e-9 && abs(leaf.y - (paw.y - 10)) < 1e-9, "at \(t)")
        }
        // Still there as he tucks it away and his paw goes down, until it is gone at 5.0 s.
        for t in stride(from: 4.9, to: 4.995, by: 1.0 / 120) {
            let scene = PipAct.leafJump.scene(at: t)
            let leaf = leaves(scene)[0]
            let paw = scene.pose.paw
            #expect(abs(leaf.x - paw.x) < 1e-9 && abs(leaf.y - (paw.y - 10)) < 1e-9, "at \(t)")
        }
        let reaching = PipAct.leafJump.scene(at: 2.25).handOut
        #expect(reaching > 0 && reaching < 1)
    }

    @Test("In the basket he looks round with his head and eyes, upright, and the leaf on his head tilts with his head")
    func basketBody() {
        let looking = stride(from: 2.8, through: 4.1, by: 1.0 / 120).map { PipAct.basket.scene(at: $0) }
        #expect(looking.map(\.pose.body.head).max()! - looking.map(\.pose.body.head).min()! > 5 * degree)
        #expect(looking.map(\.pose.body.gaze.x).max()! - looking.map(\.pose.body.gaze.x).min()! > 1)
        #expect(looking.allSatisfy { $0.pose.turn == 0 })
        for scene in looking {
            let leaf = leaves(scene)[0]
            #expect(abs(leaf.turn - (0.3 + scene.pose.body.head)) < 1e-9)
            let top = scene.pose.headTop
            #expect(abs(leaf.x - top.x) < 1e-9 && abs(leaf.y - top.y) < 1e-9)
        }
    }

    @Test("A point of his drawing goes where his body puts it: his paw at rest is where the picture has it")
    func place() {
        let rest = PipHomePose.rest
        let paw = rest.paw
        #expect(abs(paw.x - (rest.x + PipHome.pawX)) < 1e-9 && abs(paw.y - (rest.y + PipHome.pawY)) < 1e-9)
        var left = rest
        left.facesLeft = true
        left.size = 0.5
        left.lift = 40
        #expect(abs(left.paw.x - (rest.x - PipHome.pawX * 0.5)) < 1e-9)
        #expect(abs(left.paw.y - (rest.y - 40 + PipHome.pawY * 0.5)) < 1e-9)
        var reaching = rest
        reaching.body.farArm = -20 * degree
        #expect(reaching.paw.y < rest.paw.y - 3)
        // The top of his head, which goes forward and down as he nods.
        #expect(abs(rest.headTop.x - (rest.x + 18)) < 1e-9 && abs(rest.headTop.y - (rest.y - 254)) < 1e-9)
        var nodding = rest
        nodding.body.head = 8 * degree
        #expect(nodding.headTop.x > rest.headTop.x + 10 && nodding.headTop.y > rest.headTop.y)
    }

    @Test("His far paw comes out to grip what an act puts in it, but never while he is held")
    func grip() {
        var away = PipHomePose.rest
        away.x -= 300
        #expect(PipScene(pose: away, grip: 0.6).handOut == 0.6)
        #expect(PipScene(pose: away, grip: .nan).handOut == 0)
        #expect(PipScene(pose: away, isHeld: true, grip: 1).handOut == 0)
        #expect(PipScene(pose: away, grip: 0.6, letGo: 1).handOut == 0.6)
    }

    @Test("Each paw is where the drawing has it, and moves with its own arm")
    func paws() {
        let rest = PipHomePose.rest
        #expect(abs(rest.paw(.near).x - (rest.x - 12.5)) < 1e-9 && abs(rest.paw(.near).y - (rest.y - 78.5)) < 1e-9)
        #expect(abs(rest.paw(.farRest).x - (rest.x + 50)) < 1e-9 && abs(rest.paw(.farRest).y - (rest.y - 91.5)) < 1e-9)
        #expect(rest.paw(.far).x == rest.paw.x && rest.paw(.far).y == rest.paw.y)
        var tossing = rest
        tossing.body.nearArm = -16 * degree
        #expect(tossing.paw(.near).y < rest.paw(.near).y - 2)
        #expect(tossing.paw(.far).y == rest.paw(.far).y)
    }

    @Test("His far paw lets go of the ladle as his feet leave the ground, and when an act says so")
    func lettingGo() {
        var up = PipHomePose.rest
        up.lift = 30
        #expect(PipScene(pose: up).handOut == 0)
        up.lift = 12
        #expect(PipScene(pose: up).handOut == 0.5)
        #expect(PipScene(pose: .rest, letGo: 1).handOut == 0)
        #expect(PipScene(pose: .rest, letGo: 0.25).handOut == 0.75)
        #expect(PipScene(pose: .rest, letGo: .nan).handOut == 1)
        #expect(PipScene(pose: .rest, grip: 1, letGo: 1).handOut == 1)
        // The hop: on the ladle in the crouch, off it in the air, on it again once he is down.
        #expect(PipAct.hop.scene(at: 0.1).handOut == 1)
        #expect(PipAct.hop.scene(at: 0.41).handOut == 0)
        #expect(PipAct.hop.scene(at: 0.9).handOut == 1)
        for t in stride(from: 0.0, through: PipAct.hop.seconds, by: 1.0 / 120) {
            let scene = PipAct.hop.scene(at: t)
            if scene.handOut > 0 { #expect(scene.pose.lift < 20, "at \(t)") }
        }
    }

    @Test("Juggling, every leaf starts in his near paw, is tossed from it, caught in his far paw and ends there")
    func jugglePaws() throws {
        let tolerance = 6.0
        var throwsSeen = 0
        for index in 0 ..< 3 {
            var before: (leaf: PipProp, near: Double, far: Double)?
            var first: (near: Double, far: Double)?
            var high = false
            for t in stride(from: 0.0, through: PipAct.juggle.seconds, by: 1.0 / 120) {
                let scene = PipAct.juggle.scene(at: t)
                // He has let go of the ladle: both paws are free.
                guard let leaf = shown(scene, .leaf(index)).first else { continue }
                #expect(scene.handOut == 0, "at \(t)")
                let near = scene.pose.paw(.near)
                let far = scene.pose.paw(.farRest)
                let now = (leaf: leaf, near: hypot(leaf.x - near.x, leaf.y - near.y), far: hypot(leaf.x - far.x, leaf.y - far.y))
                if first == nil { first = (now.near, now.far) }
                // Whenever it is held, not in flight or being passed back, it is at the paw that holds it: his near
                // paw before its first toss and from 0.92 of each round, his far paw from its catch (0.6 of a round)
                // to 0.72, and after its last catch.
                let tosses = [(first: 1.2, last: 2.4), (first: 0.8, last: 3.2), (first: 1.6, last: 2.8)][index]
                let phase = (t - tosses.first) / 1.2 - ((t - tosses.first) / 1.2).rounded(.down)
                if t <= tosses.first || (t < tosses.last + 0.72 && phase >= 0.92 + 1e-6) {
                    #expect(now.near <= tolerance, "leaf \(index) held in his near paw at \(t): \(now.near) px off")
                } else if t >= tosses.last + 0.72 + 1e-6 || (phase >= 0.6 + 1e-6 && phase < 0.72 - 1e-6) {
                    #expect(now.far <= tolerance, "leaf \(index) held in his far paw at \(t): \(now.far) px off")
                }
                if let before {
                    // It never jumps: under 10 px a frame (a toss leaves his paw at about 830 px a second).
                    #expect(hypot(leaf.x - before.leaf.x, leaf.y - before.leaf.y) < 10, "leaf \(index) at \(t)")
                    let wasUp = min(before.near, before.far) > tolerance
                    let isUp = min(now.near, now.far) > tolerance
                    // A throw: it leaves his near paw and next comes down in his far one.
                    if isUp, !wasUp, before.near <= tolerance, leaf.y < before.leaf.y - 2 { high = true }
                    if !isUp, wasUp, high {
                        #expect(now.far <= tolerance, "leaf \(index) caught at \(t)")
                        throwsSeen += 1
                        high = false
                    }
                }
                before = now
            }
            let start = try #require(first)
            let end = try #require(before)
            #expect(start.near <= tolerance, "leaf \(index) starts in his near paw")
            #expect(end.far <= tolerance, "leaf \(index) ends in his far paw")
        }
        // Seven throws: leaf 1 three times, leaves 0 and 2 twice each.
        #expect(throwsSeen == 7)
    }

    @Test("His arms toss and catch in time with the leaves")
    func juggleArms() {
        // Tosses are at 0.8, 1.2 … 3.2 s; each is caught 0.72 s later.
        for toss in stride(from: 0.8, through: 3.21, by: 0.4) {
            #expect(PipAct.juggle.rawPose(at: toss).body.nearArm < -14 * degree, "toss at \(toss)")
            #expect(PipAct.juggle.rawPose(at: toss + 0.72).body.farArm < -8 * degree, "catch at \(toss + 0.72)")
        }
        // No tossing with nothing to toss.
        #expect(PipAct.juggle.rawPose(at: 0.4).body.nearArm == 0 && PipAct.juggle.rawPose(at: 1.12).body.farArm == 0)
    }

    @Test("The falling leaf comes down into his paw: no jump as he catches it, and it is put away before he turns round")
    func leafJumpCatch() throws {
        let before = try #require(leaves(PipAct.leafJump.scene(at: 2.35 - 1.0 / 120)).first)
        let after = try #require(leaves(PipAct.leafJump.scene(at: 2.35 + 1.0 / 120)).first)
        #expect(hypot(after.x - before.x, after.y - before.y) < 6)
        // Gone by 5.0 s; he turns to face right again at 5.15 s.
        #expect(leaves(PipAct.leafJump.scene(at: 5.0)).isEmpty)
        // His paw holds it all the way back, goes down with it as he puts it away, and takes hold of the ladle once he
        // has turned round to it.
        for t in stride(from: 2.4, through: 4.9, by: 1.0 / 120) {
            #expect(PipAct.leafJump.scene(at: t).handOut == 1, "at \(t)")
        }
        for t in stride(from: 5.0, through: 5.15, by: 1.0 / 120) {
            #expect(PipAct.leafJump.scene(at: t).handOut < 1e-9, "at \(t)")
        }
        for t in stride(from: 5.3, through: PipAct.leafJump.seconds, by: 1.0 / 120) {
            #expect(PipAct.leafJump.scene(at: t).handOut == 1, "at \(t)")
        }
    }

    @Test("In the leaf basket his feet stay above the basket front's bottom edge")
    func basketFeet() {
        for t in stride(from: 0.0, through: PipAct.basket.seconds, by: 1.0 / 120) {
            let scene = PipAct.basket.scene(at: t)
            // The basket front's picture is solid down to y 1865.
            if scene.inBasket { #expect(scene.pose.y - scene.pose.lift <= 1865, "at \(t)") }
        }
    }

    @Test("He never looks round with his eyes shut", arguments: PipAct.allCases)
    func eyesOpenToLook(act: PipAct) {
        for t in stride(from: 0.0, through: act.seconds, by: 1.0 / 60) {
            // As designed, before follow-through: his eyes may still be easing home for a frame or two after.
            let body = act.rawPose(at: t).body
            if body.face.main.eyesClosed {
                #expect(hypot(body.gaze.x, body.gaze.y) < 0.3, "\(act) at \(t)")
            }
        }
    }

    @Test("Nothing on him jumps or steps between frames in any act that leaves his spot or the ground, his far paw's grip included",
          arguments: [PipAct.hop, .juggle, .leafJump, .basket, .stroll, .potter, .ladleTwirl, .nap, .rake, .dance])
    func actsNoSnaps(act: PipAct) {
        // Two frames either side of the act, so beginning and ending are checked too.
        PipNoSnaps.check("\(act)", from: -2.0 / 120, through: act.seconds + 2.5 / 120) { act.scene(at: $0) }
    }

    // MARK: His far paw

    @Test("He never reaches for the hanging ladle while he faces away from it", arguments: PipAct.allCases)
    func neverReachesBehindHim(act: PipAct) {
        for t in stride(from: 0.0, through: act.seconds, by: 1.0 / 120) {
            let scene = act.scene(at: t)
            #expect(!scene.reachesBehindHim, "\(act) at \(t): his paw is \(scene.handOut) out")
        }
    }

    @Test("His far paw is out where the picture has him holding the ladle, and down at his side anywhere else")
    func pawOutAtHisSpot() {
        #expect(PipScene.rest.handOut == 1)
        #expect(PipScene(pose: PipIdle.pose(at: 12.3)).handOut == 1)
        var away = PipHomePose.rest
        away.x -= 300
        #expect(PipScene(pose: away).handOut == 0)
        // Coming back to his spot it comes out over the last few steps, not all at once.
        var near = PipHomePose.rest
        near.x -= 12
        #expect(PipScene(pose: near).handOut > 0 && PipScene(pose: near).handOut < 1)
    }

    @Test("Holding the ladle or carrying his basket, the paw is out wherever he is")
    func pawOutHoldingSomething() {
        var away = PipHomePose.rest
        away.x -= 300
        #expect(PipScene(pose: away, ladleTurn: 0.4).handOut == 1)
        #expect(PipScene(pose: away, basket: .carried(heap: 3, tip: 0)).handOut == 1)
        let twirling = frames(of: .ladleTwirl).filter { $0.scene.ladleTurn != nil }
        #expect(!twirling.isEmpty && twirling.allSatisfy { $0.scene.handOut == 1 })
    }

    @Test("Picked up, his paws hang down, even held over his spot")
    func pawDownWhenHeld() {
        let held = PipCarry.held(feetX: PipHome.standX, feetY: PipHome.standY - 60, facesLeft: false, time: 0.5)
        #expect(held.handOut == 0)
        var stage = PipStage()
        stage.hold(at: 0, feetX: 900, feetY: 800, velocityX: 0)
        #expect(stage.scene(at: 1).handOut == 0)
    }

    // MARK: When

    @Test("He does something of his own soon after home opens, then every 6 to 12 seconds, never the same twice")
    func director() {
        // Often enough that he never seems stuck in one place (the owner, 28 Nov 2026).
        for roll in 0 ..< 200 {
            let first = PipDirector.next(after: nil, roll: UInt64(roll) &* 0x9E37_79B9_7F4A_7C15)
            #expect(first.wait >= 3 && first.wait <= 7)
        }
        var seen: Set<PipAct> = []
        var last: PipAct? = .juggle
        for roll in 0 ..< 600 {
            let next = PipDirector.next(after: last, roll: UInt64(roll) &* 0x9E37_79B9_7F4A_7C15)
            #expect(next.wait >= 6 && next.wait <= 12)
            #expect(next.act != last)
            #expect(PipAct.unprompted.contains(next.act))
            seen.insert(next.act)
            last = next.act
        }
        #expect(seen == Set(PipAct.unprompted))
        #expect(PipDirector.next(after: .nap, roll: 7) == PipDirector.next(after: .nap, roll: 7))
    }

    @Test("On stage he idles until an act is played, does it once, and idles again")
    func stage() {
        var stage = PipStage()
        #expect(!stage.isBusy(at: 100))
        #expect(stage.scene(at: 100).pose == PipIdle.pose(at: 100))
        stage.play(.dance, at: 100)
        #expect(stage.isBusy(at: 100.5))
        #expect(stage.act(at: 100.5) == .dance)
        // The act's own frame, once the hand-over is done.
        let playing = stage.scene(at: 101)
        #expect(playing.pose.body.head == PipAct.dance.scene(at: 1).pose.body.head)
        #expect(playing.props == PipAct.dance.scene(at: 1).props)
        #expect(!stage.isBusy(at: 100 + PipAct.dance.seconds))
        #expect(stage.act(at: 100 + PipAct.dance.seconds) == nil)
        #expect(stage.scene(at: 200).pose == PipIdle.pose(at: 200))
        // A second act does not cut in on the first.
        stage.play(.rake, at: 300)
        stage.play(.juggle, at: 301)
        #expect(stage.act(at: 302) == .rake)
        // Unless it is asked to.
        stage.play(.dance, at: 302, cuttingIn: true)
        #expect(stage.act(at: 302.5) == .dance)
    }

    @Test("A tap makes him hop when he is idle, wakes him from a nap, and is left alone in the middle of anything else")
    func taps() {
        var stage = PipStage()
        stage.tapped(at: 10)
        #expect(stage.act(at: 10.1) == .hop)
        // A tap mid-hop does not start the hop again.
        stage.tapped(at: 10.3)
        #expect(stage.scene(at: 10.4) != stage.scene(at: 10.1))
        #expect(!stage.isBusy(at: 10 + PipAct.hop.seconds))

        stage.play(.nap, at: 50)
        stage.tapped(at: 55)
        // He is waking: what is left is the getting up.
        #expect(stage.act(at: 55) == .nap)
        let left = PipAct.nap.seconds - PipAct.nap.wakesAt!
        #expect(stage.isBusy(at: 55 + left - 0.05))
        #expect(!stage.isBusy(at: 55 + left + 0.05))
        // Tapped again while getting up, he just gets up.
        stage.tapped(at: 55.2)
        #expect(!stage.isBusy(at: 55 + left + 0.05))

        stage.play(.rake, at: 100)
        stage.tapped(at: 102)
        #expect(stage.act(at: 102.5) == .rake)
        #expect(stage.isBusy(at: 100 + PipAct.rake.seconds - 0.1))
    }

    /// The stretches in the first `seconds` in which a passing face has his eyes closed. Blinks are left out, the one a
    /// change to sleepy happens inside too.
    private func closedEyes(evening: Bool, within seconds: Double) -> [ClosedRange<Double>] {
        func closed(_ t: Double) -> Bool {
            PipIdle.face(at: t, evening: evening).main.eyesClosed
        }
        let frame = 1.0 / 120
        var found: [ClosedRange<Double>] = []
        // Such a face lasts 2 s, so looking every half second misses none; then its first and last frames.
        for t in stride(from: 0.0, through: seconds, by: 0.5) where closed(t) && !(found.last?.upperBound ?? -1 >= t) {
            var (first, last) = (t, t)
            while closed(first - frame) { first -= frame }
            while closed(last + frame) { last += frame }
            if last - first > 2 * PipBlink.length { found.append(first ... last) }
        }
        return found
    }

    @Test("Idling, he never looks round with his eyes shut, whatever is near him: his gaze, head and ears wait", arguments: [false, true])
    func idleEyesShut(evening: Bool) {
        let shut = closedEyes(evening: evening, within: 900)
        // Several content faces: by day about every other face of one every 30 s, in the evening one in six of one every
        // 18.5 s.
        #expect(shut.count >= 5, "\(shut.count) content faces")
        for closed in shut {
            #expect(abs(closed.upperBound - closed.lowerBound - 2) < 0.03, "\(closed)")
            // Nothing near him; then a finger before, during and just before the end of it, and home's leaves falling.
            let (begins, ends) = (closed.lowerBound, closed.upperBound)
            let touched = PipAttention(touches: [
                PipAttention.Touch(x: 1480, y: 1320, at: begins - 1), PipAttention.Touch(x: 950, y: 1450, at: begins - 0.1),
                PipAttention.Touch(x: 1420, y: 1350, at: begins + 0.8), PipAttention.Touch(x: 950, y: 1400, at: ends - 0.3),
            ], ambienceStart: 0)
            for attention in [PipAttention.none, touched] {
                let frames = stride(from: begins, through: ends, by: 1.0 / 120).map { t in
                    let body = PipIdle.pose(at: t, evening: evening, attention: attention).body
                    return (gaze: body.gaze, head: body.head + 0.5 * degree * sin(2 * .pi * t / 3.4), ear: body.nearEar)
                }
                for frame in frames {
                    #expect(frame.gaze == frames[0].gaze, "\(closed)")
                    #expect(abs(frame.head - frames[0].head) < 1e-9 && abs(frame.ear - frames[0].ear) < 1e-9, "\(closed)")
                }
            }
            // Once his eyes are open again, he looks at the finger still there.
            let after = PipIdle.pose(at: ends + 0.4, evening: evening, attention: touched).body
            #expect(after.gaze.x < -0.5 && after.gaze.y < -0.1, "\(closed)")
        }
    }

    @Test("Nothing on him jumps or steps while he idles, a finger and falling leaves catching his eye", arguments: [false, true])
    func idleNoSnaps(evening: Bool) throws {
        // Touches one over another, on either side of him, and round a content face; the leaves fall from the start.
        let shut = try #require(closedEyes(evening: evening, within: 900).first { $0.lowerBound > 10 })
        let begins = shut.lowerBound
        var touches = [
            PipAttention.Touch(x: 1480, y: 1320, at: 1.2), PipAttention.Touch(x: 950, y: 1450, at: 1.7),
            PipAttention.Touch(x: 1000, y: 1500, at: 7), PipAttention.Touch(x: 1300, y: 1600, at: 8.2),
        ]
        for (x, at) in [(1480.0, -1.2), (950.0, -0.3), (1420.0, 0.8), (950.0, 1.7), (1480.0, 2.1)] {
            touches.append(PipAttention.Touch(x: x, y: 1380, at: begins + at))
        }
        // The leaves fall for half a minute: at each whole `leafEvery` he is watching none, so they can stop there unseen.
        let falling = PipAttention(touches: touches, ambienceStart: 0)
        let still = PipAttention(touches: touches)
        let leavesEnd = 5 * PipAttention.leafEvery
        let what = evening ? "idling in the evening" : "idling by day"
        // Two minutes, and on past that face.
        let end = max(120, begins + 6)
        let watching = stride(from: 0.0, to: leavesEnd, by: 0.25).filter { PipAttention(ambienceStart: 0).look(at: $0, from: .rest) != nil }
        #expect(watching.count >= 8, "a leaf caught his eye for \(watching.count) quarters of a second")
        let worst = PipNoSnaps.check(what, from: 0, through: end) {
            PipScene(pose: PipIdle.pose(at: $0, evening: evening, attention: $0 < leavesEnd ? falling : still))
        }
        // His far ear's flick starts and stops gently, well inside the limit.
        #expect(try #require(worst.steps["far ear"]).size < 0.5 * PipNoSnaps.stepLimit)
    }

    @Test("Standing about, he blinks every few seconds, quickly, and is otherwise wide awake")
    func blinks() {
        let stage = PipStage()
        let step = 1.0 / 120
        // Only while his own idle face has open eyes: a passing face closes them on purpose.
        let frames = stride(from: 0.0, through: 60, by: step)
            .filter { PipIdle.face(at: $0, evening: false).main.eyesOpen }
            .map { (time: $0, shut: stage.scene(at: $0).pose.body.face.main.eyesClosed) }
        var starts = 0
        var longest = 0.0
        var since: Double?
        for (a, b) in zip(frames, frames.dropFirst()) where b.time - a.time < 1.5 * step {
            if b.shut, !a.shut {
                since = b.time
                starts += 1
            }
            if !b.shut, a.shut, let began = since {
                longest = max(longest, b.time - began)
                since = nil
            }
        }
        #expect(starts >= 7)
        #expect(longest <= PipBlink.length + 0.02)
        #expect(Double(frames.filter(\.shut).count) < 0.08 * Double(frames.count))
        // He blinks in the middle of an act too, but never wakes from a nap by blinking.
        var napping = PipStage()
        napping.play(.nap, at: 0)
        #expect(stride(from: 3.0, through: 10, by: 0.05).allSatisfy { napping.scene(at: $0).pose.body.face.main.eyesClosed })
    }

    @Test("Under Reduce Motion he stands as the picture has him; only his face answers: happy after a tap, sleepy in the evening")
    func still() {
        var stage = PipStage()
        stage.play(.dance, at: 5)
        #expect(stage.scene(at: 6, still: true) == .rest)
        #expect(PipStage().scene(at: 6, still: true) == .rest)
        stage.tapped(at: 10)
        var happy = PipScene.rest
        happy.pose.body.face = .still(.happy)
        #expect(stage.scene(at: 10.5, still: true) == happy)
        #expect(stage.scene(at: 11.6, still: true) == .rest)
        stage.setEvening(true, at: 20)
        var sleepy = PipScene.rest
        sleepy.pose.body.face = .still(.sleepy)
        #expect(stage.scene(at: 21, still: true) == sleepy)
        // Held, he hangs under the finger and is otherwise still too.
        stage.hold(at: 30, feetX: 900, feetY: 800, velocityX: 0)
        let held = stage.scene(at: 31, still: true)
        var body = PipBody.rest
        body.face = .still(.sleepy)
        #expect(held.isHeld && held.pose.body == body)
    }

    @Test("Pip's idle swish keeps going after 2032, when the clock passes a billion seconds since 2001")
    func idleAfterABillionSeconds() {
        let late = 1.2e9
        #expect(PipIdle.pose(at: late) != PipIdle.pose(at: late + 0.3))
    }
}
