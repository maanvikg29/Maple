import Foundation
import Testing
@testable import MapleCore

@Suite("Pip's films: carrying his basket to the maple as a session starts, and home again as it ends")
struct VanFilmTests {
    private let degree = Double.pi / 180
    /// The maple scene's fit over home's on a phone the shape of their pictures (1.55 on an iPhone 17).
    private let k = VanCanvas.home.height / VanCanvas.tree.height
    private let films: [VanFilm] = [.start, .end, .endEarly]

    private func frames(_ film: VanFilm, step: Double = 1.0 / 60) -> [(time: Double, frame: VanFilmFrame)] {
        stride(from: 0.0, through: film.seconds, by: step).map { ($0, film.frame(at: $0, k: k)) }
    }

    /// The part of home's picture a camera shows, in its pixels (the screen has the picture's shape).
    private func shown(_ camera: VanCamera) -> (left: Double, right: Double, top: Double, bottom: Double) {
        let halfWidth = VanCanvas.home.width / camera.zoom / 2
        let halfHeight = VanCanvas.home.height / camera.zoom / 2
        return (camera.x - halfWidth, camera.x + halfWidth, camera.y - halfHeight, camera.y + halfHeight)
    }

    /// Whether any of Pip shows: at home his tail to his nose and feet to ears; in the maple, his square.
    private func visible(_ frame: VanFilmFrame) -> Bool {
        let view = shown(frame.camera)
        func overlaps(_ left: Double, _ right: Double, _ top: Double, _ bottom: Double) -> Bool {
            left < view.right && right > view.left && top < view.bottom && bottom > view.top
        }
        if let home = frame.home {
            let pose = home.pose
            let feet = pose.y - pose.lift
            let left = pose.facesLeft ? pose.x - 90 : pose.x - 150
            if overlaps(left, left + 240, feet - 270, feet + 10) { return true }
        }
        if let tree = frame.tree, overlaps(tree.x - 200, tree.x + 200, tree.y - 360, tree.y + 20) { return true }
        if frame.tumbling { return true }
        return false
    }

    // MARK: The camera

    @Test("The camera's framings: home's, the maple scene's, and the canopy close-up both scenes share")
    func cameras() {
        #expect(VanCamera.home == VanCamera(x: 928, y: 2018, zoom: 1))
        #expect(VanCamera.tree(k: 1.55) == VanCamera(x: 600, y: 1300, zoom: 1.55))
        #expect(VanCamera.canopy == VanCamera(x: 600, y: 800, zoom: 2.6))
        #expect(VanCamera.mix(.home, .canopy, 0) == .home)
        #expect(VanCamera.mix(.home, .canopy, 1) == .canopy)
        let half = VanCamera.mix(.home, .canopy, 0.5)
        #expect(half.zoom > 1 && half.zoom < 2.2)
        #expect(VanCamera.mix(.home, .canopy, .nan) == .home)
    }

    @Test("The camera never shows past the picture: the maple runs on off the screen, never ending in bare sky")
    func insideThePicture() {
        for film in films {
            for (time, frame) in frames(film) {
                let view = shown(frame.camera)
                #expect(view.top >= -0.5, "\(film) shows above the picture at \(time): \(view.top)")
                #expect(view.left >= -0.5, "\(film) shows left of the picture at \(time)")
                #expect(view.right <= VanCanvas.home.width + 0.5, "\(film) shows right of home's picture at \(time)")
                // The maple scene is narrower than home's picture.
                if frame.dissolve > 0 {
                    #expect(view.right <= VanCanvas.tree.width + 0.5, "\(film) shows right of the maple scene at \(time)")
                }
            }
        }
    }

    // MARK: Their ends

    @Test("The start film opens on home as it is and closes on the session's maple, Pip settled, its words in")
    func startEnds() {
        let first = VanFilm.start.frame(at: 0, k: k)
        #expect(first.camera == .home)
        #expect(first.dissolve == 0)
        #expect(first.home?.pose == .rest)
        #expect(first.home?.basket == .bench)
        #expect(first.basketOnBench)
        #expect(first.tree == nil)
        #expect(first.words == 0)
        let last = VanFilm.start.frame(at: VanFilm.start.seconds, k: k)
        #expect(last.camera == .tree(k: k))
        #expect(last.dissolve == 1)
        #expect(last.home == nil)
        #expect(last.tree?.settled == true)
        #expect(last.tree.map { abs($0.x - 440) < 1e-9 && abs($0.y - 668) < 1e-9 } == true)
        #expect(last.words == 1)
    }

    @Test("The end films open on the session's maple, Pip settled, and close on home with him at his spot, the basket on the bench")
    func endEnds() {
        for film in [VanFilm.end, .endEarly] {
            let first = film.frame(at: 0, k: k)
            #expect(first.camera == .tree(k: k))
            #expect(first.dissolve == 1)
            #expect(first.words == 1)
            #expect(first.home == nil)
            if film == .end {
                #expect(first.tree?.settled == true)
                #expect(first.treeHeap == PipBasket.heapSlots)
            } else {
                #expect(first.tumble == 0)
                #expect(first.tumbling)
            }
            let last = film.frame(at: film.seconds, k: k)
            #expect(last.camera == .home)
            #expect(last.dissolve == 0)
            #expect(last.home == .rest)
            #expect(last.basketOnBench)
            #expect(last.tree == nil)
            #expect(last.words == 0)
        }
    }

    @Test("Each film runs about nine to twelve seconds: the early end is the longest, as he walks home")
    func lengths() {
        #expect(VanFilm.start.seconds > 8.5 && VanFilm.start.seconds < 9.5)
        #expect(VanFilm.end.seconds > 9 && VanFilm.end.seconds < 10.5)
        #expect(VanFilm.endEarly.seconds > 9 && VanFilm.endEarly.seconds < 12.5)
    }

    // MARK: The match dissolve

    @Test("While one scene melts into the other the camera holds on the canopy, and Pip is out of the picture")
    func dissolves() {
        for film in films {
            let all = frames(film)
            let melting = all.filter { $0.frame.dissolve > 0 && $0.frame.dissolve < 1 }
            #expect(!melting.isEmpty)
            for (time, frame) in melting {
                #expect(frame.camera == .canopy, "\(film) at \(time)")
                #expect(!visible(frame), "Pip shows in \(film) at \(time)")
            }
            // Just before and just after, too: he has gone out of the frame, and comes in from outside it.
            let first = melting.first!.time
            let last = melting.last!.time
            let before = film.frame(at: first - 1.0 / 60, k: k)
            let after = film.frame(at: last + 1.0 / 60, k: k)
            #expect(!visible(before), "\(film) before the dissolve")
            #expect(!visible(after), "\(film) after the dissolve")
        }
    }

    // MARK: Pip

    @Test("Pip never jumps from one frame to the next, except where one scene hands him to the other")
    func continuous() {
        for film in films {
            var last: (scene: Int, x: Double, y: Double)?
            for (time, frame) in frames(film) {
                var now: (scene: Int, x: Double, y: Double)?
                if let home = frame.home {
                    now = (0, home.pose.x, home.pose.y - home.pose.lift)
                } else if let tree = frame.tree {
                    now = (1, tree.x, tree.y)
                }
                if let now, let last, now.scene == last.scene {
                    #expect(hypot(now.x - last.x, now.y - last.y) < 60, "\(film) jumps at \(time)")
                }
                last = now
            }
        }
    }

    @Test("He takes the basket from the bench as he sets off, and puts it back when he's home")
    func basket() {
        let start = frames(VanFilm.start).filter { $0.frame.home != nil }
        #expect(start.contains { $0.frame.home?.basket == .bench })
        #expect(start.contains { if case .carried = $0.frame.home?.basket { true } else { false } })
        for (_, frame) in start {
            #expect(frame.basketOnBench == (frame.home?.basket == .bench))
        }
        // Once he has it, it isn't on the bench while he's away.
        let away = frames(VanFilm.start).filter { $0.frame.home == nil }
        #expect(away.allSatisfy { !$0.frame.basketOnBench })
        let end = frames(VanFilm.end)
        #expect(end.filter { $0.frame.home == nil }.allSatisfy { !$0.frame.basketOnBench })
    }

    @Test("A finished session's leaves go into the big basket: the counter moves only as they tip in")
    func tipping() {
        let all = frames(VanFilm.end)
        let firstLeaf = all.first { $0.frame.home?.props.isEmpty == false }!.time
        let lastLeaf = all.last { $0.frame.home?.props.isEmpty == false }!.time
        for (time, frame) in all {
            if time < firstLeaf { #expect(frame.counter == 0, "at \(time)") }
            if time > lastLeaf + 0.05 { #expect(frame.counter == 1, "at \(time)") }
        }
        // The counter only goes up.
        for (a, b) in zip(all, all.dropFirst()) { #expect(b.frame.counter >= a.frame.counter) }
        // The leaves go from his basket down into the big one's mouth.
        let leaves = all.flatMap { $0.frame.home?.props ?? [] }
        #expect(leaves.allSatisfy { $0.x > 200 && $0.x < 440 && $0.y > 1560 && $0.y < 1760 })
    }

    @Test("A session ended early loses its leaves: no tipping, and the counter never moves")
    func early() {
        for (_, frame) in frames(VanFilm.endEarly) {
            #expect(frame.counter == 0)
            #expect(frame.home?.props.isEmpty ?? true)
            if case let .carried(heap, _) = frame.home?.basket { #expect(heap == 0) }
            if let heap = frame.treeHeap { #expect(heap == 0) }
        }
        // He tumbles out with it, then goes and picks it up off the grass.
        let all = frames(VanFilm.endEarly)
        #expect(all.contains { $0.frame.pail != nil })
        #expect(all.contains { $0.frame.tree != nil && $0.frame.treeHeap == 0 })
    }

    @Test("After an early end he walks home, clearly slower than he runs home after a finished session")
    func walksAfterAnEarlyEnd() {
        func pace(_ film: VanFilm) -> Double {
            // Along the front of the grass, past the big basket, well before the doormat.
            let moving = frames(film).compactMap { item -> (Double, Double)? in
                guard let home = item.frame.home, home.pose.x > 300, home.pose.x < 900 else { return nil }
                return (item.time, home.pose.x)
            }
            guard let first = moving.first, let last = moving.last, last.0 > first.0 else { return 0 }
            return (last.1 - first.1) / (last.0 - first.0)
        }
        #expect(pace(.endEarly) < 0.7 * pace(.end), "\(pace(.endEarly)) against \(pace(.end))")
        #expect(pace(.endEarly) > 150)
    }

    @Test("Climbing, he goes up the trunk in three bounds, and in the end film down it in three")
    func bounds() {
        func stops(_ film: VanFilm) -> [Double] {
            var heights: [Double] = []
            var held = 0
            var last: Double?
            for (_, frame) in frames(film) {
                guard let tree = frame.tree, tree.x < 620 else { last = nil; continue }
                if let last, abs(tree.y - last) < 0.01 {
                    held += 1
                    if held == 5, heights.last.map({ abs($0 - tree.y) > 1 }) ?? true { heights.append(tree.y) }
                } else {
                    held = 0
                }
                last = tree.y
            }
            return heights
        }
        let up = stops(.start)
        #expect(up.count == 4, "\(up)")
        #expect(up.map { $0.rounded() } == [1598, 1288, 978, 668])
        let down = stops(.end)
        #expect(down.map { $0.rounded() } == [668, 978, 1288, 1598], "\(down)")
    }

    @Test("Words: the session's fade in as he settles at the start, and out as he stands up at the end")
    func words() {
        let start = frames(VanFilm.start)
        #expect(start.filter { $0.time < 8 }.allSatisfy { $0.frame.words == 0 })
        let end = frames(VanFilm.end)
        #expect(end.filter { $0.time > 0.6 }.allSatisfy { $0.frame.words == 0 })
    }

    @Test("Times out of range are its first or last frame; NaN is the first")
    func clamped() {
        for film in films {
            #expect(film.frame(at: .nan, k: k) == film.frame(at: 0, k: k))
            #expect(film.frame(at: -3, k: k) == film.frame(at: 0, k: k))
            #expect(film.frame(at: film.seconds + 4, k: k) == film.frame(at: film.seconds, k: k))
            #expect(film.frame(at: .infinity, k: k) == film.frame(at: film.seconds, k: k))
        }
    }

    // MARK: Pip's body

    /// Every film's frames at 120 a second, worked out once for the tests of his body.
    private static let sampled: [VanFilm: [(time: Double, frame: VanFilmFrame)]] = {
        let k = VanCanvas.home.height / VanCanvas.tree.height
        var out: [VanFilm: [(time: Double, frame: VanFilmFrame)]] = [:]
        for film in [VanFilm.start, .end, .endEarly] {
            out[film] = stride(from: 0.0, through: film.seconds, by: 1.0 / 120).map { (time: $0, frame: film.frame(at: $0, k: k)) }
        }
        return out
    }()

    /// The Pip a frame draws, as a pose the stage's checks take (`PipMotionChecks`): at home (scene 0), or in the
    /// maple (1), where a settled Pip is the session's (`PipBasket`, on the frame's catch clock) and a tumbling one the
    /// fall's. Nil while he is out of both.
    private func drawn(_ frame: VanFilmFrame) -> (scene: Int, pose: PipHomePose)? {
        if let home = frame.home { return (0, home.pose) }
        if let fall = frame.fall { return (1, PipMapleChecks.pose(fall.body, squash: fall.squash)) }
        if let tree = frame.tree {
            guard tree.settled else { return (1, PipMapleChecks.pose(tree.body, squash: tree.squash)) }
            return (1, tree.catchClock.map(session) ?? .rest)
        }
        return nil
    }

    /// The session's Pip at a moment of his catch clock.
    private func session(_ clock: Double) -> PipHomePose {
        PipMapleChecks.pose(PipBasket.body(at: clock), squash: PipBasket.breath(at: clock))
    }

    @Test("His body stays inside its limits in every frame of every film")
    func bodiesWithinLimits() {
        for film in films {
            for (time, frame) in Self.sampled[film]! {
                guard let pip = drawn(frame) else { continue }
                #expect(pip.pose.body.isWithinLimits, "\(film) at \(time)")
            }
        }
    }

    /// The Pip a frame draws, as the measure of everything he does at home takes him (`PipNoSnaps`), his far paw with him.
    private func snapScene(_ film: VanFilm, at time: Double, joining join: VanFilmJoin = VanFilmJoin()) -> PipScene {
        let frame = film.frame(at: time, k: k, joining: join)
        if let home = frame.home { return home }
        guard let pip = drawn(frame) else {
            Issue.record("\(film) at \(time): he is out of both scenes")
            return .rest
        }
        var scene = PipScene(pose: pip.pose)
        // As the stage draws him: out when he has a basket, unless the film says how far.
        scene.handingOver = frame.treeHandOut ?? (frame.treeHeap == nil ? 0 : 1)
        return scene
    }

    /// Each film's stretches with him in one scene.
    private static let stretches: [(film: VanFilm, scene: String, from: Double, to: Double)] = [
        (.start, "home", 0, 4.4 - 1e-6), (.start, "the maple", 5.1, VanFilm.start.seconds),
        (.end, "the maple", 0, 2.7 - 1e-6), (.end, "home", 3.4, VanFilm.end.seconds + 2.5 / 120),
        (.endEarly, "the maple", 0, 5.1 - 1e-6), (.endEarly, "home", 5.8, VanFilm.endEarly.seconds + 2.5 / 120),
    ]

    @Test("No part of him jumps, kinks or steps in any film, by the measure of everything he does at home, on two grids, even where one way of moving hands him to the next",
          arguments: stretches.indices)
    func noPartJumps(index: Int) {
        let part = Self.stretches[index]
        PipNoSnaps.check("\(part.film) in \(part.scene)", from: part.from, through: part.to) { snapScene(part.film, at: $0) }
    }

    @Test("He leans from the waist only in big moments: running with his basket, tipping its leaves into the big one, and bending to the bench as it changes hands")
    func chestOnlyInBigMoments() {
        let windows: [VanFilm: [(from: Double, to: Double)]] = [
            .start: [(1.0, 1.5), (2.2, 4.4), (5.1, 6.5)],
            .end: [(1.7, 2.7), (3.6, 8.6 + 1e-6), (9.0, 9.35 + 1e-6)],
            // The bench: from 0.9 to 0.55 s before he is home.
            .endEarly: [(VanFilm.endEarly.seconds - 0.9, VanFilm.endEarly.seconds - 0.55 + 1e-6)],
        ]
        for film in films {
            let frames = Self.sampled[film]!
            for (time, frame) in frames {
                guard let pip = drawn(frame) else { continue }
                if !windows[film]!.contains(where: { time >= $0.from && time <= $0.to }) {
                    #expect(abs(pip.pose.body.chest) < 1e-9, "\(film) leans at \(time)")
                }
            }
            for window in windows[film]! {
                let most = frames.filter { $0.time >= window.from && $0.time <= window.to }
                    .compactMap { drawn($0.frame)?.pose.body.chest }.max() ?? 0
                #expect(most > 2 * Double.pi / 180, "\(film) from \(window.from) to \(window.to)")
            }
        }
    }

    @Test("His faces through each film, in order (spec §2.6)")
    func faces() {
        let expected: [VanFilm: [PipFace]] = [
            // His own face, eyes open, as he takes his basket or sets it down: he looks at what he reaches for (§9).
            .start: [.asDrawn, .happy, .asDrawn, .cheeky, .focused, .content, .asDrawn],
            .end: [.asDrawn, .happy, .focused, .happy, .asDrawn, .content, .asDrawn],
            .endEarly: [.asDrawn, .surprised, .oops, .asDrawn, .content, .asDrawn],
        ]
        for film in films {
            let mixes = Self.sampled[film]!.compactMap { drawn($0.frame)?.pose.body.face }
            #expect(PipMapleChecks.faces(mixes) == expected[film]!, "\(film)")
        }
    }

    @Test("The start film hands Pip to the session's maple, and the end film takes him from it, without a jump")
    func sessionHandOvers() throws {
        let last = try #require(VanFilm.start.frame(at: VanFilm.start.seconds - 1.0 / 120, k: k).tree)
        #expect(!last.settled)
        #expect(PipMapleChecks.jumps(last.body, PipBasket.body(at: PipBasket.handOver)).isEmpty)
        #expect(abs(last.squash - PipBasket.breath(at: PipBasket.handOver)) < 0.01)
        let first = try #require(VanFilm.end.frame(at: 1.0 / 120, k: k).tree)
        #expect(!first.settled)
        #expect(PipMapleChecks.jumps(PipBasket.body(at: 0), first.body).isEmpty)
        #expect(abs(first.squash - PipBasket.breath(at: 0)) < 0.01)
    }

    /// Moments of the catch clock an end film can begin at: all through two catches, mid-look, mid-catch and smiling ones
    /// among them.
    private static let cuts = stride(from: 6.0, to: 18, by: 0.45).map { $0 }

    @Test("Both end films take him from the session wherever it has him, mid-look, mid-catch or smiling, his face too: nothing jumps, kinks or steps",
          arguments: [VanFilm.end, .endEarly])
    func sessionJoins(film: VanFilm) throws {
        var faces: Set<PipFace> = []
        for cut in Self.cuts {
            let join = VanFilmJoin(maple: cut)
            // The first frame is the session's Pip exactly, but that a blink he is in can end there: his eyes must be open
            // for the surprise that comes next.
            let was = session(cut)
            var first = try #require(drawn(film.frame(at: 0, k: k, joining: join))).pose
            faces.insert(first.body.face.main)
            if PipMotionChecks.opens(was.body.face, first.body.face) { first.body.face = was.body.face }
            #expect(first == was, "\(film) from \(cut)")
            // From just before the cut until he is well into the film's own moves.
            let shown = { (time: Double) -> PipScene in
                guard time < 0 else { return snapScene(film, at: time, joining: join) }
                var scene = PipScene(pose: session(cut + time))
                scene.handingOver = 1
                return scene
            }
            PipNoSnaps.check("\(film) from \(cut)", from: -3.0 / 120, through: 0.6, shown)
            for step in -2 ..< 60 {
                let (was, now) = (shown(Double(step) / 120).pose.body.face, shown(Double(step + 1) / 120).pose.body.face)
                let changes = PipMotionChecks.closes(was, now) || PipMotionChecks.opens(was, now) || PipMotionChecks.faceStep(was, now) <= 0.2
                #expect(changes, "\(film) from \(cut): his face jumps at \(Double(step) / 120)")
            }
        }
        #expect(faces.contains(.happy) && faces.contains(.asDrawn))
    }

    @Test("From a dimmed session, where he is still, the end films take him as drawn", arguments: [VanFilm.end, .endEarly])
    func stillJoins(film: VanFilm) throws {
        let join = VanFilmJoin(maple: nil)
        let first = film.frame(at: 0, k: k, joining: join)
        #expect(first.tree?.catchClock == nil)
        #expect(try #require(drawn(first)).pose == .rest)
        // A session ended while its start film still played: from the beginning of its catches.
        #expect(VanFilmJoin(maple: -3) == VanFilmJoin(maple: 0))
        PipNoSnaps.check("\(film) from still", from: 0, through: 0.6) { snapScene(film, at: $0, joining: join) }
    }

    @Test("In each film his face changes only by dissolving, or inside a blink that opens again")
    func facesDissolve() {
        for film in films {
            let shown = Self.sampled[film]!.map { (time: $0.time, pip: drawn($0.frame)) }
            for (a, b) in zip(shown, shown.dropFirst()) {
                guard let was = a.pip, let now = b.pip, was.scene == now.scene else { continue }
                let (from, to) = (was.pose.body.face, now.pose.body.face)
                let changes = PipMotionChecks.closes(from, to) || PipMotionChecks.opens(from, to) || PipMotionChecks.faceStep(from, to) <= 0.2
                #expect(changes, "\(film): his face jumps at \(b.time)")
            }
        }
    }

    @Test("After the fall the maple's Pip takes over where he stands, mid head shake, without a jump")
    func fallHandOver() throws {
        let tree = try #require(VanFilm.endEarly.frame(at: 2.5, k: k).tree)
        #expect(abs(tree.x - VanFilm.landed.x) < 1e-9 && abs(tree.y - VanFilm.landed.y) < 1e-9)
        let fallen = PipFall.pose(at: 2.5 - 1.0 / 120)
        #expect(PipMapleChecks.jumps(fallen.body, tree.body, shaking: true).isEmpty)
        #expect(abs(tree.body.head - PipFall.pose(at: 2.5).body.head) < 1e-9)
        #expect(abs(tree.squash - fallen.squash) < 0.04)
    }

    @Test("He never tips over in the films: a maple pose has his body, and no lean")
    func noLean() {
        let labels = Mirror(reflecting: TreePipPose.atFork).children.compactMap(\.label)
        #expect(!labels.contains("lean") && labels.contains("body"))
        #expect(TreePipPose.atFork.body == .rest)
    }

    // MARK: Paws, reaches and the ground (15 Dec 2026)

    /// The film's home frames at 120 a second, with their times.
    private func home(_ film: VanFilm) -> [(time: Double, scene: PipScene)] {
        stride(from: 0.0, to: film.seconds, by: 1.0 / 120).compactMap { time in
            film.frame(at: time, k: k).home.map { (time, $0) }
        }
    }

    private func carries(_ scene: PipScene) -> Bool {
        if case .carried = scene.basket { return true }
        return false
    }

    @Test("At the bench the basket changes hands where it stands: he bends, his paw comes out, and it does not jump",
          arguments: [VanFilm.start, VanFilm.end, VanFilm.endEarly])
    func benchHandOver(film: VanFilm) throws {
        let frames = home(film)
        let waiting = (x: PipHome.benchBasketX, y: PipHome.benchBasketY)
        var changes = 0
        for (before, after) in zip(frames, frames.dropFirst()) where carries(before.scene) != carries(after.scene) {
            // Only at the bench (the end film's basket comes in carried and leaves carried).
            guard before.scene.basket == .bench || after.scene.basket == .bench else { continue }
            changes += 1
            let held = carries(before.scene) ? before.scene : after.scene
            guard case let .carried(_, tip) = held.basket else { continue }
            let foot = PipBasketHold.foot(held.pose, tip: tip)
            // Within the paw tolerance for anything handed over: 6 picture px.
            #expect(hypot(foot.x - waiting.x, foot.y - waiting.y) <= 6, "\(film) at \(after.time)")
            // Its handle too, not only its foot: it leans the way it does in his paw, and his paw is at its top.
            let grip = PipBasketHold.hold(held.pose)
            let handle = PipBasketHold.waiting(facesLeft: true)
            #expect(hypot(grip.x - handle.x, grip.y - handle.y) <= 6, "\(film) at \(after.time)")
            // He is bent to it, standing on the bench, facing it.
            #expect(held.pose.body.chest > 2 * degree && held.pose.facesLeft && held.pose.lift < 0.5, "\(film) at \(after.time)")
            #expect(HomeGround.surface(x: held.pose.x, y: held.pose.y, slack: 10) == .perch(.bench), "\(film) at \(after.time)")
            // His far paw is already out, or still out: no arm appearing or vanishing in one frame.
            #expect(abs(before.scene.handOut - after.scene.handOut) < 0.1, "\(film) at \(after.time)")
        }
        #expect(changes == 1)
        // Nowhere in the film does his far arm appear or vanish in one frame. (Leaving his spot it fades over about
        // five frames, as it always has.)
        for (a, b) in zip(frames, frames.dropFirst()) {
            #expect(abs(a.scene.handOut - b.scene.handOut) < 0.5, "\(film) at \(b.time)")
        }
    }

    @Test("Tipping his basket into the big one, it is in front of him, over the big basket, and the leaves leave its mouth")
    func tipInFront() throws {
        let frames = home(.end)
        // While leaves are leaving it (the last sets off at 5.63 s; he lowers it from 5.8 s).
        let pouring = frames.filter { !leaves($0.scene).isEmpty && $0.time <= 5.8 }
        #expect(!pouring.isEmpty)
        for frame in pouring {
            #expect(frame.scene.basketInFront, "at \(frame.time)")
            #expect(HomeGround.onLawn(x: frame.scene.pose.x, y: frame.scene.pose.y), "at \(frame.time)")
        }
        // Each leaf starts at the middle of his basket's mouth, as his paw has it then.
        var seen: Set<Int> = []
        for (index, frame) in frames.enumerated().dropFirst() {
            let before = leaves(frames[index - 1].scene).count
            let now = leaves(frame.scene)
            guard now.count > before, let leaf = now.last, case let .carried(_, tip) = frame.scene.basket else { continue }
            let mouth = VanFilm.tipMouth(frame.scene.pose, tip: tip)
            #expect(hypot(leaf.x - mouth.x, leaf.y - mouth.y) <= 12, "at \(frame.time)")
            // And that mouth is over the big basket's opening, above its front rim (y 1747).
            #expect(abs(mouth.x - 318) <= 60 && mouth.y >= 1650 && mouth.y <= 1747, "at \(frame.time): \(mouth)")
            seen.insert(index)
        }
        #expect(seen.count >= PipBasket.heapSlots - 1)
        // Swinging from his paw as he runs, it stays behind him as before.
        #expect(frames.filter { $0.time > 6.2 && carries($0.scene) }.allSatisfy { !$0.scene.basketInFront })
    }

    @Test("The basket comes in front of him, and goes behind him again, only while it hangs straight: tipped, a quarter of it would swap places in one frame",
          arguments: [VanFilm.start, .end, .endEarly])
    func changesLayerStraight(film: VanFilm) {
        let frames = home(film)
        var changes = 0
        for (a, b) in zip(frames, frames.dropFirst()) where a.scene.basketInFront != b.scene.basketInFront {
            changes += 1
            for frame in [a, b] {
                guard case let .carried(_, tip) = frame.scene.basket else { Issue.record("\(film) at \(frame.time): not in his paw"); continue }
                #expect(abs(tip) <= 0.02, "\(film) at \(frame.time): tipped \(tip)")
            }
        }
        #expect(changes == (film == .end ? 2 : 0))
    }

    /// How far the basket turns from one frame to the next at the quickest of its swing as he runs: 0.15 rad either way,
    /// 2.4 times a second, seen 120 times a second, in degrees.
    private static let quickestSwing = 0.15 * 2 * Double.pi * 2.4 / 120 * 180 / Double.pi

    @Test("The basket's angle never snaps, in his paw or out of it: no frame is out of line with the ones either side of it")
    func basketNeverSnaps() {
        for film in films {
            for shift in [0, 0.5 / 120] {
                let all = shift == 0 ? Self.sampled[film]! : stride(from: shift, to: film.seconds, by: 1.0 / 120).map { ($0, film.frame(at: $0, k: k)) }
                // In his paw at home; and in the maple, out of it or on its way back in.
                let carried = all.map { item -> (time: Double, turn: Double)? in
                    guard case let .carried(_, tip)? = item.frame.home?.basket else { return nil }
                    return (item.time, tip / degree)
                }
                let pail = all.map { item in item.frame.pail.map { (time: item.time, turn: $0.turn / degree) } }
                // In his paw, half of what the swing turns in its quickest frame. Falling it is flung and thuds down: all of it.
                for (what, turns, limit) in [("in his paw", carried, Self.quickestSwing / 2), ("fallen", pail, Self.quickestSwing)] {
                    for k in turns.indices.dropFirst().dropLast() {
                        guard let a = turns[k - 1], let b = turns[k], let c = turns[k + 1] else { continue }
                        let kink = abs(b.turn - (a.turn + c.turn) / 2)
                        #expect(kink <= limit, "\(film), \(what), at \(b.time): \(kink)° against \(limit)°")
                    }
                }
            }
        }
    }

    @Test("He looks at what he reaches for: his eyes are open, and on the basket, from before his paw comes out until he has it, and as he lets it go")
    func looksAtHisBasket() {
        /// Where the basket is from his eyes, in his own picture (he faces right), and where he looks.
        func check(_ body: PipBody, eyes: (x: Double, y: Double), basket: (x: Double, y: Double), left: Bool, _ what: String) {
            let to = ((basket.x - eyes.x) * (left ? -1 : 1), basket.y - eyes.y)
            let looking = hypot(body.gaze.x, body.gaze.y)
            let along = (to.0 * body.gaze.x + to.1 * body.gaze.y) / max(1e-9, hypot(to.0, to.1) * looking)
            #expect(looking >= 0.4 && along >= 0.8, "\(what): looks (\(body.gaze.x), \(body.gaze.y)) for (\(to.0), \(to.1))")
            open(body, what)
        }
        func open(_ body: PipBody, _ what: String) {
            let seen = !PipMotionChecks.drawn(body.face).keys.contains { !$0.eyesOpen }
            #expect(seen, "\(what): his eyes are shut, \(body.face)")
        }
        let eyes = PipBendPoint(530, 309)
        // When his paw moves or the basket changes hands doesn't depend on the clocks: found once, with a frame either side.
        let busy = films.reduce(into: [VanFilm: Set<Int>]()) { found, film in
            let all = Self.sampled[film]!
            for index in all.indices.dropFirst() {
                let (a, b) = (all[index - 1].frame, all[index].frame)
                let atHome = a.home.map(carries) != b.home.map(carries) || a.home?.handOut != b.home?.handOut
                let inMaple = a.treeHeap != b.treeHeap || a.treeHandOut != b.treeHandOut || (a.pail == nil) != (b.pail == nil)
                let flung = all[index - 1].time < PipFall.letGo && all[index].time >= PipFall.letGo
                if atHome || inMaple || flung { found[film, default: []].formUnion([index - 2, index - 1, index, index + 1]) }
            }
        }
        // On any clock: his blinks and the session's come from it.
        let blink = PipBlink.starts(around: 787_000_000)[1]
        for clock in [0.0, 1.3, 2.7, 4.1, 5.5, 6.9, 8.3, 9.7, -1, -2] {
            for film in films {
                var join = VanFilmJoin(maple: clock, home: clock == 0 ? nil : 787_000_000 + clock)
                // And clocks that would have him blink just as his paw comes out for the fallen basket, or goes back from
                // the one he has set down on the bench.
                if clock == -1 { join.maple = PipBlink.starts(around: 7)[1] - 3.27 }
                if clock == -2 { join.home = blink - (film.seconds - 0.7) }
                let all = busy[film]!.sorted().map { Double($0) / 120 }.filter { $0 >= 0 && $0 < film.seconds }
                    .map { (time: $0, frame: film.frame(at: $0, k: k, joining: join)) }
                var (reaches, hands) = (0, 0)
                for (a, b) in zip(all, all.dropFirst()) where b.time - a.time < 1.5 / 120 {
                    let what = "\(film) from \(clock) at \(b.time)"
                    if let was = a.frame.home, let now = b.frame.home {
                        let given = carries(was) != carries(now)
                        guard given || abs(was.handOut - now.handOut) > 1e-9 else { continue }
                        // Away from the bench it is the ladle he lets go of or takes hold of again: his eyes are open. (On his
                        // own clock a passing face of home's can shut them.)
                        guard now.pose.facesLeft else { if clock == 0 { open(was.pose.body, what) }; continue }
                        if given { hands += 1 } else { reaches += 1 }
                        let hold = PipBasketHold.waiting(facesLeft: true)
                        // From before his paw moves: the frame a change starts from.
                        let his = given ? now.pose : was.pose
                        check(his.body, eyes: his.place(eyes, limb: .none), basket: (hold.x - 12, hold.y + 65), left: his.facesLeft, what)
                    } else if let was = a.frame.treeHandOut, let now = b.frame.treeHandOut {
                        let given = (a.frame.treeHeap == nil) != (b.frame.treeHeap == nil) || (a.time < PipFall.letGo && b.time >= PipFall.letGo)
                        guard given || abs(was - now) > 1e-9 else { continue }
                        if let tree = given ? b.frame.tree : a.frame.tree {
                            if given { hands += 1 } else { reaches += 1 }
                            let pail = b.frame.pail ?? VanFilm.earlyPailInPaw
                            check(
                                tree.body, eyes: (tree.x + 0.61 * 30, tree.y - 0.61 * 381),
                                basket: (440 + PipFall.pailX + pail.x, 668 + PipFall.pailY + pail.y), left: tree.facesLeft, what
                            )
                        } else if let fall = b.frame.fall, let pail = b.frame.pail {
                            // His paw comes in empty as he lands, reaching for nothing.
                            guard given else { if let before = a.frame.fall { open(before.body, what) }; continue }
                            hands += 1
                            check(
                                fall.body, eyes: (fall.x + 0.61 * 30, fall.y - 0.61 * 381), basket: (PipFall.pailX + pail.x, PipFall.pailY + pail.y),
                                left: false, what
                            )
                        }
                    }
                }
                #expect(hands == (film == .endEarly ? 3 : 1) && reaches > 5, "\(film): \(hands) hand-overs, \(reaches) frames of reaching")
            }
        }
    }

    @Test("Each face in a film shows for at least 0.35 s, or not at all (spec §9)")
    func facesLastLongEnough() {
        for film in films {
            // Half a second past its end too: what follows it goes on with its last face.
            var runs: [(face: PipFace, from: Double, to: Double)] = []
            let after = stride(from: film.seconds, through: film.seconds + 0.5, by: 1.0 / 120).map { (time: $0, frame: film.frame(at: $0, k: k)) }
            for (time, frame) in Self.sampled[film]! + after {
                guard let face = drawn(frame)?.pose.body.face.main else { continue }
                // A blink, or the blink his eyes change inside, is part of the face it shuts.
                if let last = runs.last, last.face == face || last.face.blinking == face {
                    runs[runs.count - 1].to = time
                } else if let last = runs.last, last.face.blinking == last.face, face.blinking == last.face, last.to - last.from < 0.2 {
                    runs[runs.count - 1] = (face, last.from, time)
                } else {
                    runs.append((face, time, time))
                }
            }
            for run in runs.dropFirst() {
                #expect(run.to - run.from >= 0.35 - 1.5 / 120, "\(film): \(run.face) for \(run.to - run.from) s from \(run.from)")
            }
            // He starts with the face of whatever showed before the film.
            #expect(runs.first?.face == .asDrawn)
        }
    }

    @Test("None of home's falling leaves drifts over his face or his basket in the films: over the tip there was one all the way through")
    func leavesKeepClear() {
        let widths = [132.0, 112, 90]
        for film in films {
            for time in stride(from: 0.0, to: film.seconds, by: 0.1) {
                // While he is in the picture: the camera leaves him as he runs off.
                let frame = film.frame(at: time, k: k)
                guard let scene = frame.home, visible(frame) else { continue }
                let head = scene.pose.headTop
                var tip = 0.0
                if case let .carried(_, tipped) = scene.basket { tip = tipped }
                let basket = PipBasketHold.point(scene.pose, tip: tip, x: 24, y: 80)
                for leaf in VanAmbience.leaves(at: time + VanFilm.homeMovesFrom) where leaf.opacity > 0.05 {
                    let half = widths[leaf.colour] * leaf.size / 2
                    let clear = hypot(leaf.x - head.x, leaf.y - head.y - 45) >= 70 + half && hypot(leaf.x - basket.x, leaf.y - basket.y) >= 60 + half
                    #expect(clear, "\(film) at \(time)")
                }
            }
        }
    }

    @Test("In the films his feet are on the lawn, the van's floor or the bench whenever they are down",
          arguments: [VanFilm.start, VanFilm.end, VanFilm.endEarly])
    func filmsOnGround(film: VanFilm) {
        // (Off the picture's left edge, where he comes in, there is no lawn to check.)
        for frame in home(film) where frame.scene.pose.lift < 0.5 && frame.scene.pose.x >= HomeGround.lawnLeft {
            let pose = frame.scene.pose
            #expect(HomeGround.surface(x: pose.x, y: pose.y, slack: 10) != nil, "\(film) at \(frame.time): (\(pose.x), \(pose.y))")
        }
    }

    @Test("In the maple he climbs the middle of the trunk")
    func filmTrunk() {
        // The bark in the maple scene's picture is x 247 to 472 from y 978 to y 1450: its middle is x 360.
        #expect(VanFilm.trunk.map(\.y) == [1598, 1288, 978, 668])
        #expect(abs(VanFilm.trunk[1].x - 360) <= 12 && abs(VanFilm.trunk[2].x - 360) <= 12)
        #expect(VanFilm.trunk[3] == HomePoint(440, 668))
        for film in [VanFilm.start, VanFilm.end] {
            for time in stride(from: 0.0, to: film.seconds, by: 1.0 / 60) {
                guard let tree = film.frame(at: time, k: k).tree, tree.y >= 978, tree.y <= 1450 else { continue }
                #expect(tree.x >= 247 + 75 && tree.x <= 472 - 75, "\(film) at \(time): x \(tree.x)")
            }
        }
    }

    @Test("The start film hands him to the session between catches: no leaf on its way, the basket still, not smiling at nothing")
    func handOverBetweenCatches() throws {
        for clock in stride(from: PipBasket.handOver - 0.4, through: PipBasket.handOver + 1.0, by: 0.05) {
            let now = PipBasket.catching(at: clock)
            #expect(now.leaf == nil && now.dip == 0, "at \(clock)")
            #expect(PipBasket.body(at: clock).face.main != .happy, "at \(clock)")
        }
        // The film's last moments are that stretch of the clock.
        let last = try #require(VanFilm.start.frame(at: VanFilm.start.seconds - 1.0 / 120, k: k).tree)
        #expect(PipMapleChecks.jumps(last.body, PipBasket.body(at: PipBasket.handOver)).isEmpty)
    }

    @Test("After an early end he bends to the fallen basket, his paw comes out, and it rights itself into his paw")
    func earlyPickUp() throws {
        let film = VanFilm.endEarly
        // Lying where it fell until he bends to it.
        #expect(film.frame(at: 3.0, k: k).pail == PipFall.pail(at: PipFall.seconds))
        #expect(film.frame(at: 3.0, k: k).treeHeap == nil)
        // In his paw from 3.5 s, empty.
        #expect(film.frame(at: 3.5, k: k).pail == nil && film.frame(at: 3.5, k: k).treeHeap == 0)
        // Just before, it is upright again and where it will hang.
        let before = try #require(film.frame(at: 3.5 - 1.0 / 120, k: k).pail)
        let inPaw = VanFilm.earlyPailInPaw
        #expect(hypot(before.x - inPaw.x, before.y - inPaw.y) <= 4)
        #expect(cos(before.turn) > 0.99)
        // It never jumps on the way.
        let poses = stride(from: 3.2, to: 3.5, by: 1.0 / 120).compactMap { film.frame(at: $0, k: k).pail }
        #expect(zip(poses, poses.dropFirst()).allSatisfy { hypot($1.x - $0.x, $1.y - $0.y) < 8 && abs($1.turn - $0.turn) < 0.2 })
        // His far paw comes out over the bend, not in one frame.
        let out = stride(from: 2.5, to: 5.1, by: 1.0 / 120).map { film.frame(at: $0, k: k).treeHandOut ?? -1 }
        #expect(out.first == 0 && out.last == 1 && out.allSatisfy { $0 >= 0 })
        #expect(zip(out, out.dropFirst()).allSatisfy { $1 >= $0 && $1 - $0 < 0.1 })
        #expect(film.frame(at: 3.5, k: k).treeHandOut == 1)
    }

    /// The leaves showing in a home frame.
    private func leaves(_ scene: PipScene) -> [PipProp] {
        scene.props.filter { prop in
            if case .leaf = prop.kind { return prop.opacity > 0.01 }
            return false
        }
    }

    @Test("Picked up, the fallen basket is where his figure draws it in his paw: it doesn't hop as it changes hands")
    func pickUpMeetsTheFigure() throws {
        let tree = try #require(VanFilm.endEarly.frame(at: 3.5, k: k).tree)
        // His figure, worked out from its own numbers: the basket hangs from his grip (636, 430) in his close-up, its
        // middle at (684, 611), and all of him squashes about his feet at (500, 690), at 0.61 of the close-up.
        let grip = PipBend(body: tree.body, limb: .farArm).forward(PipBendPoint(636, 430))
        let middle = (x: 684 + grip.x - 636, y: 611 + grip.y - 430)
        let wider = 1 + (1 - tree.squash) * 0.5
        let drawn = HomePoint(tree.x + 0.61 * (middle.x - 500) * wider, tree.y + 0.61 * (middle.y - 690) * tree.squash)
        // The pail's middle from the fork, where his feet are at (440, 668): its picture's place, and its move from there.
        let pail = VanFilm.earlyPailInPaw
        let hung = HomePoint(440 + 0.61 * (684 - 500), 668 + 0.61 * (611 - 690))
        let picked = HomePoint(hung.x + pail.x, hung.y + pail.y)
        #expect(hypot(picked.x - drawn.x, picked.y - drawn.y) < 0.5, "\(picked) against \(drawn)")
        #expect(abs(pail.squash - tree.squash) < 1e-9)
        // It squashes with him no faster than he bends.
        let pails = stride(from: 3.2, to: 3.5, by: 1.0 / 120).compactMap { VanFilm.endEarly.frame(at: $0, k: k).pail }
        #expect(pails.first?.squash == 1 && zip(pails, pails.dropFirst()).allSatisfy { abs($1.squash - $0.squash) < 0.02 })
    }

    // MARK: The joins with home

    /// Moments of home's clock (reference-date seconds) for a film to begin or end at (`edge`, from its own start): any
    /// ones, mid-look and breathing, and ones where one of his passing faces is coming or going at that moment.
    private static func homeClocks(edge: Double, evening: Bool) -> [Double] {
        let base = 787_000_000.0
        let changes = Set([0.0, 40, 80].flatMap { PipIdle.faceChanges(around: base + $0, evening: evening) }).sorted().prefix(4)
        return (0 ..< 5).map { base + 7.31 * Double($0) - edge } + changes.flatMap { change in [-0.25, 0.02, 0.2].map { change - edge + $0 } }
    }

    @Test("The start film takes him from home as he idles there, and the end films leave him as he will idle: nothing jumps, kinks or steps, by day and in the evening",
          arguments: [VanFilm.start, .end, .endEarly], [false, true])
    func homeJoins(film: VanFilm, evening: Bool) throws {
        let edge = film == .start ? 0 : film.seconds
        for clock in Self.homeClocks(edge: edge, evening: evening) {
            let join = VanFilmJoin(home: clock, evening: evening)
            #expect(film.frame(at: edge, k: k, joining: join).home?.pose == PipIdle.blinkingPose(at: clock + edge, evening: evening), "\(film) from \(clock)")
            // A moment of home's own idling, and the film's first or last second.
            func shown(_ time: Double) -> PipScene {
                if time < 0 || time > film.seconds { return PipScene(pose: PipIdle.blinkingPose(at: clock + time, evening: evening)) }
                return film.frame(at: time, k: k, joining: join).home ?? .rest
            }
            let (from, to) = film == .start ? (-3.0 / 120, 0.9) : (film.seconds - 0.5, film.seconds + 3.0 / 120)
            PipNoSnaps.check("\(film) from \(clock)", from: from, through: to, shown)
            for step in 0 ..< Int((to - from) * 120) {
                let time = from + Double(step) / 120
                let (was, now) = (shown(time).pose.body.face, shown(time + 1.0 / 120).pose.body.face)
                let changes = PipMotionChecks.closes(was, now) || PipMotionChecks.opens(was, now) || PipMotionChecks.faceStep(was, now) <= 0.2
                #expect(changes, "\(film) from \(clock): his face jumps at \(time)")
            }
        }
    }
}
