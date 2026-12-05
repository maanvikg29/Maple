import Foundation

/// Pip picked up at home, and let go (the owner, 29 Nov 2026: "pick up pip and drag him anywhere even on the tree … he
/// returns to his main spot … rushes there with his cute legs"). Pure: the same moment is always the same frame.
public enum PipCarry {
    /// Held: his feet are at `feet…` (the caller keeps them under the finger), kicking, and his paws hang; his shadow
    /// stays on what is below him.
    /// `size` is his size when picked up (smaller in the leaf basket): he grows back to his own over a moment.
    public static func held(feetX: Double, feetY: Double, facesLeft: Bool, time: Double, size: Double = 1) -> PipScene {
        let feet = HomeGround.clamp(x: feetX, y: feetY)
        let ground = groundBelow(feet)
        var pose = PipHomePose(x: feet.x, y: max(feet.y, ground))
        pose.lift = pose.y - feet.y
        pose.facesLeft = facesLeft
        let t = time.isFinite ? time : 0
        // Upright: he never tips or swings (the owner, 29 Nov 2026: "remove pip doing rotation"). Not frozen either: he
        // wriggles in time with his kicks, his tail swishes and his ear flicks.
        let wriggle = sin(2 * .pi * t / (2 * PipFeet.kickPeriod))
        pose.stretchY = 1.04 + 0.022 * wriggle
        pose.stretchX = 0.98 - 0.012 * wriggle
        pose.body.tail = 0.04 * sin(2 * .pi * t / 0.8)
        let flick = (t / 1.3 - (t / 1.3).rounded(.down)) / 0.15
        pose.body.farEar = flick < 1 ? 0.12 * sin(.pi * flick) : 0
        pose.feet = PipFeet.kicking(at: t)
        pose.shadow = 0.6 * max(0.3, 1 - pose.lift / 1500)
        let from = size.isFinite && size > 0 ? size : 1
        pose.size = 1 + (from - 1) * exp(-max(0, t) / 0.2)
        return PipScene(pose: pose, isHeld: true)
    }

    /// Where a held or falling Pip's shadow lies, and where he comes down.
    static func groundBelow(_ feet: HomePoint) -> Double {
        switch HomeGround.region(x: feet.x, y: feet.y) {
        case .vanFloor:
            return min(HomeGround.floor(x: feet.x), max(feet.y, HomeGround.floorBack))
        case .maple, .open:
            return feet.y >= HomeGround.grassBack(x: feet.x) ? feet.y : HomeGround.landing(x: feet.x)
        }
    }

    /// Let go: from where he was let go to his spot. In the maple he clings, climbs down to the trunk's foot and leaps
    /// to the grass; in the air he falls and lands with a bump and a shake; then he runs along the front of the grass,
    /// hops onto the bench and back to where he stands. Inside the van he drops onto the floor and runs to his spot.
    public struct Return: Sendable, Equatable {
        fileprivate let legs: [PipLeg]
        public let seconds: Double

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
                let foot = line[line.count - 1]
                // Onto the trunk at his own height (at its fork if he is above it), then down it.
                let entryY = min(foot.y, max(top, drop.y))
                let entry = HomePoint(Self.trunkX(at: entryY), entryY)
                let climb = [drop, entry] + line.filter { $0.y > entryY }
                legs.append(contentsOf: PipLeg.along(climb, pace: 380, stride: 70, kind: .climb, facing: &facing))
                legs.append(PipLeg(.leap(from: foot, to: HomeGround.leapTo), seconds: 0.62, facesLeft: facing))
                legs.append(PipLeg(.land(HomeGround.leapTo, hard: true), seconds: 0.5, facesLeft: facing))
                at = HomeGround.leapTo
            case .vanFloor, .open:
                let ground = groundBelow(drop)
                if ground - drop.y > 1 {
                    legs.append(PipLeg(.fall(x: drop.x, from: drop.y, to: ground), seconds: Self.fallSeconds(ground - drop.y), facesLeft: facing))
                    legs.append(PipLeg(.land(HomePoint(drop.x, ground), hard: ground - drop.y > 40), seconds: ground - drop.y > 40 ? 0.5 : 0.18, facesLeft: facing))
                } else {
                    legs.append(PipLeg(.land(drop, hard: false), seconds: 0.18, facesLeft: facing))
                }
                at = HomePoint(drop.x, ground)
            }
            let route = HomeGround.routeHome(from: at)
            legs.append(contentsOf: PipLeg.along(route, pace: 520, stride: 110, kind: .run, facing: &facing))
            let stand = HomePoint(PipHome.standX, PipHome.standY)
            if route.last == HomeGround.doormat {
                let bench = HomePoint(PipHome.benchX, PipHome.benchY)
                legs.append(PipLeg(.hop(from: HomeGround.doormat, to: bench, height: 55), seconds: 0.4, facesLeft: facing))
                legs.append(PipLeg(.hop(from: bench, to: stand, height: 50), seconds: 0.42, facesLeft: true))
            }
            legs.append(PipLeg(.settle, seconds: 0.25, facesLeft: false))
            self.legs = legs
            seconds = legs.reduce(0) { $0 + $1.seconds }
        }

        /// Where his feet are: on the ground, or up in the air or the maple.
        public func feet(at time: Double) -> HomePoint {
            let pose = scene(at: time).pose
            return HomePoint(pose.x, pose.y - pose.lift)
        }

        public func scene(at time: Double) -> PipScene {
            guard time.isFinite, time < seconds else { return .rest }
            var t = max(0, time)
            for leg in legs {
                if t < leg.seconds { return PipScene(pose: leg.pose(at: t)) }
                t -= leg.seconds
            }
            return .rest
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
        /// Down: a squash, and for a hard landing a shake of himself.
        case land(HomePoint, hard: Bool)
        /// From the foot of the trunk down to the grass.
        case leap(from: HomePoint, to: HomePoint)
        /// Climbing or running from one point to the next; `startDistance` keeps his steps going from the leg before.
        case go(from: HomePoint, to: HomePoint, gait: Gait, stride: Double, startDistance: Double, length: Double)
        case hop(from: HomePoint, to: HomePoint, height: Double)
        /// Back at his spot: a little squash as he settles.
        case settle
    }

    let kind: Kind
    let seconds: Double
    let facesLeft: Bool

    init(_ kind: Kind, seconds: Double, facesLeft: Bool) {
        self.kind = kind
        self.seconds = seconds
        self.facesLeft = facesLeft
    }

    /// One leg per stretch of a way, at a steady pace, facing the way he goes.
    static func along(_ points: [HomePoint], pace: Double, stride: Double, kind: Gait, facing: inout Bool) -> [PipLeg] {
        var legs: [PipLeg] = []
        var travelled = 0.0
        for (a, b) in zip(points, points.dropFirst()) {
            let length = hypot(b.x - a.x, b.y - a.y)
            guard length > 0.5 else { continue }
            if abs(b.x - a.x) > 2 { facing = b.x < a.x }
            legs.append(PipLeg(.go(from: a, to: b, gait: kind, stride: stride, startDistance: travelled, length: length), seconds: length / pace, facesLeft: facing))
            travelled += length
        }
        return legs
    }

    /// Where he is `t` seconds into the leg.
    func pose(at t: Double) -> PipHomePose {
        let u = min(1, max(0, t / seconds))
        var pose: PipHomePose
        switch kind {
        case let .cling(spot):
            pose = PipHomePose(x: spot.x, y: spot.y)
            pose.turn = 0.08 * sin(2 * .pi * 2 * u) * (1 - u)
            pose.shadow = 0
        case let .fall(x, from, to):
            pose = PipHomePose(x: x, y: to)
            pose.lift = max(0, to - (from + PipCarry.Return.fallen(after: t)))
            pose.feet = PipFeet.tucked
            pose.stretchY = 1.05
            pose.stretchX = 0.97
        case let .land(spot, hard):
            pose = PipHomePose(x: spot.x, y: spot.y)
            if hard {
                let squash = min(1, t / 0.2)
                if t < 0.2 {
                    pose.stretchY = 1 - 0.14 * sin(.pi * squash)
                    pose.stretchX = 1 + 0.08 * sin(.pi * squash)
                } else {
                    // A shake of himself, dying away.
                    let w = (t - 0.2) / max(0.01, seconds - 0.2)
                    pose.turn = 0.07 * sin(2 * .pi * 3 * w) * (1 - w)
                    pose.body.farEar = 0.1 * sin(2 * .pi * 3 * w) * (1 - w)
                }
            } else {
                pose.stretchY = 1 - 0.06 * sin(.pi * u)
                pose.stretchX = 1 + 0.035 * sin(.pi * u)
            }
        case let .leap(from, to):
            // Off the trunk and down, quicker as he goes: never back up it.
            pose = PipHomePose(x: to.x, y: to.y)
            let x = from.x + (to.x - from.x) * u
            let y = from.y + (to.y - from.y) * u * u
            pose.x = x
            pose.lift = to.y - y
            pose.y = to.y
            pose.feet = PipFeet.tucked
            pose.turn = -0.25 * sin(.pi * u)
            pose.shadow = u
        case let .go(from, to, gait, stride, startDistance, length):
            pose = PipHomePose(x: from.x + (to.x - from.x) * u, y: from.y + (to.y - from.y) * u)
            let distance = startDistance + length * u
            let phase = distance / stride
            pose.feet = PipFeet.stepping(phase: phase)
            switch gait {
            case .climb:
                pose.shadow = 0
                pose.turn = 0.05 * sin(2 * .pi * phase)
            case .run:
                // Leaning into it once he is off, bobbing with each step.
                pose.turn = (facesLeft ? -1 : 1) * 0.08 * min(1, distance / 50)
                pose.lift = 6 * abs(sin(2 * .pi * phase))
                pose.stretchY = 1 + 0.02 * abs(sin(2 * .pi * phase))
            case .walk:
                // Upright and unhurried, a small bob with each step.
                pose.turn = (facesLeft ? -1 : 1) * 0.025 * min(1, distance / 50)
                pose.lift = 3 * abs(sin(2 * .pi * phase))
                pose.stretchY = 1 + 0.01 * abs(sin(2 * .pi * phase))
            }
        case let .hop(from, to, height):
            pose = PipHomePose(x: from.x + (to.x - from.x) * u, y: from.y + (to.y - from.y) * u)
            let arc = 4 * u * (1 - u)
            pose.lift = height * arc
            pose.stretchY = 1 + 0.05 * arc
            pose.stretchX = 1 - 0.03 * arc
            pose.feet = PipFeet.scaled(PipFeet.tucked, by: 1.6 * arc)
        case .settle:
            pose = .rest
            pose.stretchY = 1 - 0.06 * sin(.pi * u)
            pose.stretchX = 1 + 0.035 * sin(.pi * u)
        }
        pose.facesLeft = facesLeft
        return pose
    }
}
