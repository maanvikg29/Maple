import Foundation

/// A camera on home's picture and the maple's scene, which share their pixels: the maple scene's canvas is the home
/// picture's own pixels from (0, 0) at 1:1 (spec `2026-11-29-pip-films-design.md` §3). Its centre is in those pixels,
/// and its zoom is beside home's fit (1 shows the whole home canvas). Pure.
public struct VanCamera: Sendable, Equatable {
    public var x: Double
    public var y: Double
    public var zoom: Double

    public init(x: Double, y: Double, zoom: Double) {
        self.x = x
        self.y = y
        self.zoom = zoom
    }

    /// Home as it always looks.
    public static let home = VanCamera(x: 928, y: 2018, zoom: 1)
    /// The session's maple scene as it always looks: `k` is that scene's fit scale over home's (1.55 on an iPhone 17).
    public static func tree(k: Double) -> VanCamera {
        VanCamera(x: 600, y: 1300, zoom: k.isFinite && k > 0 ? k : 1)
    }

    /// Close in on the maple's canopy and trunk, where the two scenes are the same pixels: Pip is out of it. Its top is
    /// just inside the picture's, so the canopy runs on off the screen and never ends in bare sky (the owner, 29 Nov
    /// 2026: "when it zooms in the tree ends ... make it full beyond").
    public static let canopy = VanCamera(x: 600, y: 800, zoom: 2.6)

    /// Part of the way from `a` to `b`: the centre moves straight, the zoom evenly in ratio, so it never seems to lurch.
    public static func mix(_ a: VanCamera, _ b: VanCamera, _ u: Double) -> VanCamera {
        let v = u.isFinite ? min(1, max(0, u)) : 0
        if v == 0 { return a }
        if v == 1 { return b }
        let zoom = a.zoom > 0 && b.zoom > 0 ? a.zoom * pow(b.zoom / a.zoom, v) : a.zoom + (b.zoom - a.zoom) * v
        return VanCamera(x: a.x + (b.x - a.x) * v, y: a.y + (b.y - a.y) * v, zoom: zoom)
    }
}

/// Pip in the maple's scene during a film, in that scene's pixels: his feet, which way he faces, and how he leans and
/// squashes about his feet. `settled` is exactly the session screen's Pip (`VanTreePipCollecting`).
public struct TreePipPose: Sendable, Equatable {
    public var x: Double
    public var y: Double
    public var facesLeft = false
    /// Turned about his feet, in radians, clockwise.
    public var lean = 0.0
    /// His height beside his own: below 1 he squashes, above it he stretches.
    public var squash = 1.0
    public var feet = PipFeet.Pair.still
    public var settled = false

    public init(x: Double, y: Double) {
        self.x = x
        self.y = y
    }

    /// In the fork with his basket, as the session screen has him.
    public static let atFork: TreePipPose = {
        var pose = TreePipPose(x: 440, y: 668)
        pose.settled = true
        return pose
    }()
}

/// One frame of a film.
public struct VanFilmFrame: Sendable, Equatable {
    public var camera: VanCamera
    /// 0 is home's picture, 1 the maple scene; between, home is drawn over the maple at `1 − dissolve`.
    public var dissolve: Double
    /// Pip at home, or nil while he's away from it.
    public var home: PipScene?
    /// His small basket waiting on the bench (when he is away, or while he doesn't have it).
    public var basketOnBench: Bool
    /// Pip in the maple scene, or nil while he isn't in it (or is tumbling, below).
    public var tree: TreePipPose?
    /// Leaves heaped in the basket in his paw in the maple scene; nil when his paw is empty.
    public var treeHeap: Int?
    /// A session ended early: how far through `PipFall` its basket, spilt leaves and dust are.
    public var tumble: Double?
    /// Pip himself is as `PipFall` has him at `tumble`.
    public var tumbling: Bool
    /// The basket out of his paw, as `PipFall` has it at `tumble`.
    public var pailOnGround: Bool
    /// The leaf counter, from the leaves before the session (0) to the total (1).
    public var counter: Double
    /// The session screen's words.
    public var words: Double
}

/// Pip's films as a session starts and ends (the owner, 29 Nov 2026: "pip carrying the basket to the tree and climbing
/// when session started and when session ends pip carrying the basket back to the van", all cinematic). Each is a pure
/// function of time, from the screen before it to the screen after it (spec §2.2 to §2.4).
public enum VanFilm: Sendable, Equatable {
    /// From the bench to the fork: he takes his basket, runs off left, and climbs the maple.
    case start
    /// A finished session: down the maple, home, the leaves tipped into the big basket, and the basket back on the
    /// bench.
    case end
    /// A session ended early: the tumble, the empty basket picked up, and the walk home. No leaves.
    case endEarly

    public var seconds: Double {
        switch self {
        case .start: 9.0
        case .end: 9.9
        case .endEarly: Self.earlyHome.end
        }
    }

    public func frame(at time: Double, k: Double) -> VanFilmFrame {
        let t = time.isNaN ? 0 : min(seconds, max(0, time))
        switch self {
        case .start: return Self.start(t, k: k)
        case .end: return Self.end(t, k: k)
        case .endEarly: return Self.early(t, k: k)
        }
    }

    // MARK: The start

    /// The trunk in the maple scene: its foot among the roots, two places he stops on the way up, the fork.
    static let trunk = [HomePoint(560, 1598), HomePoint(480, 1288), HomePoint(470, 978), HomePoint(440, 668)]
    /// Where he comes into the maple scene and goes out of it, on its grass.
    static let sceneEdge = HomePoint(1330, 1598)
    static let sceneExit = HomePoint(1260, 1598)
    /// Off the left edge of home's grass, where he comes back in.
    static let homeEdge = HomePoint(-90, 1760)

    private static let stand = HomePoint(PipHome.standX, PipHome.standY)
    private static let bench = HomePoint(PipHome.benchX, PipHome.benchY)

    private static func start(_ t: Double, k: Double) -> VanFilmFrame {
        var frame = VanFilmFrame(
            camera: .home, dissolve: 0, home: nil, basketOnBench: t < 1.2, tree: nil, treeHeap: nil, tumble: nil, tumbling: false,
            pailOnGround: false, counter: 0, words: 0
        )
        // The camera: follows him a little, rises to the canopy, holds through the dissolve, eases back to the maple.
        if t < 2.2 {
            frame.camera = .home
        } else if t < 4.4 {
            frame.camera = VanCamera.mix(.home, .canopy, ease(part(t, 2.2, 4.4)))
        } else if t < 5.1 {
            frame.camera = .canopy
        } else {
            frame.camera = VanCamera.mix(.canopy, .tree(k: k), ease(part(t, 5.1, 6.6)))
        }
        frame.dissolve = ease(part(t, 4.4, 5.1))
        frame.words = ease(part(t, 8.2, 9.0))
        if t < 4.4 {
            frame.home = startAtHome(t)
        } else if t >= 5.1 {
            frame.tree = startInMaple(t)
            frame.treeHeap = t >= 8.2 ? PipBasket.heap(fraction: 0) : 0
        }
        if t >= 9.0 {
            frame.tree = .atFork
        }
        return frame
    }

    private static let startRun: [PipLeg] = {
        var facing = true
        let path = [HomeGround.doormat] + HomeGround.frontPath.filter { $0.x > 480 && $0.x < HomeGround.doormat.x }.reversed()
            + [HomePoint(480, 2050)]
        let length = zip(path, path.dropFirst()).reduce(0) { $0 + hypot($1.1.x - $1.0.x, $1.1.y - $1.0.y) }
        return PipLeg.along(path, pace: length / 2.2, stride: 110, kind: .run, facing: &facing)
    }()

    private static func startAtHome(_ t: Double) -> PipScene {
        if t < 0.5 { return .rest }
        if t < 1.0 {
            let pose = PipLeg(.hop(from: stand, to: bench, height: 50), seconds: 0.5, facesLeft: false).pose(at: t - 0.5)
            return PipScene(pose: pose)
        }
        if t < 1.6 {
            // On the bench he turns to the basket at its left end, crouches, takes it up, and gives a little bounce.
            var pose = PipHomePose(x: bench.x, y: bench.y)
            pose.facesLeft = true
            squash(&pose, part(t, 1.0, 1.3), by: 0.12)
            pose.lift = 10 * arc(part(t, 1.35, 1.6))
            return PipScene(pose: pose, basket: t < 1.2 ? .bench : .carried(heap: 0, tip: 0.12 * sin(.pi * part(t, 1.2, 1.6))))
        }
        if t < 2.2 {
            let pose = PipLeg(.hop(from: bench, to: HomeGround.doormat, height: 40), seconds: 0.6, facesLeft: true).pose(at: t - 1.6)
            return PipScene(pose: pose, basket: .carried(heap: 0, tip: -0.1 * arc(part(t, 1.6, 2.2))))
        }
        let pose = along(startRun, at: t - 2.2)
        return PipScene(pose: pose, basket: .carried(heap: 0, tip: swing(t)))
    }

    private static func startInMaple(_ t: Double) -> TreePipPose {
        if t < 6.5 {
            // In from the right, along the grass to the trunk's foot.
            return run(from: sceneEdge, to: trunk[0], u: part(t, 5.1, 6.5), strides: 6, faster: true)
        }
        if t < 6.6 {
            var pose = TreePipPose(x: trunk[0].x, y: trunk[0].y)
            pose.facesLeft = true
            pose.squash = 1 - 0.1 * sin(.pi * part(t, 6.5, 6.6))
            return pose
        }
        if t < 8.2 {
            // Up in three bounds, leaning into the trunk, his feet scrabbling between them.
            let each = 1.6 / 3
            let index = min(2, Int((t - 6.6) / each))
            let within = t - 6.6 - Double(index) * each
            let from = trunk[index]
            let to = trunk[index + 1]
            var pose: TreePipPose
            if within < 0.32 {
                let u = within / 0.32
                let up = 1 - (1 - u) * (1 - u)
                pose = TreePipPose(x: from.x + (to.x - from.x) * up, y: from.y + (to.y - from.y) * up)
                pose.feet = PipFeet.tucked
                pose.squash = 1 + 0.06 * sin(.pi * u)
            } else {
                pose = TreePipPose(x: to.x, y: to.y)
                pose.feet = PipFeet.stepping(phase: (within - 0.32) / 0.12)
            }
            pose.facesLeft = true
            pose.lean = -0.2
            return pose
        }
        // At the fork he turns to face us, and settles with his basket.
        var pose = TreePipPose(x: 440, y: 668)
        pose.squash = 1 - 0.08 * sin(.pi * part(t, 8.2, 8.6))
        return pose
    }

    // MARK: The end

    private static func end(_ t: Double, k: Double) -> VanFilmFrame {
        var frame = VanFilmFrame(
            camera: .tree(k: k), dissolve: 1, home: nil, basketOnBench: false, tree: nil, treeHeap: nil, tumble: nil, tumbling: false,
            pailOnGround: false, counter: 0, words: 1 - ease(part(t, 0, 0.5))
        )
        frame.camera = homeward(t, k: k, leaves: 1.7, melts: 2.7)
        frame.dissolve = 1 - ease(part(t, 2.7, 3.4))
        if t < 2.7 {
            frame.tree = endInMaple(t)
            frame.treeHeap = PipBasket.heapSlots
            if t <= 0 { frame.tree = .atFork }
        } else if t >= 3.4 {
            frame.home = endAtHome(t)
            frame.basketOnBench = frame.home?.basket == .bench
        }
        frame.counter = counted(t)
        return frame
    }

    /// The camera home: the maple's framing, up to the canopy as he goes, the dissolve, and down to home's.
    private static func homeward(_ t: Double, k: Double, leaves: Double, melts: Double) -> VanCamera {
        if t < leaves { return .tree(k: k) }
        if t < melts { return VanCamera.mix(.tree(k: k), .canopy, ease(part(t, leaves, melts))) }
        if t < melts + 0.7 { return .canopy }
        return VanCamera.mix(.canopy, .home, ease(part(t, melts + 0.7, melts + 1.7)))
    }

    private static func endInMaple(_ t: Double) -> TreePipPose {
        if t < 0.5 {
            // He stands up.
            var pose = TreePipPose(x: 440, y: 668)
            pose.squash = 1 + 0.05 * sin(.pi * part(t, 0, 0.5))
            return pose
        }
        if t < 1.7 {
            // Down in three bounds.
            let index = min(2, Int((t - 0.5) / 0.4))
            let within = t - 0.5 - Double(index) * 0.4
            let from = trunk[3 - index]
            let to = trunk[2 - index]
            if within < 0.28 {
                let u = within / 0.28
                var pose = TreePipPose(x: from.x + (to.x - from.x) * u, y: from.y + (to.y - from.y) * u * u)
                pose.feet = PipFeet.tucked
                pose.squash = 1.05
                return pose
            }
            var pose = TreePipPose(x: to.x, y: to.y)
            pose.squash = 1 - 0.1 * sin(.pi * (within - 0.28) / 0.12)
            return pose
        }
        // Off to the right, out of the frame.
        return run(from: trunk[0], to: sceneExit, u: part(t, 1.7, 2.7), strides: 6, faster: true)
    }

    /// Beside the big leaf basket, left of it.
    private static let tipSpot = HomeGround.leapTo
    /// Where his paw holds the basket's handle, and the middle of its mouth from there, at home (from his feet, facing
    /// right): `PipSquare.grip` and the heap's middle, at home's size.
    private static let grip = (x: 73.0, y: -125.0)
    private static let mouth = (x: 24.0, y: 32.5)
    /// How far he tips it, clockwise: its mouth turns to pour forward over the big basket.
    private static let tipAngle = 1.6
    /// The big basket's mouth, where the leaves go in.
    private static let bigMouth = HomePoint(318, 1705)
    private static let leafFall = 0.4
    private static let leafGap = 0.09
    private static let tipStart = 5.0

    private static let endRun: [PipLeg] = {
        var facing = false
        let path = HomeGround.routeHome(from: tipSpot)
        let length = zip(path, path.dropFirst()).reduce(0) { $0 + hypot($1.1.x - $1.0.x, $1.1.y - $1.0.y) }
        return PipLeg.along(path, pace: length / 2.6, stride: 110, kind: .run, facing: &facing)
    }()

    private static func endAtHome(_ t: Double) -> PipScene {
        let full = PipBasket.heapSlots
        if t < 4.4 {
            // In from the left edge of the grass, to beside the big basket.
            return PipScene(pose: comingIn(t, from: 3.9, taking: 0.5), basket: .carried(heap: full, tip: t < 3.9 ? 0 : swing(t)))
        }
        if t < 6.0 {
            // Up on his toes, the basket tipped over the big one's mouth, the leaves tumbling in; and back down.
            var pose = PipHomePose(x: tipSpot.x, y: tipSpot.y)
            pose.lift = 30 * ease(part(t, 4.4, 4.6)) * (1 - ease(part(t, 5.8, 6.0)))
            let tip = tipAngle * ease(part(t, 4.5, tipStart)) * (1 - ease(part(t, 5.8, 6.0)))
            let started = (0 ..< full).filter { t >= tipStart + leafGap * Double($0) }.count
            return PipScene(pose: pose, props: tipping(t, lift: pose.lift), basket: .carried(heap: full - started, tip: tip))
        }
        return homeAlong(endRun, from: 6.0, t)
    }

    /// The rush home along the front of the grass, onto the bench, the basket put down, and up to his spot.
    private static func homeAlong(_ run: [PipLeg], from begins: Double, _ t: Double) -> PipScene {
        let running = run.reduce(0) { $0 + $1.seconds }
        let atDoor = begins + running
        if t < atDoor {
            return PipScene(pose: along(run, at: t - begins), basket: .carried(heap: 0, tip: swing(t)))
        }
        if t < atDoor + 0.4 {
            let pose = PipLeg(.hop(from: HomeGround.doormat, to: bench, height: 55), seconds: 0.4, facesLeft: false).pose(at: t - atDoor)
            return PipScene(pose: pose, basket: .carried(heap: 0, tip: 0))
        }
        if t < atDoor + 0.75 {
            // He turns to the bench's left end and sets the basket down.
            var pose = PipHomePose(x: bench.x, y: bench.y)
            pose.facesLeft = true
            squash(&pose, part(t, atDoor + 0.4, atDoor + 0.75), by: 0.1)
            return PipScene(pose: pose, basket: t < atDoor + 0.6 ? .carried(heap: 0, tip: 0) : .bench)
        }
        if t < atDoor + 1.15 {
            let pose = PipLeg(.hop(from: bench, to: stand, height: 50), seconds: 0.4, facesLeft: true).pose(at: t - atDoor - 0.75)
            return PipScene(pose: pose)
        }
        if t < atDoor + 1.3 {
            return PipScene(pose: PipLeg(.settle, seconds: 0.15, facesLeft: false).pose(at: t - atDoor - 1.15))
        }
        return .rest
    }

    /// The leaves going from his basket into the big one.
    private static func tipping(_ t: Double, lift: Double) -> [PipProp] {
        let c = cos(tipAngle)
        let s = sin(tipAngle)
        let from = HomePoint(
            tipSpot.x + grip.x + mouth.x * c - mouth.y * s, tipSpot.y - lift + grip.y + mouth.x * s + mouth.y * c
        )
        return (0 ..< PipBasket.heapSlots).compactMap { index in
            let u = (t - tipStart - leafGap * Double(index)) / leafFall
            guard u >= 0, u < 1 else { return nil }
            let side = Double(index % 3 - 1) * 26
            let x = from.x + (bigMouth.x + side - from.x) * u + 14 * sin(7 * u + Double(index))
            let y = from.y + (bigMouth.y - from.y) * u * u - 30 * sin(.pi * u)
            return PipProp(
                .leaf(index % 3), x: x, y: y, turn: Double(index) + 3 * u, size: 0.45, opacity: 1 - ease(part(u, 0.75, 1))
            )
        }
    }

    /// The counter: 0 until the first leaf is in, 1 once the last is.
    private static func counted(_ t: Double) -> Double {
        let full = PipBasket.heapSlots
        let landed = (0 ..< full).filter { t >= tipStart + leafGap * Double($0) + leafFall }.count
        return Double(landed) / Double(full)
    }

    // MARK: Ended early

    /// After an early end he walks home, unhurried (spec §2.4): in from the edge as the camera comes down, and along
    /// the front of the grass.
    private static let earlyHome = (start: 5.8, runs: 6.6, end: 6.6 + earlyRun.reduce(0) { $0 + $1.seconds } + 1.3)

    private static let earlyRun: [PipLeg] = {
        var facing = false
        return PipLeg.along(HomeGround.routeHome(from: tipSpot), pace: 330, stride: 80, kind: .walk, facing: &facing)
    }()

    private static func early(_ t: Double, k: Double) -> VanFilmFrame {
        var frame = VanFilmFrame(
            camera: homeward(t, k: k, leaves: 4.3, melts: 5.1), dissolve: 1 - ease(part(t, 5.1, 5.8)), home: nil, basketOnBench: false,
            tree: nil, treeHeap: nil, tumble: nil, tumbling: false, pailOnGround: false, counter: 0, words: 1 - ease(part(t, 0, 0.4))
        )
        if t < 5.8 {
            frame.tumble = min(t, PipFall.seconds)
            frame.pailOnGround = t < 3.5
        }
        if t < 2.5 {
            frame.tumbling = true
        } else if t < 5.1 {
            frame.tree = earlyInMaple(t)
            frame.treeHeap = t >= 3.5 ? 0 : nil
        } else if t >= 5.8 {
            frame.home = earlyAtHome(t)
            frame.basketOnBench = frame.home?.basket == .bench
        }
        return frame
    }

    private static func earlyInMaple(_ t: Double) -> TreePipPose {
        // Up from the grass where he landed, slowly over to the basket, which he picks up, and off to the right.
        let landed = HomePoint(trunk[3].x + PipFall.landingX, trunk[3].y + PipFall.landingY)
        let basket = HomePoint(830, landed.y)
        if t < 3.3 { return run(from: landed, to: basket, u: part(t, 2.5, 3.3), strides: 2, faster: false) }
        if t < 3.7 {
            var pose = TreePipPose(x: basket.x, y: basket.y)
            pose.squash = 1 - 0.14 * sin(.pi * part(t, 3.3, 3.7))
            return pose
        }
        return run(from: basket, to: sceneExit, u: part(t, 3.7, 5.1), strides: 4, faster: false)
    }

    private static func earlyAtHome(_ t: Double) -> PipScene {
        if t < earlyHome.runs {
            let pose = comingIn(t, from: earlyHome.start, taking: earlyHome.runs - earlyHome.start, gait: .walk)
            return PipScene(pose: pose, basket: .carried(heap: 0, tip: t < earlyHome.start ? 0 : swing(t)))
        }
        return homeAlong(earlyRun, from: earlyHome.runs, t)
    }

    // MARK: Helpers

    /// Waiting off the left edge of home's grass, then running in to beside the big basket.
    private static func comingIn(_ t: Double, from begins: Double, taking seconds: Double, gait: PipLeg.Gait = .run) -> PipHomePose {
        guard t >= begins else { return PipHomePose(x: homeEdge.x, y: homeEdge.y) }
        var facing = false
        let length = hypot(tipSpot.x - homeEdge.x, tipSpot.y - homeEdge.y)
        let stride = gait == .walk ? 80.0 : 110
        return along(PipLeg.along([homeEdge, tipSpot], pace: length / seconds, stride: stride, kind: gait, facing: &facing), at: t - begins)
    }

    /// Running (or walking, slower) along the maple scene's grass: `strides` whole strides, so his feet are down and
    /// he is on the ground at both ends.
    private static func run(from: HomePoint, to: HomePoint, u: Double, strides: Double, faster: Bool) -> TreePipPose {
        let phase = strides * u
        var pose = TreePipPose(x: from.x + (to.x - from.x) * u, y: from.y - (faster ? 7 : 4) * abs(sin(2 * .pi * phase)))
        pose.facesLeft = to.x < from.x
        pose.feet = PipFeet.stepping(phase: phase)
        let into = min(1, u * 8) * min(1, (1 - u) * 8)
        pose.lean = (pose.facesLeft ? -1 : 1) * (faster ? 0.08 : 0.03) * into
        return pose
    }

    private static func along(_ legs: [PipLeg], at t: Double) -> PipHomePose {
        var left = max(0, t)
        for leg in legs {
            if left < leg.seconds { return leg.pose(at: left) }
            left -= leg.seconds
        }
        return legs.last.map { $0.pose(at: $0.seconds) } ?? .rest
    }

    /// His basket swinging from his paw as he runs.
    private static func swing(_ t: Double) -> Double {
        0.15 * sin(2 * .pi * 2.4 * t)
    }

    private static func squash(_ pose: inout PipHomePose, _ u: Double, by amount: Double) {
        pose.stretchY = 1 - amount * sin(.pi * u)
        pose.stretchX = 1 + amount * 0.6 * sin(.pi * u)
    }

    private static func part(_ t: Double, _ from: Double, _ to: Double) -> Double {
        min(1, max(0, (t - from) / (to - from)))
    }

    private static func ease(_ u: Double) -> Double {
        u * u * (3 - 2 * u)
    }

    private static func arc(_ u: Double) -> Double {
        4 * u * (1 - u)
    }
}
