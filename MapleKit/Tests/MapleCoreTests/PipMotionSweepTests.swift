import Foundation
import Testing
@testable import MapleCore

/// Everything he does at home, frame by frame at 120 frames a second. Every number is a number and every bend is within
/// its limits. No part jumps from one frame to the next, including into and out of each act (`PipMotionChecks`, with
/// `PipNoSnaps`'s limits). His face changes only by dissolving, or inside a blink.
///
/// The acts, being held, the kinds of way home and idling are each also measured by `PipNoSnaps` on two grids half a
/// frame apart, in `PipAtHomeTests` and `PipCarryTests`, so here one grid is enough. The ways home that only this
/// suite tries are measured on both.
@Suite("Pip's motion sweep: every act, held, every way home and idling, at 120 frames a second")
struct PipMotionSweepTests {
    private typealias Frame = (time: Double, pose: PipHomePose)
    private let degree = Double.pi / 180

    /// The acts whose chest bends: the big moments (spec §2.1).
    private static let chestActs: Set<PipAct> = [.leafJump, .dance, .nap]

    /// Where he can be let go: on the grass, high in the air, in the maple's leaves and on its trunk, at the bottom
    /// edge, inside the van, over the sleeping cat, in the middle of the picture, on the bench, on a roof crate, on the
    /// worktop, and right at his spot.
    private static let drops = [
        HomePoint(400, HomeGround.landing(x: 400)), HomePoint(1600, 400), HomePoint(250, 600), HomePoint(300, 1000),
        HomePoint(900, 2140), HomePoint(1250, 1450), HomePoint(900, 1000), HomePoint(700, 900),
        HomePoint(1265, 1740), HomePoint(1100, 700), HomePoint(480, 1450), HomePoint(PipHome.standX, PipHome.standY),
    ]

    /// Frames 1/120 s apart from `start` to `end`.
    private func frames(from start: Double, to end: Double, _ pose: (Double) -> PipHomePose) -> [Frame] {
        (0 ... Int(((end - start) * 120).rounded())).map { step in
            let time = start + Double(step) / 120
            return (time, pose(time))
        }
    }

    /// Every number about him is a number, and every bend is within its limits. (The first frame to break each rule
    /// is named: one check for them all keeps the sweep quick.)
    private func checkShape(_ shown: [Frame], _ what: String) {
        let broken = shown.first { !PipMotionChecks.isFinite($0.pose) }
        #expect(broken == nil, "\(what) at \(broken?.time ?? 0): not a number")
        let bent = shown.first { !$0.pose.body.isWithinLimits }
        #expect(bent == nil, "\(what) at \(bent?.time ?? 0): bent past its limits")
    }

    /// No part of any frame kinks between the frames either side of it.
    private func checkKinks(_ shown: [Frame], _ what: String) {
        guard shown.count > 2 else {
            Issue.record("\(what): too few frames to measure")
            return
        }
        for index in 1 ..< shown.count - 1 {
            let kinks = PipMotionChecks.kinks(shown[index - 1].pose, shown[index].pose, shown[index + 1].pose)
            if !kinks.isEmpty { Issue.record("\(what) at \(shown[index].time): \(kinks)") }
        }
    }

    /// His face changes only by dissolving, at most 0.2 of the drawing a frame (a 0.1 s dissolve moves about 0.17), or
    /// inside a blink that opens again within 0.13 s.
    private func checkFaces(_ shown: [Frame], _ what: String) {
        var closedAt: Double?
        for (a, b) in zip(shown, shown.dropFirst()) {
            let (was, now) = (a.pose.body.face, b.pose.body.face)
            if PipMotionChecks.closes(was, now) {
                closedAt = b.time
            } else if PipMotionChecks.opens(was, now) {
                #expect(closedAt != nil, "\(what): his eyes open at \(b.time) without having closed")
                closedAt = nil
            } else {
                #expect(PipMotionChecks.faceStep(was, now) <= 0.2, "\(what): his face jumps at \(b.time)")
            }
            if let closed = closedAt, b.time - closed > 0.13 {
                Issue.record("\(what): his eyes stay shut from \(closed)")
                closedAt = nil
            }
        }
    }

    /// What every way home keeps to, whatever frames `shown` it is measured on: shape, faces, and leaning only forward,
    /// and only a little.
    private func checkWayHome(_ shown: [Frame], of plan: PipCarry.Return, _ what: String) {
        checkShape(shown, what)
        checkFaces(shown.filter { $0.time < plan.seconds }, what)
        #expect(shown.allSatisfy { $0.pose.body.chest >= 0 && $0.pose.body.chest <= 3 * degree + 1e-9 }, "\(what)")
    }

    /// One whole way home that no other suite tries, on both of `PipNoSnaps`'s grids.
    private func checkNewWayHome(from drop: HomePoint, facesLeft: Bool) {
        let plan = PipCarry.Return(x: drop.x, y: drop.y, facesLeft: facesLeft)
        let what = "home from (\(drop.x), \(drop.y))\(facesLeft ? ", facing left" : "")"
        var grids: [[Frame]] = []
        PipNoSnaps.check(what, from: 0, through: plan.seconds + 2.5 / 120) { time in
            let scene = plan.scene(at: time)
            // Time goes back to the start when the second grid begins.
            if time <= grids.last?.last?.time ?? .infinity { grids.append([]) }
            grids[grids.count - 1].append((time, scene.pose))
            return scene
        }
        #expect(grids.count == 2, "\(what)")
        for shown in grids { checkWayHome(shown, of: plan, what) }
    }

    @Test("Every act: numbers, limits, no kinks from the rest before it to the rest after it, faces that dissolve; only the big moments bend his chest",
          arguments: PipAct.allCases)
    func acts(act: PipAct) {
        // Two frames of rest either side, so starting and ending are checked too.
        let shown = frames(from: -2.0 / 120, to: act.seconds + 2.0 / 120) { act.scene(at: $0).pose }
        checkShape(shown, "\(act)")
        checkKinks(shown, "\(act)")
        // The stage joins his faces across a start or an end (`PipStage`), so only the act's own changes are checked here.
        checkFaces(shown.filter { $0.time > 0 && $0.time < act.seconds }, "\(act)")
        if !Self.chestActs.contains(act) {
            #expect(shown.allSatisfy { $0.pose.body.chest == 0 }, "\(act)")
        }
    }

    @Test("Held, at his own size or from the basket: numbers, limits, upright, no kinks, faces that dissolve")
    func held() {
        for size in [1.0, PipHome.basketSize] {
            let shown = frames(from: 0, to: 4) {
                PipCarry.held(feetX: 900, feetY: 800, facesLeft: false, time: $0, size: size).pose
            }
            let what = "held from size \(size)"
            checkShape(shown, what)
            checkKinks(shown, what)
            checkFaces(shown, what)
            #expect(shown.allSatisfy { $0.pose.body.chest == 0 && $0.pose.body.head == 0 }, "\(what)")
        }
    }

    @Test("Every kind of way home: numbers, limits, leaning only forward, no kinks from the drop to the rest after it, faces that dissolve",
          arguments: drops, [false, true])
    func waysHome(drop: HomePoint, facesLeft: Bool) {
        let plan = PipCarry.Return(x: drop.x, y: drop.y, facesLeft: facesLeft)
        let what = "home from \(drop)\(facesLeft ? ", facing left" : "")"
        let shown = frames(from: 0, to: plan.seconds + 2.0 / 120) { plan.scene(at: $0).pose }
        checkWayHome(shown, of: plan, what)
        checkKinks(shown, what)
    }

    /// The picture where he can be held, in `columns` by `rows` parts: `anywhere` lets him go once in each.
    private static let columns = 10
    private static let rows = 4

    /// Where `anywhere` lets him go along a row: a random place in each part of the picture, the same ones every time.
    /// These are chosen: before Task 23 his ears stepped on the way home from three of them, his tail from two and his
    /// arms from one, so all but the rarest of the faults in `stepped` show here too.
    private static func anywhereDrops(row: Int) -> [HomePoint] {
        (0 ..< columns).map { column in
            let index = 32000 + row * columns + column
            let across = (Double(column) + PipCurve.unit(index, 71)) / Double(columns)
            let down = (Double(row) + PipCurve.unit(index, 72)) / Double(rows)
            let x = PipCurve.mix(HomeGround.leftmost, HomeGround.rightmost, across)
            return HomePoint(x, PipCurve.mix(HomeGround.highest, HomeGround.lawnFront(x: x), down))
        }
    }

    @Test("Let go anywhere over the picture, facing either way, his way home passes the same checks",
          arguments: 0 ..< rows, [false, true])
    func anywhere(row: Int, facesLeft: Bool) {
        // Half the places facing each way, every other one along the row.
        for (column, drop) in Self.anywhereDrops(row: row).enumerated() where column.isMultiple(of: 2) == facesLeft {
            checkNewWayHome(from: drop, facesLeft: facesLeft)
        }
    }

    /// Where he was let go when a part of him stepped, before Task 23, in thousands of random drops: his ears as he
    /// landed from high up, his tail as he turned round and ran from the foot of the maple, his arms as he came down a
    /// few px onto the bench, and his far arm on a climb of under 100 px. The last two: his tail, let go a few px above
    /// where a perch or the van's floor ends, as he came down up to 2 px to the side.
    private static let stepped: [(point: HomePoint, facesLeft: Bool)] = [
        (HomePoint(808, 526), false), (HomePoint(249, 196), false), (HomePoint(1265, 1744), false),
        (HomePoint(1265, 1746), false), (HomePoint(402.7, 922.6), true),
        (HomePoint(1249.22, 785.94), false), (HomePoint(1068.03, 1595.97), false),
    ]

    @Test("Where a part of him once stepped on the way home, nothing does now", arguments: stepped.indices)
    func onceStepped(index: Int) {
        checkNewWayHome(from: Self.stepped[index].point, facesLeft: Self.stepped[index].facesLeft)
    }

    @Test("Idling by day and in the evening, with touches and falling leaves catching his eye: numbers, limits, no kinks, faces that dissolve, blinks that open again",
          arguments: [false, true])
    func idling(evening: Bool) {
        // Two touches 1.2 s apart, so one look lies over another, and a third later; the leaves fall from the start.
        let touches = [
            PipAttention.Touch(x: 1480, y: 1320, at: 20), PipAttention.Touch(x: 1000, y: 1500, at: 21.2),
            PipAttention.Touch(x: 1300, y: 1600, at: 47),
        ]
        let attention = PipAttention(touches: touches, ambienceStart: 0)
        let what = evening ? "idling in the evening" : "idling"
        let shown = frames(from: 0, to: 90) { PipIdle.pose(at: $0, evening: evening, attention: attention) }
        checkShape(shown, what)
        checkKinks(shown, what)
        checkFaces(shown, what)
        #expect(shown.allSatisfy { $0.pose.body.chest == 0 }, "\(what)")
        // Something did catch his eye.
        #expect(shown.contains { abs($0.pose.body.gaze.x) > 0.3 }, "\(what)")
        let blinking = frames(from: 0, to: 90) { PipIdle.blinkingPose(at: $0, evening: evening) }
        checkFaces(blinking, "\(what), blinking")
        #expect(blinking.contains { $0.pose.body.face.main.eyesClosed }, "\(what)")
    }
}
