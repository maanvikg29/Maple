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

/// Pip in the maple's scene during a film, in that scene's pixels: his feet, which way he faces, how he squashes about
/// his feet, and his body. He never tips over as a whole. `settled` is exactly the session screen's Pip
/// (`VanTreePipCollecting`).
public struct TreePipPose: Sendable, Equatable {
    public var x: Double
    public var y: Double
    public var facesLeft = false
    /// His height beside his own: below 1 he squashes, above it he stretches.
    public var squash = 1.0
    public var feet = PipFeet.Pair.still
    /// His head, chest, ears, arms, tail, eyes and face, in his own picture: facing left mirrors all of him.
    public var body = PipBody.rest
    public var settled = false
    /// Settled: where the session's catches are (`PipBasket`'s clock); nil when he is still, as drawn.
    public var catchClock: Double?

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
    /// How far his far paw is out in the maple scene, when the film says; nil for the usual rule (out when he has a
    /// basket).
    public var treeHandOut: Double?
    /// A session ended early: how far through `PipFall` its basket, spilt leaves and dust are.
    public var tumble: Double?
    /// Pip himself tumbling out of the maple, as `PipFall` has him, eased from the session's Pip; nil once he is down.
    public var fall: PipPose?
    /// The basket out of his paw: as `PipFall` has it, and then righting itself into his paw as he picks it up.
    public var pail: PailPose?
    /// The leaf counter, from the leaves before the session (0) to the total (1).
    public var counter: Double
    /// The session screen's words.
    public var words: Double

    /// He is tumbling out of the maple (`fall`).
    public var tumbling: Bool { fall != nil }
}

/// What shows as a film begins, for it to take Pip from: the screens dissolve into each other, so a Pip who began
/// anywhere else would jump.
public struct VanFilmJoin: Sendable, Equatable {
    /// Where the session's catches are (`PipBasket`'s clock) as an end film begins; nil when its Pip was still, as drawn
    /// (the screen dimmed).
    public var maple: Double?
    /// Home's clock (reference-date seconds, `PipStage`) as the film begins, for him to come from his idling there and go
    /// back to it; nil for the picture's own pose.
    public var home: Double?
    /// It is evening at home (`NowPhase.isEvening`, as `PipStage` has it): his idling there is the evening's.
    public var evening: Bool

    public init(maple: Double? = 0, home: Double? = nil, evening: Bool = false) {
        // A session ended while its start film still plays has no catches yet: from their beginning.
        self.maple = maple.map { max(0, $0) }
        self.home = home
        self.evening = evening
    }
}

/// Pip's films as a session starts and ends (the owner, 29 Nov 2026: "pip carrying the basket to the tree and climbing
/// when session started and when session ends pip carrying the basket back to the van", all cinematic). Each is a pure
/// function of time, from the screen before it to the screen after it (spec §2.2 to §2.4).
///
/// He moves as he does at home (spec `2026-11-30-pip-alive-design.md` §2.6):
/// - his faces change with what he does;
/// - his ears, arms, tail, eyes and squash spring behind his moves (`PipFollow`), and he blinks;
/// - he leans from the waist while he runs with the basket, and bends and reaches whenever it changes hands: at the
///   bench, over the big basket as he tips its leaves in, and to pick it up off the grass.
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
        case .endEarly: Self.earlyHome
        }
    }

    /// Where home's moving picture (`VanAmbience`) is as a film begins, in seconds: from here none of its falling leaves
    /// drifts over Pip's face or his basket while he is at home in any of them.
    public static let homeMovesFrom = 3.7

    /// The film's frame at `time`, taking Pip from what showed before it (`join`).
    public func frame(at time: Double, k: Double, joining join: VanFilmJoin = VanFilmJoin()) -> VanFilmFrame {
        let t = time.isNaN ? 0 : min(seconds, max(0, time))
        switch self {
        case .start: return Self.start(t, k: k, join)
        case .end: return Self.end(t, k: k, join)
        case .endEarly: return Self.early(t, k: k, join)
        }
    }

    // MARK: The start

    /// The trunk in the maple scene: its foot among the roots, two places he stops on the way up (the middle of the
    /// bark, which is x 247 to 472 there), and the fork.
    static let trunk = [HomePoint(380, 1598), HomePoint(360, 1288), HomePoint(360, 978), HomePoint(440, 668)]
    /// Where he comes into the maple scene and goes out of it, on its grass.
    static let sceneEdge = HomePoint(1330, 1598)
    static let sceneExit = HomePoint(1260, 1598)
    /// Off the left edge of home's grass, where he comes back in.
    static let homeEdge = HomePoint(-90, 1760)

    private static let stand = HomePoint(PipHome.standX, PipHome.standY)
    private static let degree = PipCurve.degree

    /// How he reaches for the basket on the bench: bent from the waist, his far arm down to its handle.
    private static let reachChest = 4 * degree
    private static let reachArm = 20 * degree

    /// Where he stands on the bench to take his basket or set it down, facing left, reaching: where his paw holds
    /// it exactly where it waits (`PipHome.benchBasketX`, `benchBasketY`).
    static let handOverSpot: HomePoint = {
        let reach = reaching(at: HomePoint(0, 0), by: 1)
        let foot = PipBasketHold.foot(reach)
        return HomePoint(PipHome.benchBasketX - foot.x, PipHome.benchBasketY - foot.y)
    }()

    /// Where he looks for the basket at the bench's left end, facing it.
    private static let atBasket = PipGaze(x: 0.5, y: 0.7)

    /// Standing at `spot` on the bench, turned to the basket at its left end, bent and reaching `by` of the way.
    private static func reaching(at spot: HomePoint, by amount: Double) -> PipHomePose {
        var pose = PipHomePose(x: spot.x, y: spot.y)
        pose.facesLeft = true
        pose.body.chest = reachChest * amount
        pose.body.farArm = reachArm * amount
        pose.body.head = 6 * degree * amount
        return pose
    }

    private static func start(_ t: Double, k: Double, _ join: VanFilmJoin) -> VanFilmFrame {
        var frame = VanFilmFrame(
            camera: .home, dissolve: 0, home: nil, basketOnBench: t < 1.2, counter: 0, words: 0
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
            frame.home = startAtHome(t, join)
        } else if t >= 5.1 {
            frame.tree = startInMaple(t)
            frame.treeHeap = t >= 8.2 ? PipBasket.heap(fraction: 0) : 0
        }
        if t >= 9.0 {
            frame.tree = .atFork
            frame.tree?.catchClock = PipBasket.handOver
        }
        return frame
    }

    private static let startRun: [PipLeg] = {
        var facing = true
        let path = [HomeGround.doormat] + HomeGround.frontPath.filter { $0.x > 480 && $0.x < HomeGround.doormat.x }.reversed()
            + [HomePoint(480, 2003)]
        return way(along: path, seconds: 2.2, stride: 110, gait: .run, facing: &facing)
    }()

    /// His faces at home as the start film begins: happy as he hops onto the bench, his eyes open and on his basket as he
    /// reaches for it, cheeky once he has it, and focused as he runs off with it.
    private static let startHomeFaces = PipFaceTrack([(0, .asDrawn), (0.5, .happy), (0.85, .asDrawn), (1.25, .cheeky), (2.15, .focused)])
    /// In the maple: focused as he runs in and climbs, content as he settles in the fork, then as drawn, as the session
    /// has him.
    private static let startMapleFaces = PipFaceTrack([(5.1, .focused), (8.2, .content), (8.75, .asDrawn)])

    private static func startAtHome(_ t: Double, _ join: VanFilmJoin) -> PipScene {
        var pose = PipFollow.pose(at: t, since: 0.5, startHomePose)
        // He idles on as home had him until he hops.
        easeHome(&pose, by: 1 - PipCurve.smoother(part(t, 0.5, 0.8)), at: t, join)
        // His passing face, unless it would still be changing as he smiles.
        let before = idleFaces(until: 0.35, join)
        let faces = PipFaceTrack(before + startHomeFaces.keys.dropFirst().map { (time: $0.time, face: $0.face) })
        pose.body.face = face(faces, at: t, clock: join.home ?? 0)
        // He lets go of the ladle before he hops, and his far paw comes out again to take the basket.
        return PipScene(pose: pose, basket: startBasket(t), grip: ease(part(t, 1.06, 1.2)), letGo: ease(part(t, 0.25, 0.5)))
    }

    // MARK: The joins with home

    /// Toward home's idling at this moment (`PipIdle`, as the stage shows him there), `by` of the way.
    private static func easeHome(_ pose: inout PipHomePose, by amount: Double, at t: Double, _ join: VanFilmJoin) {
        guard let home = join.home, amount > 0 else { return }
        let idle = PipIdle.pose(at: home + t, evening: join.evening)
        pose.body = pose.body.eased(toward: idle.body, by: amount)
        pose.stretchX = pose.stretchX * (1 - amount) + idle.stretchX * amount
        pose.stretchY = pose.stretchY * (1 - amount) + idle.stretchY * amount
    }

    /// His idle faces at home up to `end` in the film, going on from before it.
    private static func idleFaces(until end: Double, _ join: VanFilmJoin) -> [(time: Double, face: PipFace)] {
        guard let home = join.home else { return [(time: 0, face: .asDrawn)] }
        // Each face once: one listed twice running would show at once, not dissolve in.
        return PipIdle.faceKeys(from: home, until: home + end, evening: join.evening)
            .reduce(into: [(time: Double, face: PipFace)]()) { all, key in
                if all.last?.face != key.face { all.append((time: key.time - home, face: key.face)) }
            }
            .filter { $0.time < end }
    }

    /// `faces`, whose last is as he turns to his spot at a film's end, with the one he idles with there in its place, and
    /// the changes after it.
    private static func intoIdling(_ faces: PipFaceTrack, end: Double, _ join: VanFilmJoin) -> PipFaceTrack {
        guard let last = faces.keys.last?.time else { return faces }
        // One that comes before the change to it is over is the one he changes to.
        let settled = last + 0.15
        let idle = idleFaces(until: end + 0.5, join)
        let first = (time: last, face: idle.last { $0.time <= settled }?.face ?? .asDrawn)
        return PipFaceTrack(faces.keys.dropLast().map { (time: $0.time, face: $0.face) } + [first] + idle.filter { $0.time > settled })
    }

    /// Back at his spot at `end`: over the last 0.2 s he comes back to his idling there, and at the end he is exactly as
    /// home has him.
    private static func home(_ scene: PipScene, at t: Double, end: Double, faces: PipFaceTrack, _ join: VanFilmJoin) -> PipScene {
        guard t < end - 1e-9 else { return PipScene(pose: join.home.map { PipIdle.blinkingPose(at: $0 + end, evening: join.evening) } ?? .rest) }
        var scene = scene
        easeHome(&scene.pose, by: PipCurve.smoother(part(t, end - 0.2, end)), at: t, join)
        // His eyes stay open as his paw comes back from the basket he has just set down, and as it takes the ladle again.
        scene.pose.body.face = face(intoIdling(faces, end: end, join), at: t, clock: join.home ?? 0, open: [end - 0.6, end - 0.1])
        return scene
    }

    /// His moves at home in the start film, as designed: onto the bench, bending to his basket and up with it, down to
    /// the doormat, and off along the front of the grass.
    private static func startHomePose(_ t: Double) -> PipHomePose {
        if t < 0.5 { return .rest }
        if t < 1.0 {
            var pose = PipLeg(.hop(from: stand, to: handOverSpot, height: 50), seconds: 0.5, facesLeft: false).pose(at: t - 0.5)
            // He looks down at the bench and his basket as he comes to it, once his eyes are open.
            let finding = ease(part(t, 0.92, 1.0))
            pose.body.gaze = PipGaze(x: pose.body.gaze.x * (1 - finding), y: PipCurve.mix(pose.body.gaze.y, 0.8, finding))
            return pose
        }
        if t < 1.6 {
            // On the bench he turns to the basket at its left end, bends from the waist and reaches his far paw down
            // to its handle; has it at 1.2 s; straightens up with it, and gives a little bounce.
            var pose = reaching(at: handOverSpot, by: ease(part(t, 1.0, 1.15)) * (1 - ease(part(t, 1.25, 1.45))))
            pose.lift = 10 * arc(part(t, 1.42, 1.6))
            // His eyes are on it until he has it.
            let turned = ease(part(t, 1.0, 1.15))
            let seeing = 1 - ease(part(t, 1.25, 1.45))
            pose.body.gaze = PipGaze(x: atBasket.x * turned * seeing, y: PipCurve.mix(0.8, atBasket.y, turned) * seeing)
            return pose
        }
        if t < 2.2 {
            return PipLeg(.hop(from: handOverSpot, to: HomeGround.doormat, height: 40), seconds: 0.6, facesLeft: true).pose(at: t - 1.6)
        }
        return along(startRun, at: t - 2.2)
    }

    /// His basket at home in the start film: on the bench, then in his paw, swinging as he runs.
    private static func startBasket(_ t: Double) -> PipScene.Basket {
        if t < 1.2 { return .bench }
        if t < 1.25 { return .carried(heap: 0, tip: 0) }
        if t < 1.6 { return .carried(heap: 0, tip: 0.12 * sin(.pi * part(t, 1.25, 1.6))) }
        if t < 2.2 { return .carried(heap: 0, tip: -0.1 * arc(part(t, 1.6, 2.2))) }
        return .carried(heap: 0, tip: swing(t, from: 2.2))
    }

    /// The session's catch clock `t` into the start film: it reaches `PipBasket.handOver` as the film ends.
    private static func startClock(_ t: Double) -> Double {
        PipBasket.handOver - (VanFilm.start.seconds - t)
    }

    private static func startInMaple(_ t: Double) -> TreePipPose {
        var pose = treeFollowed(t, since: 5.1, faces: startMapleFaces, clock: startClock(0), startMapleTarget)
        // Settled in the fork, he becomes the session's Pip by 8.85 s, between catches (`PipBasket.handOver`): the
        // session screen carries on from there (`VanTreeSessionView`).
        let settling = ease(part(t, 8.6, 8.85))
        guard settling > 0 else { return pose }
        let clock = startClock(t)
        let session = PipBasket.body(at: clock)
        var body = pose.body.eased(toward: session, by: settling)
        body.face = settling < 1 ? pose.body.face : session.face
        pose.body = body
        pose.squash += (PipBasket.breath(at: clock) - pose.squash) * settling
        return pose
    }

    /// His moves in the maple in the start film, as designed: in from the right, a crouch, three bounds up the trunk,
    /// and settling in the fork.
    private static func startMapleTarget(_ t: Double) -> TreePipPose {
        if t < 6.5 {
            // In from the right, along the grass to the trunk's foot.
            return run(from: sceneEdge, to: trunk[0], u: part(t, 5.1, 6.5), strides: 6, seconds: 1.4, faster: true)
        }
        var pose: TreePipPose
        if t < 6.6 {
            pose = TreePipPose(x: trunk[0].x, y: trunk[0].y)
            pose.squash = 1 - 0.1 * sin(.pi * part(t, 6.5, 6.6))
        } else if t < 8.2 {
            // Up in three bounds, his feet scrabbling between them.
            let each = 1.6 / 3
            let index = min(2, Int((t - 6.6) / each))
            let within = t - 6.6 - Double(index) * each
            let from = trunk[index]
            let to = trunk[index + 1]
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
        } else {
            // At the fork he turns to face us, and settles with his basket.
            pose = TreePipPose(x: 440, y: 668)
            pose.squash = 1 - 0.08 * sin(.pi * part(t, 8.2, 8.6))
        }
        pose.facesLeft = t < 8.2
        // Climbing: his arms reach up in turn and his head and eyes look up the trunk, from his crouch until he has
        // settled in the fork.
        var gait = PipHomePose.rest
        PipGaits.climb(&gait, phase: max(0, t - 6.6) * 0.9375, down: -1, ramp: ease(part(t, 6.5, 6.6)) * (1 - ease(part(t, 8.2, 8.45))))
        pose.body = gait.body
        return pose
    }

    // MARK: The end

    private static func end(_ t: Double, k: Double, _ join: VanFilmJoin) -> VanFilmFrame {
        var frame = VanFilmFrame(
            camera: .tree(k: k), dissolve: 1, home: nil, basketOnBench: false, counter: 0,
            words: 1 - ease(part(t, 0, 0.5))
        )
        frame.camera = homeward(t, k: k, leaves: 1.7, melts: 2.7)
        frame.dissolve = 1 - ease(part(t, 2.7, 3.4))
        if t < 2.7 {
            frame.tree = endInMaple(t, join)
            frame.treeHeap = PipBasket.heapSlots
            if t <= 0 {
                frame.tree = .atFork
                frame.tree?.catchClock = join.maple
            }
        } else if t >= 3.4 {
            frame.home = endAtHome(t, join)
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

    /// His faces in the maple as the end film begins: happy with his full basket, focused as he climbs down.
    private static let endMapleFaces = PipFaceTrack([(0, .asDrawn), (0.15, .happy), (0.5, .focused)])
    /// At home: focused as he runs in, happy with the blush as he tips the leaves in and all the way home, his eyes open as
    /// he sets his basket down, content as he hops up to his spot, then as drawn.
    private static let endHomeFaces = PipFaceTrack([
        (3.7, .focused), (4.45, .happy), (endAtDoor + 0.28, .asDrawn), (endAtDoor + 0.75, .content), (endAtDoor + 1.1, .asDrawn),
    ])

    private static func endInMaple(_ t: Double, _ join: VanFilmJoin) -> TreePipPose {
        var pose = treeFollowed(t, since: 0, faces: endMapleFaces, endMapleTarget)
        easeIn(&pose.body, &pose.squash, at: t, join)
        pose.body.face = face(sessionFaces(endMapleFaces, join), at: t, clock: join.maple ?? 0)
        return pose
    }

    /// The first moments of an end film: he goes on as the session had him, still following his leaf or his look, and comes
    /// into the film's own moves over 0.25 s.
    private static func easeIn(_ body: inout PipBody, _ squash: inout Double, at t: Double, _ join: VanFilmJoin) {
        let left = 1 - PipCurve.smoother(part(t, 0, 0.25))
        guard let maple = join.maple, left > 0 else { return }
        body = body.eased(toward: PipBasket.body(at: maple + t), by: left)
        squash = squash * (1 - left) + PipBasket.breath(at: maple + t) * left
    }

    /// An end film's faces in the maple (`faces`, whose first key is as drawn, at 0), going on from the session's.
    private static func sessionFaces(_ faces: PipFaceTrack, _ join: VanFilmJoin) -> PipFaceTrack {
        guard let maple = join.maple else { return faces }
        let before = PipBasket.faceKeys(around: maple).filter { $0.time <= maple }.map { (time: $0.time - maple, face: $0.face) }
        return PipFaceTrack(before + faces.keys.dropFirst().map { (time: $0.time, face: $0.face) })
    }

    /// His moves in the maple in the end film, as designed: he stands up, proud of his full basket, climbs down in three
    /// bounds, and runs off to the right.
    private static func endMapleTarget(_ t: Double) -> TreePipPose {
        var pose: TreePipPose
        if t < 0.5 {
            // He stands up.
            pose = TreePipPose(x: 440, y: 668)
            pose.squash = 1 + 0.05 * sin(.pi * part(t, 0, 0.5))
        } else if t < 1.7 {
            // Down in three bounds.
            let index = min(2, Int((t - 0.5) / 0.4))
            let within = t - 0.5 - Double(index) * 0.4
            let from = trunk[3 - index]
            let to = trunk[2 - index]
            if within < 0.28 {
                let u = within / 0.28
                pose = TreePipPose(x: from.x + (to.x - from.x) * u, y: from.y + (to.y - from.y) * u * u)
                pose.feet = PipFeet.tucked
                pose.squash = 1 + 0.05 * sin(.pi * u)
            } else {
                pose = TreePipPose(x: to.x, y: to.y)
                pose.squash = 1 - 0.1 * sin(.pi * (within - 0.28) / 0.12)
            }
        } else {
            // Off to the right, out of the frame.
            return run(from: trunk[0], to: sceneExit, u: part(t, 1.7, 2.7), strides: 5, seconds: 1.0, faster: true)
        }
        // Proud of his full basket: his head up, his eyes up at the canopy, his ears perked. Then climbing down: his
        // arms reaching in turn, his head and eyes down the trunk, done as he reaches its foot.
        let proud = ease(part(t, 0, 0.3)) * (1 - ease(part(t, 0.45, 0.6)))
        var gait = PipHomePose.rest
        PipGaits.climb(&gait, phase: max(0, t - 0.5) * 1.25, down: 1, ramp: ease(part(t, 0.5, 0.65)) * (1 - ease(part(t, 1.5, 1.7))))
        pose.body = gait.body
        pose.body.head -= 3 * degree * proud
        pose.body.nearEar += 4 * degree * proud
        pose.body.farEar -= 4 * degree * proud
        pose.body.gaze = PipGaze(x: pose.body.gaze.x + 0.3 * proud, y: pose.body.gaze.y - 0.2 * proud)
        return pose
    }

    /// Beside the big leaf basket, left of it and close enough that his tipped basket's mouth is over its opening.
    private static let tipSpot = HomePoint(236, 1846)
    /// The middle of the basket's mouth from where his paw holds its handle, in home px, facing right.
    private static let mouth = (x: 24.0, y: 32.5)
    /// Running in from the left edge to beside the big basket.
    private static let endComingIn: [PipLeg] = {
        var facing = false
        return way(along: [homeEdge] + HomeGround.frontPath.prefix(2) + [tipSpot], seconds: 0.7, stride: 150, gait: .run, facing: &facing)
    }()
    /// How far he tips it, clockwise: its mouth turns to pour forward over the big basket.
    private static let tipAngle = 1.6
    /// The big basket's mouth, where the leaves go in.
    private static let bigMouth = HomePoint(318, 1705)
    private static let leafFall = 0.4
    private static let leafGap = 0.09
    private static let tipStart = 5.0

    private static let endRun: [PipLeg] = {
        var facing = false
        return way(along: HomeGround.routeHome(from: tipSpot), seconds: 2.6, stride: 110, gait: .run, facing: &facing)
    }()

    /// When he is back at the doormat in the end film; he is home at his spot 1.3 s later, the film's end.
    private static let endAtDoor = 6.0 + endRun.reduce(0) { $0 + $1.seconds }

    private static func endAtHome(_ t: Double, _ join: VanFilmJoin) -> PipScene {
        let end = endAtDoor + 1.3
        let pose = PipFollow.pose(at: t, since: 3.4, until: end, endHomePose)
        let full = PipBasket.heapSlots
        var basket = homeBasket(t, from: 6.0, atDoor: endAtDoor)
        var props: [PipProp] = []
        if t < 4.4 {
            basket = .carried(heap: full, tip: swing(t, from: 3.7, to: 4.4))
        } else if t < 6.0 {
            let tip = tipAngle * ease(part(t, 4.5, tipStart)) * (1 - ease(part(t, 5.8, 6.0)))
            let started = (0 ..< full).filter { t >= tipStart + leafGap * Double($0) }.count
            basket = .carried(heap: full - started, tip: tip)
            props = tipping(t, pose: pose, tip: tip)
        }
        var scene = onTheWayHome(t, pose: pose, basket: basket, atDoor: endAtDoor)
        scene.props = props
        // In front of him from before he tips it until it hangs straight again.
        scene.basketInFront = t >= 4.4 && t < 6.0
        return home(scene, at: t, end: end, faces: endHomeFaces, join)
    }

    /// His moves at home in the end film, as designed: in from the left edge, the leaves tipped in, and the rush home.
    private static func endHomePose(_ t: Double) -> PipHomePose {
        if t < 4.4 { return along(endComingIn, at: t - 3.7) }
        if t < 6.0 {
            // Up on his toes, leaning in from the waist over the big basket and looking into it as the leaves tumble
            // in; and back down.
            var pose = PipHomePose(x: tipSpot.x, y: tipSpot.y)
            pose.lift = 30 * ease(part(t, 4.4, 4.6)) * (1 - ease(part(t, 5.8, 6.0)))
            let leaning = ease(part(t, 4.45, 4.95)) * (1 - ease(part(t, 5.75, 6.0)))
            pose.body.chest = 4 * degree * leaning
            // He lifts it over the big basket's rim.
            pose.body.farArm = -18 * degree * leaning
            pose.body.head = 5 * degree * leaning
            pose.body.gaze = PipGaze(x: 0.6 * leaning, y: 0.6 * leaning)
            return pose
        }
        return homePose(endRun, from: 6.0, t)
    }

    /// The way home along the front of the grass (`run`, from `begins`), onto the bench, the basket set down, and up
    /// to his spot: his moves, as designed.
    private static func homePose(_ run: [PipLeg], from begins: Double, _ t: Double) -> PipHomePose {
        let atDoor = begins + run.reduce(0) { $0 + $1.seconds }
        if t < atDoor { return along(run, at: t - begins) }
        if t < atDoor + 0.4 {
            return PipLeg(.hop(from: HomeGround.doormat, to: handOverSpot, height: 55), seconds: 0.4, facesLeft: false).pose(at: t - atDoor)
        }
        if t < atDoor + 0.75 {
            // He turns to the bench's left end, bends and reaches down, sets the basket where it lives at
            // `atDoor + 0.6`, and straightens up.
            let down = ease(part(t, atDoor + 0.4, atDoor + 0.55)) * (1 - ease(part(t, atDoor + 0.65, atDoor + 0.75)))
            var pose = reaching(at: handOverSpot, by: down)
            // His eyes are on it until his paw is back.
            let seeing = ease(part(t, atDoor + 0.4, atDoor + 0.5)) * (1 - ease(part(t, atDoor + 0.7, atDoor + 0.75)))
            pose.body.gaze = PipGaze(x: atBasket.x * seeing, y: atBasket.y * seeing)
            return pose
        }
        if t < atDoor + 1.15 {
            return PipLeg(.hop(from: handOverSpot, to: stand, height: 50), seconds: 0.4, facesLeft: true).pose(at: t - atDoor - 0.75)
        }
        if t < atDoor + 1.3 {
            return PipLeg(.settle, seconds: 0.15, facesLeft: false).pose(at: t - atDoor - 1.15)
        }
        return .rest
    }

    /// On the way home and up to his spot: his far paw is out with his basket and eases back once he has set it down. He
    /// takes hold of the ladle again as he settles, once he has turned round to it.
    private static func onTheWayHome(_ t: Double, pose: PipHomePose, basket: PipScene.Basket, atDoor: Double) -> PipScene {
        PipScene(
            pose: pose, basket: basket, grip: 1 - ease(part(t, atDoor + 0.6, atDoor + 0.72)),
            letGo: 1 - ease(part(t, atDoor + 1.2, atDoor + 1.3))
        )
    }

    /// His basket on the way home from `begins`: swinging from his paw as he goes, still in it on the bench, then set down
    /// there.
    private static func homeBasket(_ t: Double, from begins: Double, atDoor: Double) -> PipScene.Basket {
        if t < atDoor { return .carried(heap: 0, tip: swing(t, from: begins, to: atDoor)) }
        if t < atDoor + 0.6 { return .carried(heap: 0, tip: 0) }
        return .bench
    }

    /// The middle of the mouth of the basket in his paw, tipped by `tip`: where its leaves leave it.
    static func tipMouth(_ pose: PipHomePose, tip: Double) -> (x: Double, y: Double) {
        PipBasketHold.point(pose, tip: tip, x: mouth.x, y: mouth.y)
    }

    /// The leaves going from his basket into the big one: each leaves the middle of his basket's mouth, where his
    /// paw has it at that moment.
    private static func tipping(_ t: Double, pose: PipHomePose, tip: Double) -> [PipProp] {
        let from = tipMouth(pose, tip: tip)
        return (0 ..< PipBasket.heapSlots).compactMap { index in
            let u = (t - tipStart - leafGap * Double(index)) / leafFall
            guard u >= 0, u < 1 else { return nil }
            let side = Double(index % 3 - 1) * 26
            let x = from.x + (bigMouth.x + side - from.x) * u + 14 * sin(7 * u + Double(index)) * u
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
    /// the front of the grass, in one go.
    private static let earlyWalk: [PipLeg] = {
        var facing = false
        let path = [homeEdge] + HomeGround.routeHome(from: HomeGround.leapTo)
        return way(along: path, seconds: length(of: path) / 330, stride: 120, gait: .walk, facing: &facing)
    }()

    /// When he comes in, when he is back at the doormat after an early end, and when he is home at his spot.
    private static let earlyComesIn = 5.8
    private static let earlyAtDoor = earlyComesIn + earlyWalk.reduce(0) { $0 + $1.seconds }
    private static let earlyHome = earlyAtDoor + 1.3
    /// His faces in the maple after an early end: the fall's, then as drawn once he has shaken it off, his eyes open to find
    /// his basket and pick it up, and content once he has it.
    private static let earlyFaces = PipFaceTrack(
        PipFall.faces.keys.filter { $0.time < PipFall.shaken }.map { (time: $0.time, face: $0.face) }
            + [(time: PipFall.shaken, face: .asDrawn), (time: 3.75, face: .content)]
    )
    /// At home: content all the way, then as drawn as he sets his basket down and hops up to his spot, and from the last key
    /// as he idles there.
    private static let earlyHomeFaces = PipFaceTrack([
        (earlyComesIn, .content), (earlyAtDoor + 0.28, .asDrawn), (earlyAtDoor + 1.1, .asDrawn),
    ])
    /// Where he landed after the fall, in the maple scene.
    static let landed = HomePoint(trunk[3].x + PipFall.landingX, trunk[3].y + PipFall.landingY)

    private static func early(_ t: Double, k: Double, _ join: VanFilmJoin) -> VanFilmFrame {
        var frame = VanFilmFrame(
            camera: homeward(t, k: k, leaves: 4.3, melts: 5.1), dissolve: 1 - ease(part(t, 5.1, 5.8)), home: nil, basketOnBench: false,
            counter: 0, words: 1 - ease(part(t, 0, 0.4))
        )
        if t < 5.8 {
            frame.tumble = min(t, PipFall.seconds)
            frame.pail = earlyPail(t)
        }
        if t < 2.5 {
            let fall = falling(t, join)
            // His paw holds the basket until it flies.
            if t < PipFall.letGo { frame.pail = PipMapleFigure.pailInPaw(x: fall.x, y: fall.y, body: fall.body, squash: fall.squash) }
            frame.fall = fall
            frame.treeHandOut = PipFall.pawOut(at: t)
        } else if t < 5.1 {
            // It comes out again for the basket as he bends to it.
            frame.tree = earlyInMaple(t, join)
            frame.treeHeap = t >= 3.5 ? 0 : nil
            frame.treeHandOut = ease(part(t, 3.3, 3.5))
        } else if t >= 5.8 {
            frame.home = earlyAtHome(t, join)
            frame.basketOnBench = frame.home?.basket == .bench
        }
        return frame
    }

    /// His fall (`PipFall`), from the session's Pip.
    private static func falling(_ t: Double, _ join: VanFilmJoin) -> PipPose {
        let fall = PipFall.pose(at: t)
        var (body, squash) = (fall.body, fall.squash)
        easeIn(&body, &squash, at: t, join)
        body.face = face(sessionFaces(earlyFaces, join), at: t, clock: join.maple ?? 0)
        return PipPose(x: fall.x, y: fall.y, squash: squash, feet: fall.feet, body: body)
    }

    /// Up from the grass where he landed, over to the basket, which he picks up, and off to the right. His springs
    /// carry on from the fall's (`PipFall.motion`, until the maple pose takes over at 2.5 s), so his head shake goes on
    /// without a break as he sets off.
    private static func earlyInMaple(_ t: Double, _ join: VanFilmJoin) -> TreePipPose {
        var pose = treeFollowed(t, since: 0, faces: earlyFaces, clock: join.maple ?? 0, earlyMapleTarget(t)) { time in
            time < 2.5 ? PipFall.motion(at: time) : motion(of: earlyMapleTarget(time))
        }
        // No blink as he picks his basket up.
        pose.body.face = face(earlyFaces, at: t, clock: join.maple ?? 0, open: [3.2, 3.5])
        return pose
    }

    /// His moves in the maple after the fall, as designed: he walks over to his basket, still shaking off the fall
    /// until 2.8 s, bends and picks it up, and walks off to the right.
    private static func earlyMapleTarget(_ t: Double) -> TreePipPose {
        let basket = HomePoint(830, landed.y)
        var pose: TreePipPose
        if t < 3.3 {
            // From standing to standing.
            pose = run(from: landed, to: basket, u: ease(part(t, 2.5, 3.3)), strides: 2, seconds: 0.8, faster: false)
        } else if t < 3.7 {
            // He bends and picks it up.
            pose = TreePipPose(x: basket.x, y: basket.y)
            let bend = sin(.pi * part(t, 3.3, 3.7))
            pose.squash = 1 - 0.14 * bend
            pose.body.head = 6 * degree * bend
        } else {
            pose = run(from: basket, to: sceneExit, u: settingOff(part(t, 3.7, 5.1)), strides: 3.5, seconds: 1.4, faster: false)
        }
        // His eyes are on it from before his paw comes out until he has it.
        let seeing = ease(part(t, 3.08, 3.22)) * (1 - ease(part(t, 3.52, 3.7)))
        pose.body.gaze = PipGaze(x: PipCurve.mix(pose.body.gaze.x, 0.4, seeing), y: PipCurve.mix(pose.body.gaze.y, 0.8, seeing))
        pose.body = PipFall.motion(at: t).body.eased(toward: pose.body, by: ease(part(t, 2.8, 3.05)))
        return pose
    }

    /// Where the pail is when it is in his paw at 3.5 s: he is bent over it and squashed, and it with him, as his figure
    /// draws it from then on. A whole turn is upright, the short way round from how it lies.
    static let earlyPailInPaw: PailPose = {
        let his = earlyInMaple(3.5, VanFilmJoin())
        let held = PipMapleFigure.pailInPaw(
            x: his.x - trunk[3].x, y: his.y - trunk[3].y, body: his.body, squash: his.squash, pailSquash: his.squash
        )
        return PailPose(x: held.x, y: held.y, turn: 2 * .pi, squash: held.squash)
    }()

    /// The basket after an early end: lying where it fell; then, as he bends to it (3.3 to 3.5 s), righting itself
    /// and coming up into his paw.
    private static func earlyPail(_ t: Double) -> PailPose? {
        guard t < 3.5 else { return nil }
        let lying = PipFall.pail(at: t)
        guard t > 3.3 else { return lying }
        let u = ease(part(t, 3.3, 3.5))
        let to = earlyPailInPaw
        return PailPose(
            x: PipCurve.mix(lying.x, to.x, u), y: PipCurve.mix(lying.y, to.y, u), turn: PipCurve.mix(lying.turn, to.turn, u),
            squash: PipCurve.mix(lying.squash, to.squash, u)
        )
    }

    private static func earlyAtHome(_ t: Double, _ join: VanFilmJoin) -> PipScene {
        let pose = PipFollow.pose(at: t, since: earlyComesIn, until: earlyHome) { homePose(earlyWalk, from: earlyComesIn, $0) }
        let scene = onTheWayHome(t, pose: pose, basket: homeBasket(t, from: earlyComesIn, atDoor: earlyAtDoor), atDoor: earlyAtDoor)
        return home(scene, at: t, end: earlyHome, faces: earlyHomeFaces, join)
    }

    // MARK: Helpers

    /// His face in a film: `faces`, with his blinks on a clock that reads `clock` as the film begins, and none near the
    /// moments in `open`.
    private static func face(_ faces: PipFaceTrack, at t: Double, clock: Double = 0, open: [Double] = []) -> PipFaceMix {
        PipBlink.applied(to: faces.mix(at: t), at: clock + t, avoiding: (faces.changes + open).map { clock + $0 })
    }

    /// A maple-scene pose with follow-through (`PipFollow`) from `since`: `target` places him and moves his body as
    /// designed; his ears, arms, tail, eyes and squash spring behind it; his face is `faces`, with his blinks.
    private static func treeFollowed(
        _ t: Double, since: Double, faces: PipFaceTrack, clock: Double = 0, _ target: (Double) -> TreePipPose
    ) -> TreePipPose {
        treeFollowed(t, since: since, faces: faces, clock: clock, target(t)) { motion(of: target($0)) }
    }

    /// `pose` with follow-through, its springs worked out from `moves`; his blinks are on `clock` (`face(_:at:clock:)`).
    private static func treeFollowed(
        _ t: Double, since: Double, faces: PipFaceTrack, clock: Double, _ pose: TreePipPose, _ moves: (Double) -> PipFollow.Motion
    ) -> TreePipPose {
        var out = pose
        let moved = PipFollow.through(at: t, since: since, moves)
        out.body = moved.body
        out.squash = moved.stretchY
        out.body.face = face(faces, at: t, clock: clock)
        return out
    }

    /// A maple-scene pose as `PipFollow` takes a move: across from where he landed after the fall and up from there
    /// (the scene's y runs down), so the fall's own moves (`PipFall.motion`, put at 0) hand to it without a jump.
    private static func motion(of pose: TreePipPose) -> PipFollow.Motion {
        PipFollow.Motion(
            body: pose.body, x: pose.x - landed.x, lift: landed.y - pose.y, stretchX: 1 + (1 - pose.squash) * 0.5,
            stretchY: pose.squash, facing: pose.facesLeft ? -1 : 1
        )
    }

    /// The way along `path` in `seconds`. Its strides are as near `stride` px as makes a whole number of steps, so both
    /// his feet are down as he stops.
    private static func way(along path: [HomePoint], seconds: Double, stride: Double, gait: PipLeg.Gait, facing: inout Bool) -> [PipLeg] {
        let length = length(of: path)
        let steps = max(1, (2 * length / stride).rounded())
        return PipLeg.along(path, pace: length / seconds, stride: 2 * length / steps, kind: gait, facing: &facing)
    }

    private static func length(of path: [HomePoint]) -> Double {
        zip(path, path.dropFirst()).reduce(0) { $0 + hypot($1.1.x - $1.0.x, $1.1.y - $1.0.y) }
    }

    /// How far along he is `u` of the way through a walk he sets off on from standing: up to a steady pace over the first
    /// quarter.
    private static func settingOff(_ u: Double) -> Double {
        let quarter = 0.25
        return (u < quarter ? u * u / (2 * quarter) : u - quarter / 2) / (1 - quarter / 2)
    }

    /// Running (or walking, slower) along the maple scene's grass: `strides` whole strides in `seconds`, so his feet are
    /// down and he is on the ground at both ends. His body goes as it does at home (`PipGaits`), easing in and out.
    private static func run(from: HomePoint, to: HomePoint, u: Double, strides: Double, seconds: Double, faster: Bool) -> TreePipPose {
        let phase = strides * u
        var pose = TreePipPose(x: from.x + (to.x - from.x) * u, y: from.y - (faster ? 7 : 4) * abs(sin(2 * .pi * phase)))
        pose.facesLeft = to.x < from.x
        pose.feet = PipFeet.stepping(phase: phase)
        let ramp = ease(min(1, u * 5)) * ease(min(1, (1 - u) * 5))
        var gait = PipHomePose.rest
        if faster {
            PipGaits.run(&gait, phase: phase, ramp: ramp)
        } else {
            PipGaits.walk(&gait, steps: 2 * phase, stepSeconds: seconds / max(1, 2 * strides), steady: ramp, bob: 0)
        }
        pose.body = gait.body
        pose.squash = gait.stretchY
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

    /// His basket swinging from his paw as he runs from `begins` to `ends`: into its swing over the first quarter of a
    /// second, and hanging straight again by the end.
    private static func swing(_ t: Double, from begins: Double, to ends: Double = 1000) -> Double {
        0.15 * sin(2 * .pi * 2.4 * t) * PipCurve.window(t, begins, ends, edge: 0.25)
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
