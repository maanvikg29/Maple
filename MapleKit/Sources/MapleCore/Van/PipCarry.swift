import Foundation

/// Pip picked up at home, and let go (the owner, 29 Nov 2026: "pick up pip and drag him anywhere even on the tree … he
/// returns to his main spot … rushes there with his cute legs"). Pure: the same moment is always the same frame.
public enum PipCarry {
    /// Picked up: surprised, then oops after 1.2 s of dangling (spec §2.7). Happy comes when he is set down
    /// (`Return`).
    static let heldFaces = PipFaceTrack([(time: 0, face: .surprised), (time: 1.2, face: .oops)])

    /// Held: his feet are at `feet…` (the caller keeps them under the finger), kicking, and his paws hang; his shadow
    /// stays on what is below him.
    /// `size` is his size when picked up (smaller in the leaf basket): he grows back to his own over a moment.
    /// He has let go of the ladle, as his way home begins (`Return`).
    public static func held(feetX: Double, feetY: Double, facesLeft: Bool, time: Double, size: Double = 1) -> PipScene {
        let feet = HomeGround.clamp(x: feetX, y: feetY)
        let ground = groundBelow(feet)
        var pose = PipHomePose(x: feet.x, y: max(feet.y, ground))
        pose.lift = pose.y - feet.y
        pose.facesLeft = facesLeft
        // A frame drawn a moment before he was picked up shows him as he was picked up. The upper end is only there so
        // that no time, however large, overflows the count of his eyes' darts.
        let t = time.isFinite ? min(1e9, max(0, time)) : 0
        let degree = PipCurve.degree
        // Upright: he never tips, swings or leans (the owner, 29 Nov 2026: "remove pip doing rotation"). Not frozen
        // either: he wriggles in time with his kicks, his tail swishes, his ears flutter, his arms paddle a little and
        // his eyes dart about.
        let wriggle = sin(2 * .pi * t / (2 * PipFeet.kickPeriod))
        pose.stretchY = 1.04 + 0.022 * wriggle
        pose.stretchX = 0.98 - 0.012 * wriggle
        pose.body.tail = 5 * degree * sin(2 * .pi * t / 0.8)
        // The flutter grows from nothing as he is picked up, or his far ear would start part way out.
        let flutter = PipCurve.ease(PipCurve.part(t, 0, 0.15)) * (0.6 + 0.4 * sin(2 * .pi * t / 1.3)) * 5 * degree
        pose.body.nearEar = flutter * sin(2 * .pi * 7 * t)
        pose.body.farEar = -flutter * sin(2 * .pi * 7 * t + 1)
        pose.body.nearArm = 10 * degree * sin(2 * .pi * t / 0.45)
        pose.body.farArm = -10 * degree * sin(2 * .pi * t / 0.45)
        pose.body.gaze = dart(at: t)
        pose.body.face = heldFaces.mix(at: t)
        pose.feet = PipFeet.kicking(at: t)
        pose.shadow = 0.6 * max(0.3, 1 - pose.lift / 1500)
        let from = size.isFinite && size > 0 ? size : 1
        pose.size = 1 + (from - 1) * exp(-t / 0.2)
        return PipScene(pose: pose, isHeld: true, letGo: 1)
    }

    /// Where his eyes are while he dangles: ahead at first, then a new spot every 0.6 to 1.2 s, each move 0.08 s.
    private static func dart(at t: Double) -> PipGaze {
        func spot(_ k: Int) -> PipGaze {
            k < 0 ? .ahead : PipGaze(x: 1.6 * PipCurve.unit(k, 61) - 0.8, y: 1.6 * PipCurve.unit(k, 62) - 0.8).clamped()
        }
        func start(_ k: Int) -> Double {
            Double(k) * 0.9 + 0.3 * PipCurve.unit(k, 63)
        }
        var k = Int((t / 0.9).rounded(.down))
        if start(k) > t { k -= 1 }
        let begin = start(k)
        let u = PipCurve.ease(PipCurve.part(t, begin, begin + 0.08))
        let from = spot(k - 1)
        let to = spot(k)
        return PipGaze(x: PipCurve.mix(from.x, to.x, u), y: PipCurve.mix(from.y, to.y, u))
    }

    /// Where a held or falling Pip's shadow lies, and where he comes down.
    static func groundBelow(_ feet: HomePoint) -> Double {
        switch HomeGround.region(x: feet.x, y: feet.y) {
        case .vanFloor:
            return HomeGround.floorLanding(x: feet.x, y: feet.y).y
        case .maple, .open:
            if let found = HomeGround.perch(x: feet.x, y: feet.y) { return found.spot.y }
            return feet.y >= HomeGround.grassBack(x: feet.x) ? feet.y : HomeGround.landing(x: feet.x)
        }
    }

    /// Let go: from where he was let go to his spot. In the maple he clings, climbs down to the trunk's foot and leaps
    /// to the grass; in the air he falls and lands with a bump and a shake of his head; then he runs along the front
    /// of the grass, hops onto the bench and back to where he stands. Inside the van he drops onto the floor and runs
    /// to his spot. On the bench, the worktop or a crate on the roof he lands and waits where he was put, then jumps
    /// down. Inside the van he comes down beside the sleeping cat. His body moves as spec
    /// `2026-11-30-pip-alive-design.md` §2.4 says, with follow-through.
    public struct Return: Sendable, Equatable {
        fileprivate let legs: [PipLeg]
        public let seconds: Double
        /// His faces on the way.
        let faces: PipFaceTrack
        /// When a face on the way has his eyes shut.
        private let shut: [Shut]
        /// How long he takes to get down to where he sets off home from (on the trunk, a perch, in the air), and that
        /// place's height in the picture.
        private let downSeconds: Double
        private let downTo: Double
        /// When he is back at his spot and has turned round to the ladle: he settles, and takes hold of it.
        private let homeAt: Double

        public init(x: Double, y: Double, facesLeft: Bool) {
            let drop = HomeGround.clamp(x: x, y: y)
            var legs: [PipLeg] = []
            var facing = facesLeft
            var at = drop
            switch HomeGround.region(x: drop.x, y: drop.y) {
            case .maple:
                legs.append(PipLeg(.cling(at), seconds: 0.35, facesLeft: facing))
                let line = HomeGround.trunkLine
                let top = line[0].y
                var foot = line[line.count - 1]
                if drop.y < foot.y {
                    // Onto the trunk at his own height (at its fork if he is above it), then down it.
                    let entryY = max(top, drop.y)
                    let entry = HomePoint(Self.trunkX(at: entryY), entryY)
                    let climb = [drop, entry] + line.filter { $0.y > entryY }
                    legs.append(contentsOf: PipLeg.along(climb, pace: 380, stride: 70, kind: .climb, facing: &facing))
                } else {
                    // Below where the bark shows he leaps from where he is.
                    foot = drop
                }
                // He turns to face the way he leaps, as he does off a perch.
                if abs(HomeGround.leapTo.x - foot.x) > 2 { facing = HomeGround.leapTo.x < foot.x }
                let leap = max(0.45, sqrt(max(0, HomeGround.leapTo.y - foot.y) / 1800))
                legs.append(PipLeg(.leap(from: foot, to: HomeGround.leapTo), seconds: leap, facesLeft: facing))
                legs.append(PipLeg(.land(HomeGround.leapTo, hard: true), seconds: 0.5, facesLeft: facing))
                at = HomeGround.leapTo
            case .vanFloor:
                // Beside the sleeping cat, never on her; never on the door's edge or the wall's.
                let spot = HomeGround.floorLanding(x: drop.x, y: drop.y)
                Self.comeDown(from: drop, to: spot, facing: &facing, into: &legs)
                at = spot
            case .open:
                if let found = HomeGround.perch(x: drop.x, y: drop.y) {
                    // Something solid: he comes down on it, waits a moment where he was put, then jumps down.
                    Self.comeDown(from: drop, to: found.spot, facing: &facing, into: &legs)
                    legs.append(PipLeg(.stay(found.spot), seconds: 0.5, facesLeft: facing))
                    let off = found.perch.off
                    if abs(off.x - found.spot.x) > 2 { facing = off.x < found.spot.x }
                    if found.perch.leaps {
                        let seconds = max(0.45, sqrt(max(0, off.y - found.spot.y) / 1800))
                        legs.append(PipLeg(.leap(from: found.spot, to: off), seconds: seconds, facesLeft: facing))
                        legs.append(PipLeg(.land(off, hard: true), seconds: 0.5, facesLeft: facing))
                    } else {
                        legs.append(PipLeg(.hop(from: found.spot, to: off, height: 50), seconds: 0.42, facesLeft: facing))
                    }
                    at = off
                } else {
                    let spot = HomePoint(drop.x, groundBelow(drop))
                    Self.comeDown(from: drop, to: spot, facing: &facing, into: &legs)
                    at = spot
                }
            }
            let stand = HomePoint(PipHome.standX, PipHome.standY)
            downSeconds = legs.reduce(0) { $0 + $1.seconds }
            downTo = at.y
            // (From the bench he has hopped straight to his spot.)
            if at != stand {
                let route = HomeGround.routeHome(from: at)
                legs.append(contentsOf: PipLeg.along(route, pace: 520, stride: 110, kind: .run, facing: &facing))
                if route.last == HomeGround.doormat {
                    let bench = HomePoint(PipHome.benchX, PipHome.benchY)
                    legs.append(PipLeg(.hop(from: HomeGround.doormat, to: bench, height: 55), seconds: 0.4, facesLeft: facing))
                    legs.append(PipLeg(.hop(from: bench, to: stand, height: 50), seconds: 0.42, facesLeft: true))
                }
            }
            homeAt = legs.reduce(0) { $0 + $1.seconds }
            legs.append(PipLeg(.settle, seconds: 0.25, facesLeft: false))
            legs = PipLeg.withoutBriefTurns(legs, facingLeft: facesLeft)
            self.legs = legs
            seconds = legs.reduce(0) { $0 + $1.seconds }
            let faces = Self.faces(along: legs)
            self.faces = faces
            shut = faces.keys.indices.filter { faces.keys[$0].face.eyesClosed }.map { index in
                Shut(from: faces.keys[index].time, to: index + 1 < faces.keys.count ? faces.keys[index + 1].time : .infinity)
            }
        }

        private struct Shut: Sendable, Equatable {
            let from: Double
            let to: Double
        }

        /// Down from where he was let go to `spot`, where he can stand: a fall (across too, when straight below is
        /// the cat or an edge), or a hop across when he is already at its height or a little under it.
        private static func comeDown(from drop: HomePoint, to spot: HomePoint, facing: inout Bool, into legs: inout [PipLeg]) {
            let height = spot.y - drop.y
            let across = abs(spot.x - drop.x)
            if across > 2 { facing = spot.x < drop.x }
            let cat = HomeGround.cat
            if drop.x <= cat.right, spot.x > cat.right, drop.y > cat.top - 80 {
                // Let go on the sleeping cat, beside her or low over her: he springs up and over her, his feet 20 px
                // clear of her from where he reaches her to where he leaves her (soon after he sets off, if he was on
                // her), as high as he needs to and as long as that takes.
                func clearing(_ x: Double) -> Double {
                    let u = min(0.85, max(0.15, (x - drop.x) / (spot.x - drop.x)))
                    return (drop.y + (spot.y - drop.y) * u - (cat.top - 20)) / (4 * u * (1 - u))
                }
                let up = max(45, clearing(cat.left), clearing(cat.right))
                let seconds = max(0.36, sqrt(8 * up / gravity))
                legs.append(PipLeg(.hop(from: drop, to: spot, height: up), seconds: seconds, facesLeft: facing))
                legs.append(PipLeg(.land(spot, hard: false), seconds: 0.18, facesLeft: facing))
            } else if height > 40 || (height > 1 && across <= 2) {
                let hard = height > 40
                // However little he comes down to the side, he comes down that way: straight down, he would jump across as
                // he landed, and on a short drop his tail would flick at it.
                if across > 0 {
                    let seconds = max(fallSeconds(height), across / 900)
                    legs.append(PipLeg(.drop(from: drop, to: spot), seconds: seconds, facesLeft: facing))
                } else {
                    legs.append(PipLeg(.fall(x: drop.x, from: drop.y, to: spot.y), seconds: fallSeconds(height), facesLeft: facing))
                }
                legs.append(PipLeg(.land(spot, hard: hard), seconds: hard ? 0.5 : 0.18, facesLeft: facing))
            } else if across > 2 || abs(height) > 1 {
                legs.append(PipLeg(.hop(from: drop, to: spot, height: 45), seconds: 0.36, facesLeft: facing))
                legs.append(PipLeg(.land(spot, hard: false), seconds: 0.18, facesLeft: facing))
            } else {
                legs.append(PipLeg(.land(spot, hard: false), seconds: 0.18, facesLeft: facing))
            }
        }

        /// Where his feet are: on the ground, or up in the air or the maple.
        public func feet(at time: Double) -> HomePoint {
            let pose = rawPose(at: time)
            return HomePoint(pose.x, pose.y - pose.lift)
        }

        /// The raw pose with follow-through. Until he sets off home his follow-through reads how high his feet are
        /// rather than how far he is off the ground below: on the trunk or a perch his feet are where he stands, and in
        /// a leap the grass is, so going from one to the other is not a jump of hundreds of px in a frame.
        public func scene(at time: Double) -> PipScene {
            guard time.isFinite, time < seconds else { return .rest }
            var pose = rawPose(at: max(0, time))
            let moved = PipFollow.pose(at: max(0, time), since: 0, until: seconds) { t in
                // Without his face: over 200 moments of the move are read for each frame, and none of them needs it.
                var raw = moves(at: t)
                if t < downSeconds { raw.lift = downTo - (raw.y - raw.lift) }
                return raw
            }
            let face = pose.body.face
            pose.body = moved.body
            pose.body.face = face
            pose.stretchX = moved.stretchX
            pose.stretchY = moved.stretchY
            // His paws hang all the way, as they do while he is held. He takes hold of the ladle as he settles, once he
            // has turned round to it.
            return PipScene(pose: pose, letGo: 1 - PipCurve.ease(PipCurve.part(time, homeAt, homeAt + 0.2)))
        }

        /// The way's moves as designed, before follow-through, with his face.
        func rawPose(at time: Double) -> PipHomePose {
            var pose = moves(at: time)
            if time.isFinite, time < seconds { pose.body.face = faces.mix(at: max(0, time)) }
            return pose
        }

        /// The way's moves as designed, without his face.
        private func moves(at time: Double) -> PipHomePose {
            guard time.isFinite, time < seconds else { return .rest }
            var t = max(0, time)
            var pose = PipHomePose.rest
            for leg in legs {
                if t < leg.seconds {
                    pose = leg.pose(at: t)
                    break
                }
                t -= leg.seconds
            }
            let open = eyesOpen(at: max(0, time))
            pose.body.gaze = PipGaze(x: pose.body.gaze.x * open, y: pose.body.gaze.y * open)
            return pose
        }

        /// 0 while a face on the way has his eyes shut, when he looks nowhere: they come home just before they shut and
        /// look out again once they open, as on his walks (spec §9: he never looks round with his eyes shut).
        private func eyesOpen(at time: Double) -> Double {
            var open = 1.0
            for closed in shut {
                open *= 1 - PipCurve.ease(PipCurve.part(time, closed.from - 0.1, closed.from))
                    * (1 - PipCurve.ease(PipCurve.part(time, closed.to + 0.05, closed.to + 0.15)))
            }
            return open
        }

        /// His faces on the way (spec §2.4, §2.7): surprised hanging on in the maple, then oops; focused climbing
        /// down and running; surprised falling; oops after a hard landing; happy when set down softly; and happy over
        /// his last hop home. A face that tells what happened (oops, the soft landing's smile) stays on for `linger`
        /// before he gets on with it. A face that would show for less than `hold` is left out, and each change comes
        /// at least `hold` after the one before, so set down beside his spot his face never flickers.
        private static func faces(along legs: [PipLeg]) -> PipFaceTrack {
            let hold = 0.35
            let linger = 0.6
            // What each leg asks for, in time order: asking for a face before one already asked for drops that one.
            var wanted: [(time: Double, face: PipFace)] = []
            func want(_ time: Double, _ face: PipFace) {
                while let last = wanted.last, last.time > time { wanted.removeLast() }
                wanted.append((time, face))
            }
            var earliest = 0.0
            var clock = 0.0
            for (index, leg) in legs.enumerated() {
                switch leg.kind {
                case .cling:
                    want(clock, .surprised)
                    want(clock + leg.seconds, .oops)
                    earliest = clock + leg.seconds + linger
                case .fall, .drop:
                    want(clock, .surprised)
                case let .land(_, hard):
                    want(clock, hard ? .oops : .happy)
                    earliest = clock + linger
                case let .go(_, _, gait, _, _, _, _):
                    want(max(clock, earliest), gait == .walk ? .content : .focused)
                case .hop:
                    if index == legs.count - 2 { want(clock, .happy) }
                case .settle:
                    want(clock, .happy)
                case .leap, .stay:
                    break
                }
                clock += leg.seconds
            }
            var keys: [(time: Double, face: PipFace)] = []
            for (index, next) in wanted.enumerated() {
                if keys.last?.face == next.face { continue }
                let time = keys.last.map { max(next.time, $0.time + hold) } ?? next.time
                let until = wanted[(index + 1)...].first { $0.face != next.face }?.time
                if let until, until - time < hold - 1e-9 { continue }
                keys.append((time, next.face))
            }
            // He wears the first face from the moment he is let go.
            if !keys.isEmpty { keys[0].time = 0 }
            return PipFaceTrack(keys)
        }

        /// The trunk line's x at height `y`.
        private static func trunkX(at y: Double) -> Double {
            let line = HomeGround.trunkLine
            for (a, b) in zip(line, line.dropFirst()) where y <= b.y {
                return a.x + (b.x - a.x) * (y - a.y) / (b.y - a.y)
            }
            return line[line.count - 1].x
        }

        /// Falling from rest: quicker and quicker, but never faster than 3000 px a second.
        fileprivate static let gravity = 3000.0
        fileprivate static let fastest = 3000.0

        private static func fallSeconds(_ distance: Double) -> Double {
            let speeding = fastest * fastest / (2 * gravity)
            return distance <= speeding ? sqrt(2 * distance / gravity) : fastest / gravity + (distance - speeding) / fastest
        }

        fileprivate static func fallen(after time: Double) -> Double {
            let speeding = fastest / gravity
            return time <= speeding ? 0.5 * gravity * time * time : 0.5 * gravity * speeding * speeding + fastest * (time - speeding)
        }
    }
}

/// One stretch of Pip's way at home: getting home once let go (`PipCarry.Return`), and the films (`VanFilm`).
struct PipLeg: Sendable, Equatable {
    enum Gait: Sendable, Equatable { case climb, run, walk }

    enum Kind: Sendable, Equatable {
        /// Holding on in the maple where he was let go, a little wobbly.
        case cling(HomePoint)
        /// Straight down from the air, feet tucked.
        case fall(x: Double, from: Double, to: Double)
        /// Down and across from the air to somewhere he can stand, when what is straight below is no place to.
        case drop(from: HomePoint, to: HomePoint)
        /// Standing a moment on something he was put on, looking down at where he will jump.
        case stay(HomePoint)
        /// Down: a squash, and for a hard landing a shake of his head.
        case land(HomePoint, hard: Bool)
        /// From the foot of the trunk down to the grass.
        case leap(from: HomePoint, to: HomePoint)
        /// Climbing, running or walking from one point to the next. `startDistance` keeps his steps going from the leg
        /// before, and `total` is the whole way's length, so he eases into and out of the whole way, not each leg.
        case go(from: HomePoint, to: HomePoint, gait: Gait, stride: Double, startDistance: Double, length: Double, total: Double)
        case hop(from: HomePoint, to: HomePoint, height: Double)
        /// Back at his spot: a little squash as he settles.
        case settle
    }

    let kind: Kind
    let seconds: Double
    private(set) var facesLeft: Bool
    /// For a climb, the whole way it is part of, so he can look round its corners before he reaches them.
    var way: [HomePoint] = []

    init(_ kind: Kind, seconds: Double, facesLeft: Bool) {
        self.kind = kind
        self.seconds = seconds
        self.facesLeft = facesLeft
    }

    /// One leg per stretch of a way, at a steady pace, facing the way he goes.
    static func along(_ points: [HomePoint], pace: Double, stride: Double, kind: Gait, facing: inout Bool) -> [PipLeg] {
        let total = zip(points, points.dropFirst()).reduce(0.0) { sum, pair in
            let length = hypot(pair.1.x - pair.0.x, pair.1.y - pair.0.y)
            return length > 0.5 ? sum + length : sum
        }
        var legs: [PipLeg] = []
        var travelled = 0.0
        for (a, b) in zip(points, points.dropFirst()) {
            let length = hypot(b.x - a.x, b.y - a.y)
            guard length > 0.5 else { continue }
            if abs(b.x - a.x) > 2 { facing = b.x < a.x }
            var leg = PipLeg(
                .go(from: a, to: b, gait: kind, stride: stride, startDistance: travelled, length: length, total: total),
                seconds: length / pace, facesLeft: facing
            )
            if kind == .climb { leg.way = points }
            legs.append(leg)
            travelled += length
        }
        return legs
    }

    /// `legs`, from facing the way he was, without the turns that would be over in less than `briefest`: the whole of
    /// him is mirrored as he turns, so there and straight back again is a flicker. For that long he goes on facing as he
    /// did, even if it means a short slide backward (up to 0.19 s and about 85 px).
    static func withoutBriefTurns(_ legs: [PipLeg], facingLeft: Bool, briefest: Double = 0.2) -> [PipLeg] {
        var legs = legs
        var facing = facingLeft
        var index = 0
        while index < legs.count {
            let turned = legs[index...].prefix { $0.facesLeft != facing }
            if turned.isEmpty {
                index += 1
            } else if turned.reduce(0, { $0 + $1.seconds }) < briefest {
                for brief in turned.indices { legs[brief].facesLeft = facing }
                index = turned.endIndex
            } else {
                facing.toggle()
                index = turned.endIndex
            }
        }
        return legs
    }

    /// How much of `way` is downward around `distance` along it, read from `reach` px before it to `reach` px after
    /// it: across a corner it changes over `2 reach` px rather than at once.
    static func downward(_ way: [HomePoint], at distance: Double, reach: Double = 20) -> Double {
        let total = zip(way, way.dropFirst()).reduce(0.0) { sum, pair in
            let length = hypot(pair.1.x - pair.0.x, pair.1.y - pair.0.y)
            return length > 0.5 ? sum + length : sum
        }
        let from = min(max(0, distance - reach), max(0, total - 2 * reach))
        let to = min(total, from + 2 * reach)
        guard to - from > 0.5 else { return 0 }
        return (height(way, at: to) - height(way, at: from)) / (to - from)
    }

    /// How far down the picture `way` is, `distance` px along it.
    private static func height(_ way: [HomePoint], at distance: Double) -> Double {
        var left = distance
        for (a, b) in zip(way, way.dropFirst()) {
            let length = hypot(b.x - a.x, b.y - a.y)
            guard length > 0.5 else { continue }
            if left <= length { return a.y + (b.y - a.y) * left / length }
            left -= length
        }
        return way.last?.y ?? 0
    }

    /// Where he is `t` seconds into the leg, and how his body goes (spec `2026-11-30-pip-alive-design.md` §2.4, §2.7).
    /// Every kind of move starts and ends with his arms, ears and squash at rest, so one leg hands to the next without
    /// a jump; `PipFollow` adds the swing on top. He never tips over as a whole.
    func pose(at t: Double) -> PipHomePose {
        let u = min(1, max(0, t / seconds))
        let degree = PipCurve.degree
        var pose: PipHomePose
        switch kind {
        case let .cling(spot):
            // Hanging on with his arms up and his feet kicking, looking down, his head a little wobbly. His arms go
            // up as he grabs hold and ease down as he sets off, so the climb takes over without a jump.
            pose = PipHomePose(x: spot.x, y: spot.y)
            pose.shadow = 0
            pose.feet = PipFeet.kicking(at: t)
            let holding = PipCurve.window(t, 0, seconds, edge: 0.1)
            pose.body.nearArm = -22 * degree * holding
            pose.body.farArm = -22 * degree * holding
            pose.body.head = holding * (5 * degree + 3 * degree * sin(2 * .pi * 2 * u) * (1 - u))
            pose.body.gaze = PipGaze(x: 0.1, y: 0.85)
        case let .fall(x, from, to):
            pose = PipHomePose(x: x, y: to)
            pose.lift = max(0, to - (from + PipCarry.Return.fallen(after: t)))
            pose.feet = PipFeet.tucked
            Self.falling(&pose, t: t, seconds: seconds)
        case let .drop(from, to):
            // Down and across, quicker as he goes.
            pose = PipHomePose(x: from.x + (to.x - from.x) * u, y: to.y)
            pose.lift = max(0, (to.y - from.y) * (1 - u * u))
            pose.feet = PipFeet.tucked
            Self.falling(&pose, t: t, seconds: seconds)
        case let .stay(spot):
            // Where he was put: he looks down at where he will jump, and crouches for it at the end.
            pose = PipHomePose(x: spot.x, y: spot.y)
            let looking = PipCurve.window(t, 0, seconds, edge: 0.12)
            pose.body.gaze = PipGaze(x: 0.3 * looking, y: 0.6 * looking)
            pose.body.head = 4 * degree * looking
            let crouch = min(1, max(0, (t - (seconds - 0.15)) / 0.15))
            pose.stretchY = 1 - 0.06 * sin(.pi * crouch)
            pose.stretchX = 1 + 0.035 * sin(.pi * crouch)
        case let .land(spot, hard):
            pose = PipHomePose(x: spot.x, y: spot.y)
            if hard {
                if t < 0.2 {
                    let squash = t / 0.2
                    pose.stretchY = 1 - 0.14 * sin(.pi * squash)
                    pose.stretchX = 1 + 0.08 * sin(.pi * squash)
                } else {
                    // A quick shake of his head, dying away, his ears flapping behind it. It starts over a few frames,
                    // so his head doesn't set off at full speed.
                    let w = (t - 0.2) / max(0.01, seconds - 0.2)
                    let start = PipCurve.ease((t - 0.2) / 0.05)
                    pose.body.head = 7 * degree * sin(2 * .pi * 6 * (t - 0.2)) * (1 - w) * start
                }
            } else {
                pose.stretchY = 1 - 0.06 * sin(.pi * u)
                pose.stretchX = 1 + 0.035 * sin(.pi * u)
            }
        case let .leap(from, to):
            // Off the trunk and down, quicker as he goes: never back up it. Upright, with his arms out and ears up.
            pose = PipHomePose(x: to.x, y: to.y)
            let x = from.x + (to.x - from.x) * u
            let y = from.y + (to.y - from.y) * u * u
            pose.x = x
            pose.lift = to.y - y
            pose.y = to.y
            pose.feet = PipFeet.tucked
            pose.shadow = u
            // Out and back smoothly, so his arms and ears leave and rejoin the moves either side without a jolt.
            let out = PipCurve.bump(u) * PipCurve.bump(u)
            pose.body.nearArm = -18 * degree * out
            pose.body.farArm = -18 * degree * out
            pose.body.nearEar = 10 * degree * out
            pose.body.farEar = -10 * degree * out
            pose.body.gaze = PipGaze(x: 0.3, y: 0.6)
        case let .go(from, to, gait, stride, startDistance, length, total):
            pose = PipHomePose(x: from.x + (to.x - from.x) * u, y: from.y + (to.y - from.y) * u)
            let distance = startDistance + length * u
            let phase = distance / stride
            pose.feet = PipFeet.stepping(phase: phase)
            switch gait {
            case .climb:
                pose.shadow = 0
                // Round a corner of the way he turns his head over a few frames, not in one.
                let down = way.count > 1 ? Self.downward(way, at: distance) : length > 0 ? (to.y - from.y) / length : 0
                // On a climb too short for a full reach he reaches less far, or his arms would snap up and down again.
                let reach = min(1, total / 120)
                PipGaits.climb(&pose, phase: phase, down: down, ramp: reach * Self.ramp(distance, total, over: 50))
            case .run:
                // Over most of a stride, so his pumping arm swings up into it rather than jerking.
                PipGaits.run(&pose, phase: phase, ramp: Self.ramp(distance, total, over: 70))
            case .walk:
                // Upright and unhurried, a small bob with each step.
                let pace = length / max(seconds, 0.001)
                let stepSeconds = stride / 2 / max(pace, 1)
                PipGaits.walk(&pose, steps: 2 * phase, stepSeconds: stepSeconds, steady: Self.ramp(distance, total, over: 30), bob: 3)
            }
        case let .hop(from, to, height):
            pose = PipHomePose(x: from.x + (to.x - from.x) * u, y: from.y + (to.y - from.y) * u)
            let arc = 4 * u * (1 - u)
            pose.lift = height * arc
            pose.stretchY = 1 + 0.05 * arc
            pose.stretchX = 1 - 0.03 * arc
            pose.feet = PipFeet.scaled(PipFeet.tucked, by: 1.6 * arc)
            // His paws come up and go down again smoothly, so one hop hands to the next without a jolt.
            pose.body.nearArm = -8 * degree * arc * arc
            pose.body.farArm = -8 * degree * arc * arc
        case .settle:
            pose = .rest
            pose.stretchY = 1 - 0.06 * sin(.pi * u)
            pose.stretchX = 1 + 0.035 * sin(.pi * u)
        }
        pose.facesLeft = facesLeft
        return pose
    }

    /// 0 at either end of a way `total` long, easing up to 1 over `over` pixels.
    private static func ramp(_ distance: Double, _ total: Double, over: Double) -> Double {
        PipCurve.ease(distance / over) * PipCurve.ease((total - distance) / over)
    }

    /// A falling body, feet first: arms up, ears trailing up, stretched a little, looking down at where he'll land.
    /// It eases in over the fall's first moment and out over its last, so the legs either side meet it at rest. A short
    /// drop has less of it, and one of a few px, over in a frame or two, next to none: he would only twitch.
    private static func falling(_ pose: inout PipHomePose, t: Double, seconds: Double) {
        let degree = PipCurve.degree
        let part = min(1, seconds / 0.3)
        let most = min(part, PipCurve.smoother(part))
        let held = PipCurve.window(t, 0, seconds, edge: min(0.12, seconds / 2)) * most
        pose.stretchY = 1 + 0.05 * held
        pose.stretchX = 1 - 0.03 * held
        pose.body.nearArm = -20 * degree * held
        pose.body.farArm = -20 * degree * held
        pose.body.nearEar = 10 * degree * held
        pose.body.farEar = -10 * degree * held
        pose.body.gaze = PipGaze(x: 0.2, y: 0.7)
    }
}
