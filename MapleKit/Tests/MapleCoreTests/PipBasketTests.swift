import Foundation
import Testing
@testable import MapleCore

@Suite("Pip collects leaves in his basket while a session runs: his eyes and head follow each one in, and he is happy when it lands")
struct PipBasketTests {
    private let degree = Double.pi / 180
    private let times = stride(from: 0.0, through: 60, by: 1.0 / 30).map { $0 }

    @Test("The basket fills as the session goes on: a leaf or two at the start, heaped at the end, never more than it holds")
    func heapGrows() {
        #expect(PipBasket.heap(fraction: 0) == 1)
        #expect(PipBasket.heap(fraction: 1) == PipBasket.heapSlots)
        #expect(PipBasket.heap(fraction: 2) == PipBasket.heapSlots)
        #expect(PipBasket.heap(fraction: -1) == 1)
        #expect(PipBasket.heap(fraction: .nan) == 1)
        let counts = stride(from: 0.0, through: 1, by: 0.01).map { PipBasket.heap(fraction: $0) }
        // Only ever more, one leaf at a time.
        for (a, b) in zip(counts, counts.dropFirst()) {
            #expect(b == a || b == a + 1)
        }
    }

    @Test("Every few seconds a leaf comes down into the basket: it starts up in the canopy and ends in the basket's mouth")
    func catches() {
        // The owner, 28 Nov 2026: "where is the animation of pip collecting the leafs".
        var arrivals = 0
        var wasVisible = false
        for time in times {
            let now = PipBasket.catching(at: time)
            if let leaf = now.leaf {
                #expect(leaf.opacity >= 0 && leaf.opacity <= 1)
                #expect(leaf.y <= PipBasket.mouth.y + 1)
                wasVisible = true
            } else if wasVisible {
                arrivals += 1
                wasVisible = false
            }
        }
        #expect(arrivals >= 8)
        let starts = times.compactMap { PipBasket.catching(at: $0).leaf }.filter { $0.progress < 0.02 }
        let ends = times.compactMap { PipBasket.catching(at: $0).leaf }.filter { $0.progress > 0.98 }
        #expect(!starts.isEmpty && starts.allSatisfy { $0.y < PipBasket.mouth.y - 300 })
        #expect(!ends.isEmpty && ends.allSatisfy { abs($0.x - PipBasket.mouth.x) < 12 && abs($0.y - PipBasket.mouth.y) < 12 })
    }

    @Test("The basket dips when a leaf lands, a little, and settles back")
    func dips() {
        let all = times.map { PipBasket.catching(at: $0) }
        #expect(all.allSatisfy { $0.dip >= 0 && $0.dip <= 10 })
        #expect(all.map(\.dip).max()! > 4)
        #expect(all.contains { $0.dip == 0 })
        for (a, b) in zip(all, all.dropFirst()) {
            #expect(abs(a.dip - b.dip) < 2.5)
        }
        #expect(PipBasket.catching(at: .nan) == PipBasket.catching(at: 0))
        #expect(PipBasket.Catch.still == PipBasket.Catch(leaf: nil, look: .ahead, headTilt: 0, dip: 0))
    }

    @Test("His eyes follow each leaf from the canopy down into the basket, his head a moment behind, up to 6°, never his whole body")
    func follows() {
        // Just off the canopy: up and ahead of him.
        let early = PipBasket.catching(at: 0.6)
        #expect(early.look.x > 0.5 && early.look.y < -0.2)
        #expect(early.headTilt < -1.5 * degree)
        // Nearly in the basket: down and ahead.
        let late = PipBasket.catching(at: 2.85)
        #expect(late.look.x > 0.4 && late.look.y > 0.5)
        #expect(late.headTilt > 3 * degree)
        // Long after it landed: nothing to follow.
        let after = PipBasket.catching(at: 5)
        #expect(after.look == .ahead && after.headTilt == 0)
        let all = times.map { PipBasket.catching(at: $0) }
        for now in all {
            #expect(hypot(now.look.x, now.look.y) <= 1 + 1e-9)
            #expect(abs(now.headTilt) <= PipBasket.headReach + 1e-12)
        }
        // Smoothly, at 30 frames a second.
        for (a, b) in zip(all, all.dropFirst()) {
            #expect(hypot(b.look.x - a.look.x, b.look.y - a.look.y) < 0.15)
            #expect(abs(b.headTilt - a.headTilt) < 0.5 * degree)
        }
        // Up as it leaves the canopy, down as it reaches the basket.
        let one = stride(from: 0.0, to: 3, by: 1.0 / 30).map { PipBasket.catching(at: $0).look.y }
        let top = one.firstIndex(of: one.min()!)!
        let bottom = one.firstIndex(of: one.max()!)!
        #expect(top < bottom && one.max()! - one.min()! > 1)
    }

    @Test("Each catch makes him happy for 0.6 s, from the moment the leaf lands")
    func happyOnEachCatch() {
        #expect(PipBasket.happySeconds == 0.6)
        for k in 0 ..< 5 {
            let lands = Double(k) * PipBasket.period + 3
            #expect(PipBasket.body(at: lands + 0.3).face.main == .happy, "catch \(k)")
            #expect(PipBasket.body(at: lands + 0.8).face.main == .asDrawn, "catch \(k)")
            #expect(PipBasket.body(at: lands - 0.5).face.main != .happy, "catch \(k)")
        }
    }

    @Test("Between catches he looks about, his head going with some of his looks, and he breathes")
    func idleLife() {
        let between = stride(from: 0.0, through: 120, by: 1.0 / 30).filter { time in
            time / PipBasket.period - (time / PipBasket.period).rounded(.down) > 0.7
        }
        let looks = Set(between.map { time -> String in
            let gaze = PipBasket.body(at: time).gaze
            return "\((gaze.x * 20).rounded()),\((gaze.y * 20).rounded())"
        })
        #expect(looks.count >= 3)
        #expect(between.contains { abs(PipBasket.body(at: $0).head) > 2 * degree })
        let breaths = stride(from: 0.0, through: 10, by: 1.0 / 30).map { PipBasket.breath(at: $0) }
        #expect(breaths.allSatisfy { $0 >= 0.988 - 1e-12 && $0 <= 1.012 + 1e-12 })
        #expect(breaths.min()! < 0.99 && breaths.max()! > 1.01)
    }

    @Test("As the screen dims he eases from wherever he is to still, exactly as drawn, his own face with him: never frozen mid-look or with his eyes shut")
    func goesStill() {
        for time in [0.6, 2.85, 3.3, 4.6, 17.2] {
            #expect(PipBasket.body(at: time, stillness: 0) == PipBasket.body(at: time))
            #expect(PipBasket.body(at: time, stillness: 1) == .rest)
            #expect(PipBasket.breath(at: time, stillness: 0) == PipBasket.breath(at: time))
            #expect(PipBasket.breath(at: time, stillness: 1) == 1)
            // Over the 0.6 s the screen takes, nothing jumps.
            let bodies = (0 ... 72).map { PipBasket.body(at: time, stillness: PipCurve.ease(Double($0) / 72)) }
            for (a, b) in zip(bodies, bodies.dropFirst()) {
                #expect(PipMapleChecks.jumps(a, b).isEmpty && PipMotionChecks.faceStep(a.face, b.face) <= 0.2, "from \(time)")
            }
        }
        // Smiling at a leaf, his smile dissolves.
        #expect(PipBasket.body(at: 3.3).face.main == .happy)
        #expect(PipBasket.body(at: 3.3, stillness: 0.5).face == PipFaceMix(from: .happy, to: .asDrawn, amount: 0.5))
        #expect(PipBasket.body(at: 3.3, stillness: .nan) == .rest)
    }

    @Test("In the maple his body stays inside its limits, his chest still, and nothing jumps, kinks or steps, by the measure of everything he does at home")
    func bodySmooth() {
        PipNoSnaps.check("the maple", from: 0, through: 60) { time in
            let body = PipBasket.body(at: time)
            #expect(body.isWithinLimits && body.chest == 0, "at \(time)")
            var scene = PipScene(pose: PipMapleChecks.pose(body, squash: PipBasket.breath(at: time)))
            scene.handingOver = 1
            return scene
        }
        #expect(PipBasket.body(at: .nan) == PipBasket.body(at: 0))
        #expect(PipBasket.body(at: -5) == PipBasket.body(at: 0))
    }
}
