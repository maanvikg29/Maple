import Foundation
import Testing
@testable import MapleCore

@Suite("Pip's films: carrying his basket to the maple as a session starts, and home again as it ends")
struct VanFilmTests {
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
        #expect(all.contains { $0.frame.pailOnGround })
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
}
