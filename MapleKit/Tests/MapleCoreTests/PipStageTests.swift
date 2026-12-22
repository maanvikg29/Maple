import Foundation
import Testing
@testable import MapleCore

@Suite("Pip's stage: each change eases in, his face changes one change at a time, and touches, leaves, the evening and Reduce Motion")
struct PipStageTests {
    private let degree = Double.pi / 180
    private typealias Event = (time: Double, change: (inout PipStage) -> Void)
    private typealias Frame = (time: Double, scene: PipScene, face: PipFaceMix, stage: PipStage)

    /// The stage through a run of changes: as it stood after each of them, from its time on.
    private struct Show {
        private var stages = [(from: -Double.infinity, stage: PipStage())]

        init(_ events: [Event]) {
            for event in events {
                var stage = stages[stages.count - 1].stage
                event.change(&stage)
                stages.append((event.time, stage))
            }
        }

        func stage(at time: Double) -> PipStage {
            (stages.last { $0.from <= time } ?? stages[0]).stage
        }

        func scene(at time: Double) -> PipScene {
            stage(at: time).scene(at: time)
        }
    }

    /// Nothing on him jumps or steps on the stage from `start` to `end` through `events`, his far paw's grip included
    /// (`PipNoSnaps`, on two grids half a frame apart).
    @discardableResult
    private func checkSnaps(
        _ what: String, from start: Double, through end: Double, _ events: [Event], sourceLocation: SourceLocation = #_sourceLocation
    ) -> PipNoSnaps.Worst {
        let show = Show(events)
        return PipNoSnaps.check(what, from: start, through: end, sourceLocation: sourceLocation) { show.scene(at: $0) }
    }

    /// While the ladle hangs on its knob and nothing is in his far paw, that paw is off the ladle whenever its arm is more
    /// than 4° up or down.
    private func checkPaw(
        _ what: String, from start: Double, through end: Double, _ events: [Event], sourceLocation: SourceLocation = #_sourceLocation
    ) {
        let show = Show(events)
        for t in stride(from: start, through: end, by: 1.0 / 240) {
            let scene = show.scene(at: t)
            guard scene.ladleTurn == nil, scene.grip == 0, abs(scene.pose.body.farArm) > 4 * degree else { continue }
            #expect(
                scene.handOut < 0.05, "\(what) at \(t): his paw is \(scene.handOut) out, his arm at \(scene.pose.body.farArm / degree)°",
                sourceLocation: sourceLocation
            )
        }
    }

    /// Frames 1/240 s apart from `start` to `end`, each as the stage stood then: `events` change it at their times, in
    /// order. At each change, the frame is checked against the one just before it.
    private func frames(from start: Double, to end: Double, events: [Event]) -> [Frame] {
        var stage = PipStage()
        var next = 0
        var shown: [Frame] = []
        for step in 0 ... Int(((end - start) * 240).rounded()) {
            let t = start + Double(step) / 240
            while next < events.count, events[next].time <= t {
                let at = events[next].time
                let before = stage
                events[next].change(&stage)
                // At the moment of a change he is as he was, but for his place, size and facing; his face is as it was,
                // or starts the blink a change of open eyes happens inside.
                for (was, now) in zip(PipMotionChecks.parts(before.scene(at: at).pose), PipMotionChecks.parts(stage.scene(at: at).pose)) {
                    #expect(abs(was.value - now.value) < 1e-9, "\(was.name) jumps at \(at)")
                }
                #expect(abs(before.scene(at: at).handOut - stage.scene(at: at).handOut) < 1e-9, "his far paw jumps at \(at)")
                let (wasFace, nowFace) = (before.face(at: at), stage.face(at: at))
                #expect(
                    PipMotionChecks.drawn(wasFace) == PipMotionChecks.drawn(nowFace) || PipMotionChecks.closes(wasFace, nowFace),
                    "his face jumps at \(at)"
                )
                next += 1
            }
            shown.append((t, stage.scene(at: t), stage.face(at: t), stage))
        }
        return shown
    }

    /// His face changes only by dissolving, a little each frame, or inside a blink that opens again within 0.13 s.
    private func checkFaces(_ shown: [Frame]) {
        var closedAt: Double?
        for (a, b) in zip(shown, shown.dropFirst()) {
            if PipMotionChecks.closes(a.face, b.face) {
                closedAt = b.time
            } else if PipMotionChecks.opens(a.face, b.face) {
                #expect(closedAt != nil, "his eyes open at \(b.time) without having closed")
                closedAt = nil
            } else {
                #expect(PipMotionChecks.faceStep(a.face, b.face) <= 0.1, "his face jumps at \(b.time)")
            }
            if let closed = closedAt, b.time - closed > 0.13 {
                Issue.record("his eyes stay shut from \(closed)")
                closedAt = nil
            }
        }
    }

    @Test("Into an act and out of it, each part eases from where it was over a quarter of a second")
    func handOvers() {
        // At 40.6 s he is looking down at the pot, his head tilted 5°.
        var stage = PipStage()
        let idle = stage.scene(at: 40.6).pose
        #expect(idle.body.head > 4 * degree)
        stage.play(.dance, at: 40.6)
        func same(_ a: PipHomePose, _ b: PipHomePose) -> Bool {
            zip(PipMotionChecks.parts(a), PipMotionChecks.parts(b)).allSatisfy { abs($0.value - $1.value) < 1e-9 }
        }
        let dance = { (t: Double) in PipAct.dance.scene(at: t - 40.6).pose }
        // At its start he is as he was, half way through the hand-over half way between, and after it the act's own.
        #expect(same(stage.scene(at: 40.6).pose, idle))
        let midway = stage.scene(at: 40.6 + PipStage.handOver / 2).pose.body.head
        let own = dance(40.6 + PipStage.handOver / 2).body.head
        let idling = PipIdle.pose(at: 40.6 + PipStage.handOver / 2).body.head
        #expect(abs(midway - (own + idling) / 2) < 1e-9)
        #expect(same(stage.scene(at: 40.6 + PipStage.handOver + 0.01).pose, dance(40.6 + PipStage.handOver + 0.01)))
        // Out of it the same way: as the act ends, then a quarter of a second later his idle self.
        let end = 40.6 + PipAct.dance.seconds
        #expect(same(stage.scene(at: end).pose, dance(end)))
        #expect(same(stage.scene(at: end + PipStage.handOver + 0.01).pose, PipIdle.pose(at: end + PipStage.handOver + 0.01)))
        let events: [Event] = [(40.6, { $0.play(.dance, at: 40.6) })]
        checkFaces(frames(from: 40.4, to: end + 0.5, events: events))
        checkSnaps("dancing", from: 40.4, through: end + 0.5, events)
    }

    @Test("Quick hand-overs never jump: picked up mid-hop, let go, an act cut in mid-hand-over, a nap woken as it starts")
    func quickHandOvers() throws {
        let stand = (x: PipHome.standX, y: PipHome.standY)
        let back = 10.16 + PipCarry.Return(x: stand.x, y: stand.y, facesLeft: false).seconds
        let danced = back + 0.2 + PipAct.dance.seconds
        let wakes = try #require(PipAct.nap.wakesAt)
        let events: [Event] = [
            (10, { $0.tapped(at: 10) }),
            (10.08, { $0.hold(at: 10.08, feetX: stand.x, feetY: stand.y, velocityX: 0) }),
            (10.16, { $0.drop(at: 10.16, feetX: stand.x, feetY: stand.y) }),
            (back + 0.1, { $0.tapped(at: back + 0.1) }),
            (back + 0.2, { $0.play(.dance, at: back + 0.2, cuttingIn: true) }),
            (danced + 0.1, { $0.play(.nap, at: danced + 0.1) }),
            (danced + 0.2, { $0.tapped(at: danced + 0.2) }),
        ]
        let woken = danced + 0.2 + PipAct.nap.seconds - wakes
        let shown = frames(from: 9.9, to: woken + 0.5, events: events)
        // Each change did what it was asked.
        func stage(at t: Double) -> PipStage { shown.first { $0.time >= t }?.stage ?? PipStage() }
        #expect(stage(at: 10.05).act(at: 10.05) == .hop)
        #expect(stage(at: 10.1).isHeld)
        #expect(stage(at: 10.2).isBusy(at: 10.2) && !stage(at: 10.2).isHeld)
        #expect(stage(at: back + 0.15).act(at: back + 0.15) == .hop)
        #expect(stage(at: back + 0.3).act(at: back + 0.3) == .dance)
        #expect(stage(at: danced + 0.15).act(at: danced + 0.15) == .nap)
        #expect(stage(at: danced + 0.3).isBusy(at: woken - 0.05) && !stage(at: danced + 0.3).isBusy(at: woken + 0.05))
        checkSnaps("quick hand-overs", from: 9.9, through: woken + 0.5, events)
        checkFaces(shown)
    }

    @Test("Picked up with a rake or a leaf in his paw, he has a frame at every last moment of the hand-over")
    func lastMomentOfAHandOver() {
        for act in PipAct.allCases {
            for into in stride(from: 0.2, to: act.seconds, by: 0.1) {
                var stage = PipStage()
                stage.play(act, at: 10)
                let picked = 10 + into
                stage.hold(at: picked, feetX: 900, feetY: 800, velocityX: 0)
                let end = picked + PipStage.handOver
                let after = stage.scene(at: end + 1e-6)
                // What he held has gone by the very end of it, where the easing already rounds to 1.
                for before in [end.nextDown, end - 1e-7, end - 2.4e-7, end - 1e-6] {
                    let scene = stage.scene(at: before)
                    #expect(PipMotionChecks.isFinite(scene.pose), "\(act) \(into) s in, at \(before)")
                    #expect(scene.props.filter { $0.opacity > 0.01 }.count == after.props.count, "\(act) \(into) s in, at \(before)")
                }
            }
        }
    }

    @Test("Odd times give a finite body, and changes at odd times are let go")
    func oddTimes() {
        var stage = PipStage()
        stage.play(.dance, at: 5)
        stage.touched(at: 5.5, x: 1480, y: 1320)
        stage.ambienceStart = 0
        stage.setEvening(true, at: 6)
        for t in [Double.nan, .infinity, -.infinity, 1e15, -1e15, -3, 0, 5.2, 1e9 + 0.5, 8.1e8] {
            #expect(PipMotionChecks.isFinite(stage.scene(at: t).pose), "at \(t)")
            #expect(PipMotionChecks.isFinite(stage.scene(at: t, still: true).pose), "still at \(t)")
        }
        let before = stage
        for t in [Double.nan, .infinity, -.infinity] {
            stage.tapped(at: t)
            stage.hold(at: t, feetX: 900, feetY: 800, velocityX: 0)
            stage.drop(at: t, feetX: 900, feetY: 800)
            stage.play(.rake, at: t, cuttingIn: true)
            stage.touched(at: t, x: 1400, y: 1400)
            stage.touched(at: 7, x: t, y: 1400)
            stage.setEvening(false, at: t)
        }
        #expect(stage == before)
    }

    @Test("A minute of frames is cheap: about a millisecond each in a Debug build, acts and hand-overs included")
    func cheapFrames() {
        var stage = PipStage()
        stage.ambienceStart = 0
        let acts = PipAct.allCases
        var next = (index: 0, at: 1.0)
        let took = ContinuousClock().measure {
            for frame in 0 ..< 3600 {
                let t = Double(frame) / 60
                if t >= next.at {
                    let act = acts[next.index % acts.count]
                    stage.play(act, at: t)
                    next = (next.index + 1, t + act.seconds + 0.5)
                }
                _ = stage.scene(at: t)
            }
        }
        // 3,600 frames in under 15 s: under about 4 ms a frame even here, and a small part of a frame on a phone.
        #expect(took < .seconds(15), "a minute of frames took \(took)")
    }

    @Test("Evening starting mid-face dissolves: his face changes to sleepy inside a blink, never a pop, and back when it ends")
    func evening() {
        // At 116.5 s the evening's passing face is sleepy (until about 118.97 s) and the day's is as drawn.
        #expect(PipIdle.face(at: 116.5, evening: true).main == .sleepy && PipIdle.face(at: 116.5, evening: false).main == .asDrawn)
        let shown = frames(from: 116.3, to: 118.6, events: [
            (116.5, { $0.setEvening(true, at: 116.5) }),
            (118.0, { $0.setEvening(false, at: 118.0) }),
        ])
        checkFaces(shown)
        func face(_ t: Double) -> PipFace { shown.first { $0.time >= t }?.face.main ?? .asDrawn }
        #expect(face(116.45) == .asDrawn && face(116.7) == .sleepy && face(117.9) == .sleepy && face(118.2) == .asDrawn)
    }

    /// The first moment after `time` in the middle of a passing face that the evening and the day don't share.
    private func facesDiffer(after time: Double, only evening: Bool) throws -> Double {
        try #require(stride(from: time, through: time + 300, by: 0.1).first { t in
            let faces = [t - 0.5, t, t + 0.5].map { (own: PipIdle.face(at: $0, evening: evening), other: PipIdle.face(at: $0, evening: !evening)) }
            return faces.allSatisfy { $0.own == faces[0].own && $0.own.main != .asDrawn && $0.other == .still(.asDrawn) }
        })
    }

    @Test("The evening beginning or ending in the middle of an act, or before one asked for ahead, waits until he idles again; then his faces are its own",
          arguments: [true, false])
    func eveningMidAct(begins: Bool) throws {
        // An act under way as it changes, and one asked for just before.
        for asked in [200, 201.4] {
            var stage = PipStage()
            stage.setEvening(!begins, at: 100)
            stage.play(.dance, at: asked)
            stage.setEvening(begins, at: 201)
            #expect(stage.isEvening == begins && stage.act(at: 201.5) == .dance)
            // A face only the new time of day has, and one only the old one has: he wears the first and not the second.
            let over = asked + PipAct.dance.seconds + 2
            for only in [begins, !begins] {
                let t = try facesDiffer(after: over, only: only)
                #expect(PipIdle.face(at: t, evening: true) != PipIdle.face(at: t, evening: false))
                #expect(stage.face(at: t) == PipIdle.face(at: t, evening: begins), "asked for at \(asked), at \(t)")
            }
        }
    }

    @Test("A touch near him turns his eyes, then his head; one far away, or right on top of the last, is let go")
    func touches() {
        var stage = PipStage()
        stage.touched(at: 50, x: 1480, y: 1320)
        let looking = stage.scene(at: 50.6).pose.body
        #expect(looking.gaze.x > 0.6 && looking.gaze.y < -0.3)
        let breath = -0.5 * degree * sin(2 * .pi * 50.6 / 3.4)
        #expect(abs(looking.head - (6 * degree * looking.gaze.y + breath)) < 1e-6)
        var far = PipStage()
        far.touched(at: 50, x: 300, y: 400)
        #expect(far == PipStage())
        var again = stage
        again.touched(at: 50.1, x: 950, y: 1450)
        #expect(again == stage)
        // A second touch half a second on takes his eyes over without a jump.
        stage.touched(at: 50.5, x: 950, y: 1450)
        #expect(stage.scene(at: 50.9).pose.body.gaze.x < -0.5)
        let gazes = stride(from: 50.4, through: 50.8, by: 1.0 / 240).map { stage.scene(at: $0).pose.body.gaze }
        for (a, b) in zip(gazes, gazes.dropFirst()) {
            #expect(hypot(b.x - a.x, b.y - a.y) < 0.2)
        }
    }

    @Test("With home's moving picture on, a falling leaf catches his eye now and then; without it, nothing does")
    func fallingLeaf() {
        var stage = PipStage()
        stage.ambienceStart = 1000
        let times = Array(stride(from: 1000.0, through: 1060, by: 0.25))
        #expect(times.contains { stage.scene(at: $0).pose.body.gaze != PipIdle.pose(at: $0).body.gaze })
        #expect(times.allSatisfy { PipStage().scene(at: $0).pose.body.gaze == PipIdle.pose(at: $0).body.gaze })
    }

    @Test("A blink never lands within 0.3 s of a face change he knows is coming, hand-overs' changes included")
    func blinksKeepClear() {
        var events: [Event] = []
        for (index, act) in [PipAct.hop, .dance, .juggle, .basket, .leafJump].enumerated() {
            let at = 3 + 9 * Double(index)
            events.append((at, { $0.play(act, at: at) }))
        }
        events.append((48, { $0.hold(at: 48, feetX: 900, feetY: 800, velocityX: 0) }))
        events.append((49.5, { $0.drop(at: 49.5, feetX: 900, feetY: 800) }))
        let shown = frames(from: 0, to: 60, events: events)
        var blinks = 0
        var inBlink = false
        for frame in shown {
            let blinking = frame.scene.pose.body.face.main.eyesClosed && frame.face.main.eyesOpen
            if blinking, !inBlink {
                blinks += 1
                let changes = frame.stage.faceTrack(at: frame.time).changes
                #expect(!changes.contains { $0 > frame.time - 0.3 && $0 < frame.time + PipBlink.length + 0.3 }, "blink at \(frame.time)")
            }
            inBlink = blinking
        }
        // Acts' closed-eyed faces and their changes leave fewer blinks than idling (about 13 a minute), but some.
        #expect(blinks >= 5)
    }

    @Test("A hand-over eases how far he has let go of the ladle, so his far paw doesn't snap back onto it")
    func handOverLetsGo() {
        let dancing = PipScene(pose: .rest, letGo: 1)
        let standing = PipScene(pose: .rest)
        #expect(PipStage.handedOver(from: dancing, to: standing, 0).handOut == 0)
        #expect(abs(PipStage.handedOver(from: dancing, to: standing, 0.5).handOut - 0.5) < 1e-9)
        #expect(PipStage.handedOver(from: dancing, to: standing, 1).handOut == 1)
        #expect(abs(PipStage.handedOver(from: standing, to: dancing, 0.25).letGo - 0.25) < 1e-9)
    }

    // MARK: His far paw, and being picked up

    @Test("Tapped at any point of his nap, the yawn included, he wakes without a jump, and his far paw is off the ladle until its arm is down",
          arguments: [0.05, 0.2, 0.4, 0.5, 0.7, 1.0, 1.3, 5])
    func tappedInNap(after: Double) throws {
        let begins = 40.6
        let at = begins + after
        let events: [Event] = [(begins, { $0.play(.nap, at: begins) }), (at, { $0.tapped(at: at) })]
        let awake = at + PipAct.nap.seconds - (try #require(PipAct.nap.wakesAt))
        checkSnaps("tapped \(after) s into his nap", from: begins - 0.1, through: awake + 0.5, events)
        checkPaw("tapped \(after) s into his nap", from: begins - 0.1, through: awake + 0.5, events)
        // The far arm really is up when he is tapped in the middle of the yawn.
        if after == 0.4 { #expect(Show(events).scene(at: at).pose.body.farArm < -10 * degree) }
    }

    @Test("Into every act and out of it nothing on him jumps, his far paw keeps to the ladle's rule, and his faces change one at a time",
          arguments: PipAct.allCases)
    func everyAct(act: PipAct) {
        // From looking down at the pot with his head tilted; from looking up; and from in between.
        for begins in [40.6, 24.3, 71.9] {
            let events: [Event] = [(begins, { $0.play(act, at: begins) })]
            let ends = begins + act.seconds
            for (from, to) in [(begins - 0.1, begins + 0.7), (ends - 0.3, ends + 0.7)] {
                checkSnaps("\(act) from \(begins)", from: from, through: to, events)
                checkPaw("\(act) from \(begins)", from: from, through: to, events)
            }
            checkFaces(frames(from: begins - 0.1, to: begins + 0.7, events: events))
            // The act's faces come in with it, the one at its first frame too.
            #expect(Show(events).stage(at: begins + 0.35).face(at: begins + 0.35).main == act.faces.mix(at: 0.35).main, "\(act) from \(begins)")
        }
    }

    @Test("Picked up from standing, at many moments, nothing on him jumps: his arms and his stretch ease, and so they do as his face turns to oops")
    func pickedUp() {
        for begins in stride(from: 40.0, to: 46, by: 0.43) {
            let events: [Event] = [(begins, { $0.hold(at: begins, feetX: PipHome.standX, feetY: PipHome.standY, velocityX: 0) })]
            checkSnaps("picked up at \(begins)", from: begins - 0.1, through: begins + 1.6, events)
            checkPaw("picked up at \(begins)", from: begins - 0.1, through: begins + 1.6, events)
        }
    }

    @Test("Picked up in the middle of any act nothing on him jumps, his feet and his shadow included", arguments: PipAct.allCases)
    func pickedUpMidAct(act: PipAct) {
        for part in [0.12, 0.3, 0.47, 0.69, 0.85] {
            let at = 40.6 + part * act.seconds
            var stage = PipStage()
            stage.play(act, at: 40.6)
            let was = stage.scene(at: at)
            let events: [Event] = [
                (40.6, { $0.play(act, at: 40.6) }), (at, { $0.hold(at: at, feetX: was.pose.x, feetY: was.pose.y - was.pose.lift, velocityX: 0) }),
            ]
            let what = "picked up \(part) of the way through \(act)"
            checkSnaps(what, from: at - 0.1, through: at + 0.6, events)
            checkPaw(what, from: at - 0.1, through: at + 0.6, events)
            let now = Show(events).scene(at: at)
            #expect(abs(now.pose.feet.near.tilt - was.pose.feet.near.tilt) < 1e-9 && abs(now.pose.feet.far.lift - was.pose.feet.far.lift) < 1e-9, "\(what)")
            #expect(abs(now.pose.shadow - was.pose.shadow) < 1e-9, "\(what)")
            // The rake or the leaf in his paw stays at it as it lets go.
            guard was.grip == 1 else { continue }
            for t in stride(from: at, through: at + 0.25, by: 1.0 / 120) {
                let scene = Show(events).scene(at: t)
                guard scene.handOut > 0.05 else { continue }
                #expect(scene.props.contains { hypot($0.x - scene.pose.paw.x, $0.y - scene.pose.paw.y) < 11 }, "\(what), at \(t)")
            }
        }
    }

    @Test("Dropped on his own spot, his far paw hangs until he has settled and then takes hold of the ladle once")
    func droppedOnHisSpot() {
        let stand = (x: PipHome.standX, y: PipHome.standY)
        for held in [0.05, 0.3, 0.8] {
            let dropped = 40.6 + held
            let events: [Event] = [
                (40.6, { $0.hold(at: 40.6, feetX: stand.x, feetY: stand.y, velocityX: 0) }),
                (dropped, { $0.drop(at: dropped, feetX: stand.x, feetY: stand.y) }),
            ]
            let ends = dropped + PipCarry.Return(x: stand.x, y: stand.y, facesLeft: false).seconds
            let out = stride(from: 40.6, through: ends + 0.6, by: 1.0 / 240).map { (time: $0, out: Show(events).scene(at: $0).handOut) }
            // Off the ladle within 0.11 s of being picked up, and on it only as he settles (over his last 0.25 s).
            #expect(out.filter { $0.time > 40.6 + 0.11 + 1e-9 && $0.time < ends - 0.25 - 1e-9 }.allSatisfy { $0.out < 1e-9 }, "held \(held) s")
            let settling = out.filter { $0.time > ends - 0.25 }
            #expect(zip(settling, settling.dropFirst()).allSatisfy { $1.out >= $0.out - 1e-9 } && settling.last?.out == 1, "held \(held) s")
            checkSnaps("dropped on his spot after \(held) s", from: 40.5, through: ends + 0.6, events)
            checkPaw("dropped on his spot after \(held) s", from: 40.5, through: ends + 0.6, events)
        }
    }

    @Test("Turned round as he is picked up, his far paw is down at once, and what it held is gone; not turned, it lets go gently")
    func turnedRound() {
        // Raking he faces left, the rake in his paw; idling he faces right, his paw on the ladle.
        for (act, dragged) in [(PipAct.rake, 900.0), (nil, -900)] {
            var stage = PipStage()
            if let act { stage.play(act, at: 40.6) }
            let at = 43.6
            let was = stage.scene(at: at).pose
            #expect(stage.scene(at: at).handOut == 1 && was.facesLeft == (act != nil))
            for (velocity, turned) in [(dragged, true), (0, false)] {
                var held = stage
                held.hold(at: at, feetX: was.x, feetY: was.y - was.lift, velocityX: velocity)
                let (now, soon) = (held.scene(at: at), held.scene(at: at + 0.03))
                #expect((now.pose.facesLeft != was.facesLeft) == turned)
                #expect(now.handOut == (turned ? 0 : 1) && (turned ? soon.handOut == 0 : soon.handOut > 0.5))
                let rake = now.props.first { $0.kind == .rake }
                #expect((rake?.opacity ?? 0) == (act == nil || turned ? 0 : 1))
            }
        }
    }

    // MARK: His eyes

    /// The first stretch in which a passing face has his eyes closed after `time`, idling: from its first frame to its last.
    private func closedEyes(after time: Double, evening: Bool) throws -> (from: Double, to: Double) {
        let frame = 1.0 / 120
        func closed(_ t: Double) -> Bool { PipIdle.face(at: t, evening: evening).main.eyesClosed }
        // Longer than the blink a change to sleepy happens inside.
        let from = try #require(stride(from: time, through: time + 600, by: frame).first { closed($0) && closed($0 + 0.3) && !closed($0 - frame) })
        let to = try #require(stride(from: from, through: from + 5, by: frame).first { !closed($0) })
        return (from, to)
    }

    /// His eyes are shut at `time` by the face he wears: not by a blink, or by the one a change of open eyes happens inside.
    private func eyesShut(_ stage: PipStage, at time: Double) -> Bool {
        let track = stage.faceTrack(at: time)
        guard track.mix(at: time).main.eyesClosed else { return false }
        guard let index = track.keys.lastIndex(where: { $0.time <= time }), index > 0 else { return true }
        return !(track.keys[index].face.eyesOpen && track.keys[index - 1].face.eyesOpen)
    }

    @Test("He never looks round with his eyes shut at a hand-over: an act or a way home ending, a tap, being picked up, the evening coming or going",
          arguments: [false, true])
    func eyesShutAtHandOvers(evening: Bool) throws {
        let shut = try closedEyes(after: 60, evening: evening)
        let frame = 1.0 / 120
        let way = PipCarry.Return(x: 1300, y: 1900, facesLeft: false)
        var checked = 0
        // Before, as, just after, during, as and just after a passing face closes his eyes.
        for at in [shut.from - 0.2, shut.from - 0.04, shut.from + 0.04, shut.from + 1, shut.to - 0.05, shut.to + 0.03] {
            // What happens then, and the act that was under way, whose own moves with his eyes shut are meant.
            var shows: [(what: String, act: PipAct?, begins: Double, changes: [Event])] = [
                ("tapped", nil, 0, [(at, { $0.tapped(at: at) })]),
                ("picked up", nil, 0, [(at, { $0.hold(at: at, feetX: 900, feetY: 1900, velocityX: 0) })]),
                ("the evening changes", nil, 0, [(at, { $0.setEvening(!evening, at: at) })]),
                ("raking", nil, 0, [(at, { $0.play(.rake, at: at) })]),
                ("home again", nil, 0, [
                    (at - way.seconds - 1, { $0.hold(at: at - way.seconds - 1, feetX: 1300, feetY: 1900, velocityX: 0) }),
                    (at - way.seconds, { $0.drop(at: at - way.seconds, feetX: 1300, feetY: 1900) }),
                ]),
            ]
            for act in [PipAct.hop, .dance] {
                let begins = at - act.seconds
                shows.append(("\(act) over", act, begins, [(begins, { $0.play(act, at: begins) })]))
            }
            for (act, into) in [(PipAct.dance, 1.5), (.nap, 6), (.hop, 0.9)] {
                let begins = at - into
                shows.append(("picked up in the middle of \(act)", act, begins, [
                    (begins, { $0.play(act, at: begins) }), (at, { $0.hold(at: at, feetX: 900, feetY: 1900, velocityX: 0) }),
                ]))
            }
            for (what, act, begins, changes) in shows {
                let show = Show([(20, { $0.setEvening(evening, at: 20) })] + changes)
                var last: (time: Double, body: PipBody)?
                for t in stride(from: at - 0.1, through: at + 0.7, by: frame) {
                    let stage = show.stage(at: t)
                    guard eyesShut(stage, at: t) else { last = nil; continue }
                    // An act whose own face has his eyes shut then means it.
                    if let act, stage.act(at: t) == act { last = nil; continue }
                    let body = stage.scene(at: t).pose.body
                    if let last {
                        checked += 1
                        func moved(_ value: (PipBody) -> Double, from own: (Double) -> PipBody) -> Bool {
                            abs((value(body) - value(last.body)) - (value(own(t)) - value(own(last.time)))) > 1e-9
                        }
                        // Still but for his breath, or still going on as the act he was in had him.
                        let breath = { (time: Double) in
                            var still = PipBody.rest
                            still.head = -0.5 * degree * sin(2 * .pi * time / 3.4)
                            return still
                        }
                        let acting = { (time: Double) in act?.pose(at: min(time - begins, act?.seconds ?? 0)).body ?? .rest }
                        let parts: [(PipBody) -> Double] = [{ $0.gaze.x }, { $0.gaze.y }, { $0.head }]
                        let looks = [{ _ in PipBody.rest }, breath, acting].allSatisfy { own in parts.contains { moved($0, from: own) } }
                        #expect(!looks, "\(what) at \(at), \(t): he looks round with his eyes shut")
                    }
                    last = (t, body)
                }
            }
        }
        #expect(checked > 300, "\(checked) pairs of frames with his eyes shut")
    }

    @Test("His eyes close only once a hand-over's looks are over: into a dance, a nap, and set down softly")
    func closesOnceDoneLooking() {
        let grass = (x: 900.0, y: HomeGround.landing(x: 900))
        let shows: [(what: String, at: Double, events: [Event])] = [
            ("dance", 40.6, [(40.6, { $0.play(.dance, at: 40.6) })]),
            ("nap", 40.6, [(40.6, { $0.play(.nap, at: 40.6) })]),
            ("set down", 41.6, [
                (40.6, { $0.hold(at: 40.6, feetX: grass.x, feetY: grass.y, velocityX: 0) }),
                (41.6, { $0.drop(at: 41.6, feetX: grass.x, feetY: grass.y) }),
            ]),
        ]
        for (what, at, events) in shows {
            let show = Show(events)
            for t in stride(from: at, to: at + PipStage.handOver - 1e-6, by: 1.0 / 240) {
                #expect(!eyesShut(show.stage(at: t), at: t), "\(what) at \(t)")
            }
            #expect(eyesShut(show.stage(at: at + 0.35), at: at + 0.35), "\(what)")
        }
    }

    @Test("A blink keeps clear of a face change that comes as he goes back to idling by himself")
    func blinksKnowTheIdlingAfter() throws {
        // In the evening, acts that end while a sleepy face is on: his face changes as they end.
        var ends = 0
        for step in 0 ..< 400 {
            let at = 100 + 0.61 * Double(step)
            let end = at + PipAct.rake.seconds
            guard PipIdle.face(at: end, evening: true).main == .sleepy else { continue }
            ends += 1
            var stage = PipStage()
            stage.setEvening(true, at: 1)
            stage.play(.rake, at: at)
            for t in stride(from: end - 0.3, to: end, by: 1.0 / 120) {
                #expect(!stage.scene(at: t).pose.body.face.main.eyesClosed || stage.face(at: t).main.eyesClosed, "blinks at \(t), \(end - t) s before")
            }
        }
        #expect(ends > 20)
    }

    // MARK: Changes on top of each other

    @Test("Three quick touches: his eyes, head and ears go from one to the next without a jump")
    func quickTouches() {
        for apart in [0.2, 0.25, 0.4] {
            let events: [Event] = [(1480.0, 1320.0), (950.0, 1500.0), (1420.0, 1300.0), (980.0, 1560.0)].enumerated().map { index, place in
                let at = 50 + apart * Double(index)
                return (at, { $0.touched(at: at, x: place.0, y: place.1) })
            }
            let show = Show(events)
            checkSnaps("touches \(apart) s apart", from: 49.9, through: 53, events)
            #expect(show.scene(at: 50 + 3 * apart + 0.5).pose.body.gaze.x < -0.5)
            // Where he looks and how his head goes are the same just before and just after each touch.
            for event in events {
                let (before, after) = (show.stage(at: event.time - 1e-6).scene(at: event.time).pose.body, show.scene(at: event.time).pose.body)
                #expect(abs(before.head - after.head) < 1e-9 && abs(before.nearEar - after.nearEar) < 1e-9 && before.gaze == after.gaze, "\(event.time)")
            }
        }
    }

    @Test("An act asked for a moment ahead still comes when the evening does first, and picking him up or tapping him before it wins")
    func askedForAhead() {
        // Home asks for the dance 0.7 s after a finished session.
        var stage = PipStage()
        stage.play(.dance, at: 50.7)
        #expect(!stage.isBusy(at: 50.5) && stage.act(at: 50.8) == .dance)
        var picked = stage
        picked.hold(at: 50.2, feetX: 900, feetY: 800, velocityX: 0)
        #expect(picked.isHeld && picked.scene(at: 50.8).isHeld && picked.act(at: 50.8) == nil)
        picked.drop(at: 51, feetX: 900, feetY: 800)
        #expect(!picked.isHeld && picked.isBusy(at: 51.1))
        var tapped = stage
        tapped.tapped(at: 50.2)
        #expect(tapped.act(at: 50.3) == .hop)
        var evening = stage
        evening.setEvening(true, at: 50.2)
        #expect(evening.isEvening && evening.act(at: 50.3) == nil && evening.act(at: 50.8) == .dance)
        checkSnaps("asked ahead", from: 50, through: 51.5, [
            (50, { $0.play(.dance, at: 50.7) }), (50.2, { $0.setEvening(true, at: 50.2) }),
        ])
    }

    /// Stages a while after home opened, by what he is doing at 1000 s: each remembers only its last changes.
    private var underWay: [(what: String, stage: PipStage)] {
        var base = PipStage()
        base.ambienceStart = 900
        base.setEvening(true, at: 901)
        for t in stride(from: 910.0, through: 990, by: 8) { base.play(.hop, at: t) }
        func after(_ change: (inout PipStage) -> Void) -> PipStage {
            var stage = base
            change(&stage)
            return stage
        }
        return [
            ("in an act", after { $0.play(.nap, at: 999) }),
            ("asked for an act ahead", after { $0.play(.dance, at: 1000.7) }),
            ("on his way home", after {
                $0.hold(at: 998, feetX: 400, feetY: 900, velocityX: 0)
                $0.drop(at: 999, feetX: 400, feetY: 900)
            }),
            ("held", after { $0.hold(at: 999, feetX: 400, feetY: 900, velocityX: 0) }),
        ]
    }

    @Test("The clock going back doesn't freeze him: he idles at once, and answers a finger, a tap and an act as ever", arguments: [3600.0, 300, 20])
    func clockGoesBack(by back: Double) {
        let now = 1000 - back
        var evening = PipStage()
        evening.ambienceStart = 900
        evening.setEvening(true, at: -1e6)
        for (what, stage) in underWay {
            if !stage.isHeld {
                #expect(!stage.isBusy(at: now) && stage.act(at: now) == nil, "\(what)")
                for t in [now, now + 0.7, now + 1.9] { #expect(stage.scene(at: t) == evening.scene(at: t), "\(what) at \(t)") }
                var tapped = stage
                tapped.tapped(at: now)
                #expect(tapped.act(at: now + 0.1) == .hop && !tapped.isBusy(at: now + PipAct.hop.seconds + 0.1), "\(what)")
                for cuttingIn in [false, true] {
                    var playing = stage
                    playing.play(.rake, at: now, cuttingIn: cuttingIn)
                    #expect(playing.act(at: now + 0.1) == .rake, "\(what)")
                }
            }
            // Picked up, or still held, he is under the finger, kicking; let go he comes home; and he stays himself.
            var held = stage
            held.hold(at: now, feetX: 500, feetY: 800, velocityX: 0)
            let dangling = held.scene(at: now + 0.5)
            #expect(held.isHeld && held.isBusy(at: now + 0.5) && dangling.isHeld, "\(what)")
            #expect(dangling.pose.x == 500 && abs(dangling.pose.y - dangling.pose.lift - 800) < 1e-9, "\(what)")
            #expect(dangling.pose.feet != held.scene(at: now + 0.58).pose.feet, "\(what)")
            var dropped = held
            dropped.drop(at: now + 1, feetX: 500, feetY: 800)
            let home = now + 1 + PipCarry.Return(x: 500, y: 800, facesLeft: false).seconds
            #expect(!dropped.isHeld && dropped.isBusy(at: home - 0.1) && !dropped.isBusy(at: home + 0.1), "\(what)")
            #expect(dropped.isEvening && dropped.ambienceStart == 900, "\(what)")
        }
    }

    @Test("Held as the clock goes back, he stays under the finger until it moves, and can be let go")
    func clockGoesBackHeld() throws {
        let held = try #require(underWay.last).stage
        for now in [-2600.0, 700, 980] {
            #expect(held.isHeld && held.scene(at: now).isHeld)
            let pose = held.scene(at: now).pose
            #expect(pose.x == 400 && abs(pose.y - pose.lift - 900) < 1e-9)
            var dropped = held
            dropped.drop(at: now, feetX: 400, feetY: 900)
            #expect(!dropped.isHeld && dropped.isBusy(at: now + 0.1) && !dropped.isBusy(at: now + 30))
            // And back once more, while he is carried on.
            var carried = held
            carried.hold(at: now, feetX: 500, feetY: 800, velocityX: 0)
            carried.hold(at: now - 100, feetX: 600, feetY: 700, velocityX: 0)
            #expect(carried.scene(at: now - 99.5).pose.x == 600)
            #expect(carried.scene(at: now - 99.5).pose.feet != carried.scene(at: now - 99.42).pose.feet)
            carried.drop(at: now - 99, feetX: 600, feetY: 700)
            #expect(!carried.isHeld && !carried.isBusy(at: now - 60))
        }
    }

    @Test("After the clock goes back a touch near him still catches his eye, whether or not anything else happened")
    func clockGoesBackTouches() {
        for busy in [false, true] {
            var stage = PipStage()
            stage.touched(at: 1000, x: 950, y: 1450)
            if busy { stage.play(.hop, at: 1001) }
            stage.touched(at: 50, x: 1480, y: 1320)
            #expect(stage.scene(at: 50.6).pose.body.gaze.x > 0.6, "\(busy)")
        }
        // Nor does a tap from before it make him smile when the clock comes round to it again.
        var smiling = PipStage()
        smiling.tapped(at: 1000)
        smiling.touched(at: 50, x: 1480, y: 1320)
        #expect(smiling.scene(at: 1000.5, still: true) == .rest)
    }

    @Test("A moment out of order is not the clock going back: only over two seconds before the newest change does he begin again")
    func slightlyOutOfOrder() throws {
        let napping = try #require(underWay.first).stage
        // A frame a few milliseconds before the nap began is the idling before it, as it was, and he is not begun again.
        #expect(napping.scene(at: 998.995).pose.body.gaze == PipIdle.pose(at: 998.995, evening: true, attention: PipAttention(ambienceStart: 900)).body.gaze)
        #expect(!napping.isBusy(at: 998.995) && napping.isBusy(at: 999))
        // A tap that comes a few milliseconds before the act it follows takes its place, eased out of what went before.
        for early in [0.004, 0.5, PipStage.memory - 0.01] {
            var tapped = napping
            tapped.tapped(at: 999 - early)
            #expect(tapped.act(at: 999) == (early < PipAct.hop.seconds ? .hop : nil), "\(early)")
            #expect(tapped.segments[0] == napping.segments[0], "\(early): what he remembers is kept")
        }
        var back = napping
        back.tapped(at: 999 - PipStage.memory - 0.01)
        #expect(back.segments.count == 2 && back.segments[0].entered == -.infinity)
        // Let go a few milliseconds before the finger's last move, he is still let go.
        var held = napping
        held.hold(at: 1000, feetX: 400, feetY: 900, velocityX: 0)
        held.drop(at: 999.995, feetX: 400, feetY: 900)
        #expect(!held.isHeld && held.isBusy(at: 1000.1))
        // An act asked for ahead is not a change that has happened: a pick-up before it is no step back.
        var ahead = napping
        ahead.play(.dance, at: 1020)
        let remembered = ahead.segments[0]
        ahead.hold(at: 1019, feetX: 400, feetY: 900, velocityX: 0)
        #expect(ahead.isHeld && ahead.segments[0] == remembered)
    }

    @Test("However long home is open, the stage remembers only the last few changes")
    func remembersLittle() {
        var stage = PipStage()
        var most = (stretches: 0, touches: 0)
        for step in 0 ..< 700 {
            let t = 5 + 0.37 * Double(step)
            switch step % 7 {
            case 0: stage.tapped(at: t)
            case 1: stage.touched(at: t, x: 1480, y: 1320)
            case 2: stage.hold(at: t, feetX: 900, feetY: 800, velocityX: 0)
            case 3: stage.drop(at: t, feetX: 900, feetY: 800)
            case 4: stage.setEvening(step % 2 == 0, at: t)
            case 5: stage.play(.dance, at: t, cuttingIn: true)
            default: stage.touched(at: t, x: 950, y: 1450)
            }
            most = (max(most.stretches, stage.segments.count), max(most.touches, stage.touches.count))
        }
        #expect(most.stretches <= 8 && most.touches <= 4, "\(most)")
    }

    @Test("Held under Reduce Motion he doesn't kick or wriggle")
    func heldStill() {
        var stage = PipStage()
        stage.hold(at: 30, feetX: 900, feetY: 800, velocityX: 0)
        #expect(stage.scene(at: 30.2, still: true) == stage.scene(at: 31.07, still: true))
        #expect(stage.scene(at: 30.2, still: true).pose.feet == .still)
    }

    // MARK: Home's wiring: what it opens with, and which touches count

    @Test("Home's evening is the clock's evening, its wind-down and the night, until morning")
    func whichPhasesAreEvening() {
        #expect(NowPhase.allCases.filter(\.isEvening) == [.evening, .windDown, .night])
    }

    @Test("Home opened in the evening has its evening life from the first frame, whatever he did when it was last up; an act under way goes on")
    func opensInTheEvening() {
        // The evening's passing face at 116.5 s is sleepy, and the day's is as drawn (`evening`).
        var settled = PipStage()
        settled.setEvening(true, at: -1e6)
        settled.ambienceStart = 90
        var before = PipStage()
        before.tapped(at: 20)
        for (what, stage) in [("first", PipStage()), ("again", before)] {
            var opened = stage
            opened.homeOpens(at: 116.5, evening: true, ambienceStart: 90)
            #expect(opened.isEvening, "\(what)")
            for t in [116.5, 116.52, 116.6, 116.7, 119.2, 122] {
                #expect(opened.scene(at: t) == settled.scene(at: t), "\(what) at \(t)")
                #expect(opened.scene(at: t, still: true).pose.body.face == .still(.sleepy), "\(what), still, at \(t)")
            }
            // And by day again the next morning.
            opened.homeOpens(at: 200, evening: false, ambienceStart: 90)
            #expect(opened.scene(at: 200, still: true) == .rest, "\(what)")
        }
        // Mid-act, or with one asked for a moment ahead, he carries on, and idles as in the evening after.
        for asked in [100.0, 101.2] {
            var dancing = PipStage()
            dancing.ambienceStart = 90
            dancing.play(.dance, at: asked)
            var opened = dancing
            opened.homeOpens(at: 101, evening: true, ambienceStart: 90)
            #expect(opened.scene(at: 102) == dancing.scene(at: 102) && opened.act(at: 102) == .dance && opened.isEvening, "\(asked)")
        }
    }

    @Test("A finger on him, or down while he is held, is no touch beside him: nothing catches his eye once he idles again")
    func touchesThatDontCount() {
        // On his head, his tail and his feet, standing at his spot.
        for (x, y) in [(1200.0, 1460.0), (1060, 1600), (1185, 1655)] {
            var stage = PipStage()
            stage.touched(at: 50, x: x, y: y)
            #expect(stage == PipStage(), "(\(x), \(y))")
        }
        // Where he is now counts: off on his stroll, his empty spot is a place like any other.
        var strolling = PipStage()
        strolling.play(.stroll, at: 50)
        strolling.touched(at: 50 + PipAct.stroll.seconds / 2, x: 1200, y: 1460)
        #expect(strolling.touches.count == 1)
        var held = PipStage()
        held.hold(at: 50, feetX: 900, feetY: 900, velocityX: 0)
        held.touched(at: 50.5, x: 1480, y: 1320)
        #expect(held.touches.isEmpty)
    }

    // MARK: Reduce Motion's face

    /// His face under Reduce Motion never jumps, 240 times a second from `start` to `end`, through `events`. A quarter of a
    /// second's fade moves 0.033 from one to the next (`PipMotionChecks.faceStep`).
    private func checkStill(_ what: String, from start: Double, to end: Double, _ events: [Event]) {
        let show = Show(events)
        func face(_ t: Double) -> PipFaceMix { show.stage(at: t).scene(at: t, still: true).pose.body.face }
        for t in stride(from: start, through: end, by: 1.0 / 240) {
            #expect(PipMotionChecks.faceStep(face(t), face(t + 1.0 / 240)) <= 0.034, "\(what): his face jumps at \(t)")
        }
    }

    @Test("With Reduce Motion his face fades over a quarter of a second: into his smile, out of it 1.5 s after the tap, and into the evening")
    func stillFades() {
        var stage = PipStage()
        stage.tapped(at: 10, still: true)
        func face(_ t: Double) -> PipFaceMix { stage.scene(at: t, still: true).pose.body.face }
        #expect(face(10).main == .asDrawn && face(10.2).main == .happy && face(10.3) == .still(.happy))
        #expect(abs(face(10.05).amount - 0.2) < 1e-9)
        #expect(face(11.5).main == .happy && face(11.74).main == .asDrawn && face(11.76) == .still(.asDrawn))
        checkStill("a tap", from: 9.9, to: 12, [(10, { $0.tapped(at: 10, still: true) })])
        checkStill("the evening and back", from: 9.9, to: 12, [
            (10, { $0.setEvening(true, at: 10) }), (11, { $0.setEvening(false, at: 11) }),
        ])
    }

    @Test("With Reduce Motion, changes on top of each other never jump: tapped as he stops smiling, twice over, and as the evening comes or goes",
          arguments: Array(stride(from: 0.02, through: 1.9, by: 0.11)))
    func stillChangesOverlap(after: Double) {
        let second = 10 + after
        for evening in [false, true] {
            let first: Event = (10, { $0.setEvening(evening, at: 1); $0.tapped(at: 10, still: true) })
            checkStill("tapped again after \(after), evening \(evening)", from: 10.001, to: 14, [first, (second, { $0.tapped(at: second, still: true) })])
            checkStill("the evening turned after \(after), was \(evening)", from: 10.001, to: 14, [
                first, (second, { $0.setEvening(!evening, at: second) }), (second + 0.1, { $0.setEvening(evening, at: second + 0.1) }),
            ])
            checkStill("tapped as the evening turns, after \(after)", from: 10.001, to: 14, [
                (10, { $0.setEvening(!evening, at: 10) }), (second, { $0.tapped(at: second, still: true) }),
            ])
            // He ends as the clock has him, and smiles for 1.5 s from the last tap.
            let show = Show([first, (second, { $0.tapped(at: second, still: true) })])
            #expect(show.stage(at: second + 1.45).scene(at: second + 1.45, still: true).pose.body.face == .still(.happy))
            #expect(show.stage(at: 14).scene(at: 14, still: true).pose.body.face == .still(evening ? .sleepy : .asDrawn))
        }
    }

    @Test("With Reduce Motion the picture needs drawing only while his face fades: the next fade is known ahead, and then there is none")
    func nextFade() throws {
        var stage = PipStage()
        #expect(stage.nextStillFade(after: 5) == nil)
        stage.tapped(at: 10, still: true)
        #expect(stage.nextStillFade(after: 10) == 10 ..< 10.25)
        #expect(stage.nextStillFade(after: 10.2) == 10 ..< 10.25)
        #expect(stage.nextStillFade(after: 10.25) == 11.5 ..< 11.75)
        #expect(stage.nextStillFade(after: 11.75) == nil)
        // Outside the fades nothing changes, so a held picture is right.
        for t in stride(from: 9.0, through: 13, by: 0.01) {
            let face = stage.scene(at: t, still: true).pose.body.face
            let fades = (10 ..< 10.25).contains(t) || (11.5 ..< 11.75).contains(t)
            #expect(fades || face.amount == 1, "\(t)")
        }
        // Home opened, or the clock gone back an hour, leaves no fade behind.
        stage.homeOpens(at: 10.1, evening: true, ambienceStart: nil)
        #expect(stage.nextStillFade(after: 10.1) == nil)
        var back = PipStage()
        back.setEvening(true, at: 5000)
        #expect(back.scene(at: 1400, still: true).pose.body.face == .still(.sleepy) && back.nextStillFade(after: 1400) == nil)
        back.tapped(at: 1400, still: true)
        #expect(back.scene(at: 1401, still: true).pose.body.face == .still(.happy))
        #expect(back.scene(at: 1402, still: true).pose.body.face == .still(.sleepy))
    }

    @Test("A tap with Reduce Motion is only a smile: he isn't in the middle of a hop when it is switched off")
    func stillTapDoesNotHop() {
        var stage = PipStage()
        stage.tapped(at: 10, still: true)
        #expect(!stage.isBusy(at: 10.3) && stage.scene(at: 10.3) == PipStage().scene(at: 10.3))
        // And one before it was switched on still ends its smile.
        var hopping = PipStage()
        hopping.tapped(at: 10)
        #expect(hopping.isBusy(at: 10.3) && hopping.scene(at: 11, still: true).pose.body.face == .still(.happy))
        #expect(hopping.nextStillFade(after: 11) == 11.5 ..< 11.75 && hopping.scene(at: 11.8, still: true) == .rest)
    }
}
