import Foundation

/// The playful things Pip does at home. Each is a little film: `scene(at:)` is its frame at a moment, and every one
/// begins and ends with him standing as the picture has him. His moves (`rawPose`) are worked out apart from what is
/// with him, so follow-through (`PipFollow`) can sample them cheaply. Pure.
public enum PipAct: String, CaseIterable, Sendable {
    /// Tapped: he hops and hearts pop.
    case hop
    /// Three leaves go round above his paws.
    case juggle
    /// He runs out and jumps for a falling leaf.
    case leafJump
    /// He yawns, nods off standing up and sleeps where he stands.
    case nap
    /// He leaps into the leaf basket and pops up with a leaf on his head.
    case basket
    /// He spins his ladle.
    case ladleTwirl
    /// Syrup was cooked, or a session finished: a happy dance.
    case dance
    /// He rakes the fallen leaves into a pile.
    case rake
    /// He hops out onto the grass and walks about it, stopping to look round.
    case stroll
    /// He walks along the van's floor to the cat, and back.
    case potter

    /// The ones he does by himself, now and then. The hop and the dance wait for their cue.
    public static let unprompted: [PipAct] = [.juggle, .leafJump, .nap, .basket, .ladleTwirl, .rake, .stroll, .potter]

    public var seconds: Double {
        switch self {
        case .hop: 1.4
        case .juggle: 4.6
        case .leafJump: 5.6
        case .nap: 14
        case .basket: 6.4
        case .ladleTwirl: 2.8
        case .dance: 3.4
        case .rake: 8.4
        case .stroll: Self.strollWalk.end + 1.15
        case .potter: Self.potterWalk.end + 0.25
        }
    }

    /// The nap can be cut short: from here on he is waking up.
    public var wakesAt: Double? {
        self == .nap ? seconds - 1.3 : nil
    }

    /// The frame at `time`: his pose (`pose(at:)`) and whatever is with him.
    public func scene(at time: Double) -> PipScene {
        guard time.isFinite, time > 0, time < seconds else { return .rest }
        let pose = self.pose(at: time)
        switch self {
        case .hop: return Self.hopScene(time, pose)
        case .juggle: return Self.juggleScene(time, pose)
        case .leafJump: return Self.leafJumpScene(time, pose)
        case .nap: return Self.napScene(time, pose)
        case .basket: return Self.basketScene(time, pose)
        case .ladleTwirl: return Self.ladleTwirlScene(time, pose)
        case .dance: return Self.danceScene(time, pose)
        case .rake: return Self.rakeScene(time, pose)
        case .stroll: return Self.strollScene(time, pose)
        case .potter: return Self.potterScene(time, pose)
        }
    }

    /// His pose at `time` without what is with him: the act's moves with follow-through. As the picture has him outside
    /// the act.
    public func pose(at time: Double) -> PipHomePose {
        guard time.isFinite, time > 0, time < seconds else { return .rest }
        return PipFollow.pose(at: time, since: 0, until: seconds) { rawPose(at: $0) }
    }

    /// The act's moves as designed, before follow-through, with his face. As the picture has him outside the act.
    func rawPose(at time: Double) -> PipHomePose {
        guard time.isFinite, time > 0, time < seconds else { return .rest }
        var pose: PipHomePose
        switch self {
        case .hop: pose = Self.hopPose(time)
        case .juggle: pose = Self.jugglePose(time)
        case .leafJump: pose = Self.leafJumpPose(time)
        case .nap: pose = Self.napPose(time)
        case .basket: pose = Self.basketPose(time)
        case .ladleTwirl: pose = Self.ladleTwirlPose(time)
        case .dance: pose = Self.dancePose(time)
        case .rake: pose = Self.rakePose(time)
        case .stroll: pose = Self.strollPose(time)
        case .potter: pose = Self.potterPose(time)
        }
        let track = faces
        if !track.keys.isEmpty { pose.body.face = track.mix(at: time) }
        return pose
    }

    /// His faces through the act (spec §2.5).
    var faces: PipFaceTrack {
        switch self {
        case .hop: Self.hopFaces
        case .juggle: Self.juggleFaces
        case .leafJump: Self.leafJumpFaces
        case .nap: Self.napFaces
        case .basket: Self.basketFaces
        case .ladleTwirl: Self.ladleTwirlFaces
        case .dance: Self.danceFaces
        case .rake: Self.rakeFaces
        case .stroll: Self.strollFaces
        case .potter: Self.potterFaces
        }
    }
}

// MARK: - The films

private typealias Spot = (x: Double, y: Double)

private let stand: Spot = (PipHome.standX, PipHome.standY)
private let bench: Spot = (PipHome.benchX, PipHome.benchY)

/// How far `t` is through the stretch from `from` to `to`: 0 before it, 1 after.
private func part(_ t: Double, _ from: Double, _ to: Double) -> Double {
    min(1, max(0, (t - from) / (to - from)))
}

/// Slow out of 0 and slow into 1.
private func ease(_ u: Double) -> Double {
    u * u * (3 - 2 * u)
}

private func mix(_ a: Double, _ b: Double, _ u: Double) -> Double {
    a + (b - a) * u
}

/// 0, up to 1 in the middle, 0 again: the height of a hop.
private func arc(_ u: Double) -> Double {
    4 * u * (1 - u)
}

/// 0, up to 1, 0 again, rounded: a squash, a nod.
private func bump(_ u: Double) -> Double {
    sin(.pi * u)
}

private func frac(_ value: Double) -> Double {
    value - value.rounded(.down)
}

/// How far he has let go of the ladle in the little crouch (0 to 0.12 s) before an act's first hop off his spot: his
/// paw is off it before his feet leave the floor.
private func leavingLadle(_ t: Double) -> Double {
    ease(part(t, 0, 0.12))
}

extension PipHomePose {
    /// Part-way through one hop between two spots.
    fileprivate mutating func hop(from: Spot, to: Spot, _ u: Double, height: Double) {
        x = mix(from.x, to.x, u)
        y = mix(from.y, to.y, u)
        lift = height * arc(u)
        stretchY = 1 + 0.05 * arc(u)
        stretchX = 1 - 0.03 * arc(u)
        // His feet tuck up as he leaves the ground and come down to meet it.
        feet = PipFeet.scaled(PipFeet.tucked, by: 1.6 * arc(u))
    }

    /// The squash of a landing, or the crouch before a jump.
    fileprivate mutating func squash(_ u: Double, by amount: Double = 0.09) {
        stretchY = 1 - amount * bump(u)
        stretchX = 1 + amount * 0.6 * bump(u)
    }
}

extension PipAct {
    // MARK: Hop

    /// Surprised by the tap, then happy as he lands.
    private static let hopFaces = PipFaceTrack([(time: 0, face: .surprised), (time: 0.66, face: .happy), (time: 1.15, face: .asDrawn)])

    /// Where the first heart is, from when it pops up at 0.22 s.
    private static func hopHeart(_ t: Double) -> Spot {
        let u = part(t, 0.22, 1.04)
        return (stand.x + 70 + 6 * sin(6 * u), stand.y - 215 - 75 * (1 - (1 - u) * (1 - u)))
    }

    private static func hopPose(_ t: Double) -> PipHomePose {
        let degree = PipCurve.degree
        var pose = PipHomePose.rest
        if t < 0.16 {
            // The crouch, with a little nod.
            pose.squash(part(t, 0, 0.16), by: 0.08)
            pose.body.head = 2 * degree * bump(part(t, 0, 0.16))
        } else if t < 0.66 {
            let u = part(t, 0.16, 0.66)
            pose.hop(from: stand, to: stand, u, height: 85)
            // His ears perk at the top, his arms come up a little, and he looks at the first heart as it pops up.
            pose.body.nearEar = 8 * degree * bump(part(u, 0.2, 0.9))
            pose.body.farEar = -8 * degree * bump(part(u, 0.2, 0.9))
            pose.body.nearArm = -10 * degree * bump(u)
            pose.body.farArm = -10 * degree * bump(u)
            pose.body.head = -3 * degree * bump(u)
            let heart = hopHeart(t)
            let dx = heart.x - pose.x
            let dy = heart.y - (pose.y - pose.lift - 182)
            let length = max(1, hypot(dx, dy))
            let looking = ease(part(t, 0.22, 0.34)) * (1 - ease(part(t, 0.56, 0.66)))
            pose.body.gaze = PipGaze(x: 0.9 * looking * dx / length, y: 0.9 * looking * dy / length)
        } else if t < 0.86 {
            pose.squash(part(t, 0.66, 0.86), by: 0.1)
        }
        return pose
    }

    private static func hopScene(_ t: Double, _ pose: PipHomePose) -> PipScene {
        var props: [PipProp] = []
        let places: [Spot] = [(70, -215), (-62, -235), (38, -275)]
        for (index, place) in places.enumerated() {
            let i = Double(index)
            let born = 0.22 + 0.16 * i
            let u = (t - born) / 0.82
            guard u > 0, u < 1 else { continue }
            let at: Spot = index == 0 ? hopHeart(t) : (stand.x + place.x + 6 * sin(6 * u + i), stand.y + place.y - 75 * (1 - (1 - u) * (1 - u)))
            props.append(PipProp(
                .heart, x: at.x, y: at.y,
                turn: 0.15 * sin(5 * u + i), size: (0.75 + 0.12 * i) * min(1, u / 0.18),
                opacity: min(1, u / 0.15) * (1 - ease(part(u, 0.55, 1)))
            ))
        }
        // His far paw lets go of the ladle at the end of his crouch, before his feet leave the ground, and takes hold
        // again once he has landed: going with his feet alone it came off and back in three frames.
        let free = ease(part(t, 0.1, 0.2)) * (1 - ease(part(t, 0.66, 0.8)))
        return PipScene(pose: pose, props: props, letGo: free)
    }

    // MARK: Dance

    /// Happy all through.
    private static let danceFaces = PipFaceTrack([(time: 0, face: .happy), (time: 3.05, face: .asDrawn)])

    private static func dancePose(_ t: Double) -> PipHomePose {
        let seconds = PipAct.dance.seconds
        let degree = PipCurve.degree
        var pose = PipHomePose.rest
        // His steps end a fifth of a second before his paw goes back to the ladle, so his feet are still by then.
        let swing = ease(part(t, 0, 0.3)) * (1 - ease(part(t, seconds - 0.65, seconds - 0.25)))
        // His body's moves settle a little before his steps do, so the springs have settled when he ends.
        let moves = ease(part(t, 0, 0.3)) * (1 - ease(part(t, seconds - 0.8, seconds - 0.4)))
        let beat = 2 * .pi * t / 0.7
        // His side steps and bounces, as before.
        pose.x = stand.x + 20 * swing * sin(beat)
        pose.lift = 16 * swing * abs(sin(beat))
        // He sways from the waist on the beat (a big moment), bops his head on each half beat, waves his near arm, flops
        // his ears and wags his tail.
        pose.body.chest = 3.8 * degree * moves * sin(beat)
        pose.body.head = 5 * degree * moves * sin(2 * beat)
        pose.body.nearArm = -moves * (12 * degree + 10 * degree * sin(2 * beat + 0.8))
        pose.body.nearEar = 5 * degree * moves * sin(2 * beat + 1.2)
        pose.body.farEar = -5 * degree * moves * sin(2 * beat + 1.2)
        pose.body.tail = 6 * degree * moves * sin(2 * beat)
        return pose
    }

    private static func danceScene(_ t: Double, _ pose: PipHomePose) -> PipScene {
        var props: [PipProp] = []
        let places: [Spot] = [(108, -230), (-150, -250), (92, -290)]
        for (index, place) in places.enumerated() {
            let i = Double(index)
            let u = (t - (0.3 + 0.85 * i)) / 1.3
            guard u > 0, u < 1 else { continue }
            props.append(PipProp(
                .note, x: stand.x + place.x + 10 * sin(5 * u + 2 * i), y: stand.y + place.y - 55 * u,
                turn: 0.2 * sin(4 * u + i), size: 0.8 + 0.15 * i,
                opacity: min(1, u / 0.15) * (1 - ease(part(u, 0.6, 1)))
            ))
        }
        // Both paws are for dancing: he lets go of the ladle before his first step and takes hold again after his
        // last. Left on the handle, his paw came off and on with every side step.
        let free = ease(part(t, 0, 0.2)) * (1 - ease(part(t, PipAct.dance.seconds - 0.25, PipAct.dance.seconds - 0.05)))
        return PipScene(pose: pose, props: props, letGo: free)
    }

    // MARK: Ladle

    /// Cheeky all through the twirl.
    private static let ladleTwirlFaces = PipFaceTrack([(time: 0, face: .cheeky), (time: 2.4, face: .asDrawn)])

    private static func ladleTwirlPose(_ t: Double) -> PipHomePose {
        let degree = PipCurve.degree
        var pose = PipHomePose.rest
        pose.lift = 14 * bump(part(t, 2.35, 2.7))
        // His head and eyes follow the ladle's bowl round (it hangs bowl down, and turns clockwise); his near paw keeps
        // time. His far paw turns it: his arm circles with the ladle, which goes where his paw goes.
        let busy = ease(part(t, 0.2, 0.4)) * (1 - ease(part(t, 2.2, 2.45)))
        let turn = ladleTurn(t)
        pose.body.farArm = 12 * degree * busy * sin(turn)
        pose.body.gaze = PipGaze(x: busy * (0.35 - 0.55 * sin(turn)), y: busy * 0.55 * cos(turn))
        pose.body.head = 5 * degree * busy * cos(ladleTurn(t - 0.15))
        pose.body.nearArm = -8 * degree * busy * (0.5 + 0.5 * sin(2 * .pi * t / 0.9))
        return pose
    }

    /// How far round the ladle has turned in his paw.
    private static func ladleTurn(_ t: Double) -> Double {
        4 * .pi * ease(part(t, 0.3, 2.3))
    }

    private static func ladleTwirlScene(_ t: Double, _ pose: PipHomePose) -> PipScene {
        PipScene(pose: pose, ladleTurn: ladleTurn(t))
    }

    // MARK: Juggle

    private static let juggleRound = 1.2
    /// How high a tossed leaf goes above his paws.
    private static let juggleArc = 190.0
    /// When each leaf is first and last tossed: one toss every 0.4 s from 0.8 s to 3.2 s, in the order 1, 0, 2.
    private static let juggleTosses: [(first: Double, last: Double)] = [(1.2, 2.4), (0.8, 3.2), (1.6, 2.8)]
    /// A toss is in the air for 0.6 of a round (0.72 s), then held in his far paw, passed back low, and held in his
    /// near paw until its next toss.
    private static let juggleAir = 0.6

    /// Focused while the leaves go round, happy as he finishes.
    private static let juggleFaces = PipFaceTrack([
        (time: 0, face: .asDrawn), (time: 0.2, face: .focused), (time: 3.9, face: .happy), (time: 4.35, face: .asDrawn),
    ])

    /// His arms and his breathing while he juggles, without his eyes and head: they follow a leaf, and the leaves are
    /// where these paws put them.
    private static func juggleReach(_ t: Double) -> PipHomePose {
        let degree = PipCurve.degree
        var pose = PipHomePose.rest
        let busy = ease(part(t, 0.2, 0.5)) * (1 - ease(part(t, 4.0, 4.3)))
        pose.stretchY = 1 + 0.015 * busy * sin(2 * .pi * t / (juggleRound / 3))
        // A third of a round is one toss. His near paw swings up to each toss, and his far paw up to each catch
        // 0.72 s later; neither swings when there is nothing to toss or catch. Each swing sets off and ends gently.
        let third = frac(t / (juggleRound / 3))
        if t > 0.6, t < 3.4 { pose.body.nearArm = -16 * degree * pow(bump(part(frac(third + 0.25), 0, 0.5)), 2) }
        if t > 1.4, t < 4.04 { pose.body.farArm = -10 * degree * pow(bump(part(frac(third - 0.55), 0, 0.5)), 2) }
        return pose
    }

    private static func jugglePose(_ t: Double) -> PipHomePose {
        let degree = PipCurve.degree
        var pose = juggleReach(t)
        // His eyes follow leaf 0 while he has it, and his head follows his eyes a moment later.
        let watching = ease(part(t, 0.95, 1.2)) * (1 - ease(part(t, 3.12, 3.4)))
        let eyes: Spot = (stand.x, stand.y - 182)
        // A leaf tossed up passes right in front of his eyes: there they ease across rather than flip.
        func toward(_ at: Spot) -> PipGaze {
            let dx = at.x - eyes.x
            let dy = at.y - eyes.y
            let length = (dx * dx + dy * dy + 60 * 60).squareRoot()
            return PipGaze(x: 0.9 * dx / length, y: 0.9 * dy / length)
        }
        let now = toward(juggled(0, t))
        pose.body.gaze = PipGaze(x: watching * now.x, y: watching * now.y)
        pose.body.head = 6 * degree * watching * toward(juggled(0, t - 0.15)).y
        return pose
    }

    /// One of his paws at `t`, as his arms have it.
    private static func jugglePaw(_ which: PipPaw, _ t: Double) -> Spot {
        let paw = juggleReach(t).paw(which)
        return (paw.x, paw.y)
    }

    /// Where leaf `index` is at `t`: in his near paw until its first toss; tossed up over his head from where his near
    /// paw lets it go to where his far paw will be; held there, passed back low to his near paw, and held for the next
    /// toss; and in his far paw after its last catch. He has let go of the ladle, so his far paw is his resting one.
    private static func juggled(_ index: Int, _ t: Double) -> Spot {
        let tosses = juggleTosses[index]
        let air = juggleAir * juggleRound
        if t <= tosses.first { return jugglePaw(.near, t) }
        if t >= tosses.last + air { return jugglePaw(.farRest, t) }
        let phase = frac((t - tosses.first) / juggleRound)
        let tossed = t - phase * juggleRound
        if phase < juggleAir {
            let u = phase / juggleAir
            let from = jugglePaw(.near, tossed)
            let to = jugglePaw(.farRest, tossed + air)
            let across = (1 - cos(.pi * u)) / 2
            return (mix(from.x, to.x, across), mix(from.y, to.y, across) - juggleArc * sin(.pi * u))
        }
        if phase < 0.72 { return jugglePaw(.farRest, t) }
        if phase < 0.92 {
            let v = ease((phase - 0.72) / 0.2)
            let from = jugglePaw(.farRest, t)
            let to = jugglePaw(.near, t)
            return (mix(from.x, to.x, v), mix(from.y, to.y, v) + 8 * sin(.pi * v))
        }
        return jugglePaw(.near, t)
    }

    private static func juggleScene(_ t: Double, _ pose: PipHomePose) -> PipScene {
        var props: [PipProp] = []
        for index in 0 ..< 3 {
            let tosses = juggleTosses[index]
            let caught = tosses.last + juggleAir * juggleRound
            // It grows in his near paw before its first toss, and he tucks it away in his far paw after its last catch.
            let shown = part(t, tosses.first - 0.25, tosses.first - 0.05) * (1 - part(t, caught + 0.02, caught + 0.2))
            guard shown > 0 else { continue }
            let at = juggled(index, t)
            props.append(PipProp(.leaf(index), x: at.x, y: at.y, turn: 3 * t + 2 * Double(index), size: 0.62 * shown, opacity: min(1, 2 * shown)))
        }
        // Both paws are busy: he lets go of the ladle for it.
        let free = ease(part(t, 0.2, 0.5)) * (1 - ease(part(t, 4.12, 4.4)))
        return PipScene(pose: pose, props: props, letGo: free)
    }

    // MARK: Leaf jump

    private static let leafCaught = 2.35

    /// He looks up as drawn, is surprised as he lands on the grass under it, and happy once he has it. The change to
    /// surprised (inside a blink) comes before his eyes start following the leaf, so they are never shut while he looks.
    private static let leafJumpFaces = PipFaceTrack([
        (time: 0, face: .asDrawn), (time: 0.85, face: .surprised), (time: leafCaught, face: .happy), (time: 3.9, face: .asDrawn),
    ])

    private static func leafJumpReach(_ t: Double) -> PipHomePose {
        let grass: Spot = (PipHome.grassX, PipHome.grassY)
        let degree = PipCurve.degree
        var pose = PipHomePose.rest
        pose.facesLeft = t >= 3.95 && t <= 5.15
        switch t {
        case ..<0.12:
            // A little crouch first, while his paw lets go of the ladle (`leavingLadle`).
            pose.squash(part(t, 0, 0.12), by: 0.06)
        case ..<0.45:
            pose.hop(from: stand, to: bench, part(t, 0.12, 0.45), height: 50)
        case ..<0.95:
            pose.hop(from: bench, to: grass, part(t, 0.45, 0.95), height: 60)
        case ..<2.0:
            pose.x = grass.x
            pose.y = grass.y
            // He leans right back from the waist to watch it come down (a big moment), then crouches.
            let lean = ease(part(t, 1.0, 1.35)) * (1 - ease(part(t, 1.6, 1.85)))
            pose.body.chest = -4 * degree * lean
            pose.body.head = -8 * degree * lean
            if t > 1.8 { pose.squash(part(t, 1.8, 2.0), by: 0.08) }
        case ..<2.7:
            pose.hop(from: grass, to: grass, part(t, 2.0, 2.7), height: 150)
            // Arms up for it, reaching from the waist as he catches it.
            let reach = bump(part(t, 2.0, 2.7))
            pose.body.nearArm = -22 * degree * reach
            pose.body.farArm = -22 * degree * reach
            pose.body.chest = -3 * degree * bump(part(t, 2.1, 2.6))
            pose.body.head = -5 * degree * bump(part(t, 2.0, 2.5))
        case ..<4.1:
            pose.x = grass.x
            pose.y = grass.y
            if t < 2.9 { pose.squash(part(t, 2.7, 2.9), by: 0.1) }
            // Got it: a happy wiggle of his head and ears, and little bounces.
            let glad = ease(part(t, 2.95, 3.1)) * (1 - ease(part(t, 3.7, 3.85)))
            let beat = 2 * .pi * (t - 2.95) / 0.45
            pose.body.head = 6 * degree * glad * sin(beat)
            pose.body.nearEar = 8 * degree * glad * sin(beat + 0.6)
            pose.body.farEar = -8 * degree * glad * sin(beat + 0.6)
            pose.lift = 10 * glad * abs(sin(beat))
        case ..<4.6:
            pose.hop(from: grass, to: bench, part(t, 4.1, 4.6), height: 60)
        case ..<5.1:
            pose.hop(from: bench, to: stand, part(t, 4.6, 5.1), height: 50)
        default:
            if t < 5.3 { pose.squash(part(t, 5.1, 5.3), by: 0.06) }
        }
        return pose
    }

    private static func leafJumpPose(_ t: Double) -> PipHomePose {
        var pose = leafJumpReach(t)
        // His eyes follow the leaf down until he has it.
        if t > 1.0, t < leafCaught {
            let at = leafFalling(t)
            let dx = at.x - pose.x
            let dy = at.y - (pose.y - pose.lift - 182)
            let length = max(1, hypot(dx, dy))
            pose.body.gaze = PipGaze(x: 0.95 * dx / length, y: 0.95 * dy / length)
        }
        return pose
    }

    /// Where the leaf meets his paw: his reaching paw at the top of the jump, with his arms and waist as they are then.
    private static let leafMeet: Spot = {
        let paw = leafJumpReach(leafCaught).paw
        return (paw.x, paw.y - 10)
    }()

    /// The falling leaf, down through the air to where his paw is at the top of the jump (`leafMeet`).
    private static func leafFalling(_ t: Double) -> Spot {
        let grass: Spot = (PipHome.grassX, PipHome.grassY)
        let fall = part(t, 0.5, leafCaught)
        return (leafMeet.x + 34 * sin(5 * fall) * (1 - fall), mix(grass.y - 620, leafMeet.y, pow(fall, 1.1)))
    }

    private static func leafJumpScene(_ t: Double, _ pose: PipHomePose) -> PipScene {
        let shown = part(t, 0.5, 0.8)
        var props: [PipProp] = []
        if shown > 0, t < 5.0 {
            if t < leafCaught {
                let fall = part(t, 0.5, leafCaught)
                let at = leafFalling(t)
                props.append(PipProp(.leaf(0), x: at.x, y: at.y, turn: 0.6 * sin(5 * fall) + 0.4, size: 0.7, opacity: shown))
            } else {
                // He tucks it away into his paw on his last hop, before he turns round at his spot.
                let away = part(t, 4.75, 5.0)
                let paw = pose.paw
                props.append(PipProp(.leaf(0), x: paw.x, y: paw.y - 10, turn: 0.4, size: 0.7 * (1 - 0.8 * away), opacity: 1 - part(t, 4.9, 5.0)))
            }
        }
        // His far paw comes out to grip it as he jumps, and goes down as he tucks it away, still facing left on his last
        // hop: an empty paw never reaches out on the side away from the ladle.
        let grip = ease(part(t, 2.15, leafCaught)) * (1 - ease(part(t, 4.9, 5.0)))
        // He let go of the ladle in his crouch, and takes hold again once he is home and has turned round to it (at
        // 5.15 s).
        let free = leavingLadle(t) * (1 - ease(part(t, 5.15, 5.3)))
        return PipScene(pose: pose, props: props, grip: grip, letGo: free)
    }

    // MARK: Rake

    /// Out on the lawn right of the van, where there is room for the leaves on his left. He rakes facing left: on
    /// his right the lawn ends.
    private static let rakeSpot: Spot = (1635, 1668)
    /// Where the six leaves lie scattered, and where each ends up in the pile, from `rakeSpot`. All on the lawn's top.
    private static let rakeFrom: [Spot] = [(-203, 92), (-167, 92), (-189, 120), (-129, 84), (-153, 108), (-111, 72)]
    private static let rakePile: [Spot] = [(-135, 122), (-117, 118), (-127, 132), (-111, 130), (-141, 132), (-123, 124)]
    private static let sweeps = (from: 1.3, each: 1.1, count: 4.0)

    /// How far through the current sweep of the rake, 0 to 1; 0 when he isn't sweeping.
    private static func sweep(_ t: Double) -> Double {
        let sweeping = t >= sweeps.from && t < sweeps.from + sweeps.each * sweeps.count
        return sweeping ? frac((t - sweeps.from) / sweeps.each) : 0
    }

    /// How much the rake is in his paw: it comes out as he gets there and goes as he finishes.
    private static func rakeHeld(_ t: Double) -> Double {
        ease(part(t, 0.95, 1.2)) * (1 - ease(part(t, 6.2, 6.45)))
    }

    /// Focused while he rakes, content at the pile.
    private static let rakeFaces = PipFaceTrack([
        (time: 0, face: .asDrawn), (time: 1.0, face: .focused), (time: 5.75, face: .content), (time: 6.45, face: .asDrawn),
    ])

    private static func rakePose(_ t: Double) -> PipHomePose {
        let spot = rakeSpot
        let degree = PipCurve.degree
        var pose = PipHomePose.rest
        // He turns to the leaves as he lands (they are on his left: on his right the lawn ends), and is still facing left
        // for the hops home.
        pose.facesLeft = t >= 0.95 && t <= 7.65
        let sweep = Self.sweep(t)
        switch t {
        case ..<0.12:
            // A little crouch first, while his paw lets go of the ladle (`leavingLadle`).
            pose.squash(part(t, 0, 0.12), by: 0.06)
        case ..<0.45:
            pose.hop(from: stand, to: bench, part(t, 0.12, 0.45), height: 50)
        case ..<0.95:
            pose.hop(from: bench, to: spot, part(t, 0.45, 0.95), height: 90)
        case ..<6.6:
            pose.x = spot.x + 5 * sin(2 * .pi * sweep)
            pose.y = spot.y
            // His far paw, with the rake, reaches out at the start of each sweep and pulls it in; his near arm swings
            // with each pull, and his head and eyes look down at the leaves.
            let held = rakeHeld(t)
            pose.body.farArm = -14 * degree * held * cos(2 * .pi * sweep)
            pose.body.nearArm = 6 * degree * held * cos(2 * .pi * sweep)
            let looking = ease(part(t, 1.0, 1.3)) * (1 - ease(part(t, 5.6, 5.8)))
            pose.body.head = 6 * degree * looking
            pose.body.gaze = PipGaze(x: 0.45 * looking, y: 0.8 * looking)
            // Done: a proud little hop.
            if t > 5.8, t < 6.2 { pose.lift = 36 * arc(part(t, 5.8, 6.2)) }
        case ..<7.1:
            pose.hop(from: spot, to: bench, part(t, 6.6, 7.1), height: 90)
        case ..<7.55:
            pose.hop(from: bench, to: stand, part(t, 7.1, 7.55), height: 50)
        default:
            if t < 7.75 { pose.squash(part(t, 7.55, 7.75), by: 0.06) }
        }
        return pose
    }

    private static func rakeScene(_ t: Double, _ pose: PipHomePose) -> PipScene {
        let spot = rakeSpot
        let sweep = Self.sweep(t)
        let sweeping = t >= sweeps.from && t < sweeps.from + sweeps.each * sweeps.count
        var props: [PipProp] = []
        // The leaves were lying about; each pull of the rake brings them a quarter of the way to the pile.
        let lying = part(t, 0, 0.6) * (1 - part(t, 7.4, 8.2))
        if lying > 0 {
            let done = floor((t - sweeps.from) / sweeps.each)
            let pulled = t < sweeps.from ? 0 : sweeping ? (done + ease(part(sweep, 0.05, 0.5))) / sweeps.count : 1
            for index in rakeFrom.indices {
                props.append(PipProp(
                    .leaf(index % 3), x: spot.x + mix(rakeFrom[index].x, rakePile[index].x, pulled),
                    y: spot.y + mix(rakeFrom[index].y, rakePile[index].y, pulled),
                    turn: Double(index) * 1.1 + 1.5 * pulled, size: 0.55, opacity: lying
                ))
            }
        }
        let held = rakeHeld(t)
        if held > 0.02 {
            // In his far paw, turning with his arm: out at the start of each sweep, pulled in by the middle of it. Facing
            // left, it turns the other way round with him (its picture is the same either way round).
            let paw = pose.paw
            props.append(PipProp(.rake, x: paw.x, y: paw.y, turn: 0.28 - 0.7 * pose.body.farArm, size: held))
        }
        // He lets go of the ladle in his crouch, before his feet leave, and takes hold again once he is home and has
        // turned round to it (at 7.65 s).
        let free = leavingLadle(t) * (1 - ease(part(t, 7.65, 7.8)))
        return PipScene(pose: pose, props: props, grip: held, letGo: free)
    }

    // MARK: Nap

    /// A yawn, sleepy as he nods off, asleep, and a blink awake (spec §2.8). He wakes at 12.7 s.
    private static let napFaces = PipFaceTrack([
        (time: 0, face: .yawn), (time: 0.9, face: .sleepy), (time: 1.8, face: .content),
        (time: 12.9, face: .asDrawn), (time: 13.15, face: .content), (time: 13.3, face: .asDrawn),
    ])

    private static func napPose(_ t: Double) -> PipHomePose {
        let wakes = PipAct.nap.seconds - 1.3
        let degree = PipCurve.degree
        var pose = PipHomePose.rest
        switch t {
        case ..<0.9:
            // A yawn and a stretch (a big moment): his arms up, his chest and head back. His far arm sets off a little
            // after the rest of him, once its paw is off the ladle (`napScene`).
            let stretch = bump(part(t, 0, 0.9))
            pose.stretchY = 1 + 0.06 * stretch
            pose.stretchX = 1 - 0.036 * stretch
            pose.body.nearArm = -22 * degree * stretch
            pose.body.farArm = -22 * degree * bump(part(t, 0.08, 0.9))
            pose.body.chest = -4 * degree * stretch
            pose.body.head = -6 * degree * stretch
        case ..<wakes:
            // He nods off where he stands: his head sinks forward, his ears droop and he slumps a little. Asleep, each
            // breath lifts him a little, and his head rises and falls with it.
            let sinking = ease(part(t, 0.9, 1.8))
            let breathing = part(t, 1.8, 2.3) * (1 - part(t, wakes - 0.3, wakes))
            let breath = 0.5 - 0.5 * cos(2 * .pi * (t - 1.8) / 3.6)
            pose.stretchY = 1 - 0.03 * sinking + 0.03 * breathing * breath
            pose.stretchX = 1 - 0.6 * (pose.stretchY - 1)
            pose.body.head = 8 * degree * sinking - 1.5 * degree * breathing * breath
            pose.body.nearEar = -10 * degree * sinking
            pose.body.farEar = 10 * degree * sinking
        default:
            // Waking: his head pops up with a little overshoot, his ears perk, and he does a little hop.
            let up = ease(part(t, wakes, wakes + 0.25))
            pose.body.head = 8 * degree * (1 - up) - 3 * degree * bump(part(t, wakes + 0.15, wakes + 0.55))
            pose.body.nearEar = -10 * degree * (1 - ease(part(t, wakes, wakes + 0.2))) + 8 * degree * bump(part(t, wakes + 0.1, wakes + 0.6))
            pose.body.farEar = -pose.body.nearEar
            pose.stretchY = 1 - 0.03 * (1 - up)
            pose.stretchX = 1 - 0.6 * (pose.stretchY - 1)
            pose.lift = 28 * arc(part(t, wakes + 0.75, wakes + 1.1))
        }
        return pose
    }

    private static func napScene(_ t: Double, _ pose: PipHomePose) -> PipScene {
        let wakes = PipAct.nap.seconds - 1.3
        var props: [PipProp] = []
        if t > 2.0, t < wakes {
            for index in 0 ..< 3 {
                let since = t - 2.0 - 0.5 * Double(index)
                guard since > 0 else { continue }
                let u = frac(since / 1.5)
                // Each rises from the top of his sunk head, where it was as that z came up.
                let from = napPose(t - 1.5 * u).headTop
                props.append(PipProp(
                    .zed, x: from.x + 26 * u + 8 * sin(4 * u), y: from.y - 95 * u, turn: 0.15, size: 0.55 + 0.6 * u,
                    opacity: min(1, u / 0.15) * (1 - part(u, 0.7, 1)) * (1 - part(t, wakes - 0.2, wakes))
                ))
            }
        }
        // He lets go of the ladle to stretch both arms, before his far arm goes up, and takes hold again as he nods off,
        // once it is down: he sleeps holding it, as he stands. He lets go again before his waking hop, and takes hold
        // once he has landed: going with his feet alone his paw came off and back in a few frames.
        let stretching = ease(part(t, 0, 0.12)) * (1 - ease(part(t, 1.1, 1.5)))
        let hopping = ease(part(t, wakes + 0.6, wakes + 0.72)) * (1 - ease(part(t, wakes + 1.1, wakes + 1.25)))
        return PipScene(pose: pose, props: props, letGo: stretching + hopping)
    }

    // MARK: Basket

    /// He is in the leaf basket: its front and the leaves heaped at it are drawn over him.
    private static func inBasket(_ t: Double) -> Bool {
        switch t {
        case ..<0.2: false
        case ..<1.35: part(t, 0.2, 1.35) >= 0.94
        case ..<4.95: true
        case ..<6.1: part(t, 4.95, 6.1) <= 0.06
        default: false
        }
    }

    /// A cheeky wink going in, happy as he pops up, and his own face (eyes open) to look round.
    private static let basketFaces = PipFaceTrack([
        (time: 0, face: .cheeky), (time: 1.6, face: .asDrawn), (time: 2.0, face: .happy), (time: 2.5, face: .asDrawn),
    ])

    private static func basketPose(_ t: Double) -> PipHomePose {
        let small = PipHome.basketSize
        let inside: Spot = (PipHome.basketX, PipHome.basketY)
        // No lower: the basket front's picture is solid only down to y 1865, and his feet showed under it.
        let ducked: Spot = (inside.x, inside.y + 30)
        let degree = PipCurve.degree
        var pose = PipHomePose.rest
        // Upright in both leaps: no somersault (the owner, 29 Nov 2026: "remove pip doing rotation").
        switch t {
        case ..<0.2:
            pose.squash(part(t, 0, 0.2), by: 0.08)
        case ..<1.35:
            let u = part(t, 0.2, 1.35)
            pose.hop(from: stand, to: inside, u, height: 330)
            pose.size = mix(1, small, ease(part(u, 0.35, 0.9)))
            pose.shadow = 1 - part(u, 0.1, 0.6)
        case ..<4.95:
            pose.size = small
            pose.shadow = 0
            pose.x = inside.x
            if t < 1.6 {
                pose.y = mix(inside.y, ducked.y, ease(part(t, 1.35, 1.6)))
            } else if t < 2.0 {
                pose.y = ducked.y
            } else if t < 2.5 {
                // Up he pops, a little too far, and settles.
                pose.y = mix(ducked.y, inside.y, ease(part(t, 2.0, 2.3))) - 14 * bump(part(t, 2.2, 2.5))
            } else if t < 4.4 {
                pose.y = inside.y
                // From inside he looks round with his head and eyes, not all of him.
                let looking = ease(part(t, 2.5, 2.7)) * (1 - ease(part(t, 4.2, 4.4)))
                pose.body.gaze = PipGaze(x: 0.85 * looking * sin(2 * .pi * (t - 2.5) / 1.0), y: -0.2 * looking)
                pose.body.head = 5 * degree * looking * sin(2 * .pi * (t - 2.65) / 1.0)
            } else {
                pose.y = mix(inside.y, ducked.y, ease(part(t, 4.4, 4.7)))
            }
        case ..<6.1:
            let u = part(t, 4.95, 6.1)
            pose.hop(from: ducked, to: stand, u, height: 330)
            pose.size = mix(small, 1, ease(part(u, 0.1, 0.65)))
            pose.shadow = part(u, 0.4, 0.9)
        default:
            if t < 6.3 { pose.squash(part(t, 6.1, 6.3), by: 0.1) }
        }
        return pose
    }

    private static func basketScene(_ t: Double, _ pose: PipHomePose) -> PipScene {
        let inside: Spot = (PipHome.basketX, PipHome.basketY)
        var props: [PipProp] = []
        // Leaves fly up as he lands in them.
        let since = t - 1.35
        if since > 0, since < 1.0 {
            let speeds: [Spot] = [(-150, -260), (-70, -340), (10, -380), (90, -330), (160, -250)]
            for (index, speed) in speeds.enumerated() {
                props.append(PipProp(
                    .leaf(index % 3), x: inside.x + speed.x * since, y: 1735 + speed.y * since + 350 * since * since,
                    turn: 4 * since + Double(index), size: 0.6, opacity: 1 - part(since, 0.6, 1.0)
                ))
            }
        }
        // And one stays on top of his head, tilting with it.
        let wearing = part(t, 2.0, 2.2) * (1 - part(t, 4.4, 4.6))
        if wearing > 0 {
            let top = pose.headTop
            props.append(PipProp(.leaf(0), x: top.x, y: top.y, turn: 0.3 + pose.body.head, size: 0.5, opacity: wearing))
        }
        // His far paw lets go of the ladle in his crouch, before he leaps, and takes hold again once he is home.
        let free = ease(part(t, 0.06, 0.2)) * (1 - ease(part(t, 6.1, 6.25)))
        return PipScene(pose: pose, props: props, inBasket: inBasket(t), letGo: free)
    }
}

// MARK: - Walking

/// A walk on foot (spec `2026-11-30-pip-alive-design.md` §2.4): from one spot to the next at a steady pace, with stops
/// where he stands and looks round. As he walks his body dips with a small squash as each foot lands, his head bobs a
/// moment after it and tilts toward each stepping foot, his ears bounce, his near arm swings, his tail sways and his
/// eyes look ahead (`PipGaits.walk`). His head tips back a little as he sets off. At a stop long enough, his eyes look
/// round, then his head (up to 7°) with his ears, and both come back as he sets off again. While he is content his eyes
/// are shut and look nowhere. Pure.
private struct Walk {
    struct Stop {
        let spot: Spot
        /// How long he stands there before going on.
        let pause: Double
        /// Where he looks while he stands there, in his own picture; nil to keep looking ahead.
        let look: PipGaze?
    }

    struct Leg {
        let from: Spot
        let to: Spot
        let begin: Double
        let end: Double
        /// When he sets off again from the stop after this leg.
        let pauseEnd: Double
        let look: PipGaze?

        var facesLeft: Bool { to.x < from.x }
    }

    /// Picture pixels a second, and seconds a step.
    static let pace = 115.0
    static let step = 0.42
    /// Where he looks while walking, in his own picture.
    static let ahead = PipGaze(x: 0.7, y: 0.05)

    let legs: [Leg]
    /// When the walk begins and ends, in the act's seconds.
    let start: Double
    let end: Double

    init(stops: [Stop], start: Double) {
        var legs: [Leg] = []
        var t = start
        for index in 1 ..< stops.count {
            let from = stops[index - 1].spot
            let to = stops[index].spot
            let seconds = hypot(to.x - from.x, to.y - from.y) / Self.pace
            let pause = stops[index].pause
            // Too short a stop to look round in.
            let look = pause >= 0.9 ? stops[index].look : nil
            legs.append(Leg(from: from, to: to, begin: t, end: t + seconds, pauseEnd: t + seconds + pause, look: look))
            t += seconds + pause
        }
        self.legs = legs
        self.start = start
        end = legs.last?.pauseEnd ?? start
    }

    /// His faces along the walk: content in the middle of the longer legs, and for a while at a long stop once he has
    /// looked round. His eyes are open whenever he looks ahead or round.
    var faces: [(time: Double, face: PipFace)] {
        var keys: [(time: Double, face: PipFace)] = [(time: start, face: .asDrawn)]
        for leg in legs {
            if leg.end - leg.begin >= 1.1 {
                keys.append((leg.begin + 0.35, .content))
                keys.append((leg.end - 0.35, .asDrawn))
            }
            if leg.pauseEnd - leg.end >= 2 {
                keys.append((leg.end + 1.0, .content))
                keys.append((leg.end + 1.8, .asDrawn))
            }
        }
        return keys
    }

    func pose(at t: Double) -> PipHomePose {
        guard let first = legs.first else { return .rest }
        var pose = PipHomePose(x: first.from.x, y: first.from.y)
        // Where he is: walking a leg, or standing at a stop facing the way he came.
        for leg in legs {
            if t < leg.begin { break }
            pose.facesLeft = leg.facesLeft
            if t < leg.end {
                let u = (t - leg.begin) / (leg.end - leg.begin)
                pose.x = mix(leg.from.x, leg.to.x, u)
                pose.y = mix(leg.from.y, leg.to.y, u)
                let steps = (t - leg.begin) / Self.step
                // Into and out of the walk gently.
                let steady = ease(part(t, leg.begin, leg.begin + 0.2)) * (1 - ease(part(t, leg.end - 0.2, leg.end)))
                // A stride is two steps: the near foot's, then the far one's.
                pose.feet = PipFeet.scaled(PipFeet.stepping(phase: steps / 2), by: steady)
                PipGaits.walk(&pose, steps: steps, stepSeconds: Self.step, steady: steady, bob: 7)
                // His head tips back a little as he sets off.
                pose.body.head -= 2 * PipCurve.degree * bump(part(t, leg.begin, leg.begin + 0.2))
                break
            }
            pose.x = leg.to.x
            pose.y = leg.to.y
        }
        // Where he looks: ahead while he walks, round at a stop.
        let walking = ease(part(t, start, start + 0.08)) * (1 - ease(part(t, end - 0.08, end)))
        var gaze = PipGaze(x: Self.ahead.x * walking, y: Self.ahead.y * walking)
        var looked = 0.0
        for leg in legs {
            guard let look = leg.look else { continue }
            let eyes = ease(part(t, leg.end + 0.35, leg.end + 0.43)) * (1 - ease(part(t, leg.pauseEnd - 0.15, leg.pauseEnd - 0.07)))
            let head = ease(part(t, leg.end + 0.5, leg.end + 0.8)) * (1 - ease(part(t, leg.pauseEnd - 0.15, leg.pauseEnd + 0.15)))
            gaze = PipGaze(x: mix(gaze.x, look.x, eyes), y: mix(gaze.y, look.y, eyes))
            looked += 7 * PipCurve.degree * look.y * head
        }
        // His eyes are shut while he is content, so he looks nowhere then: they come home just before they close and
        // look out again once they open (spec §9: he never looks round with his eyes shut).
        var open = 1.0
        let keys = faces
        for (a, b) in zip(keys, keys.dropFirst()) where a.face == .content {
            open *= 1 - ease(part(t, a.time - 0.1, a.time)) * (1 - ease(part(t, b.time + 0.05, b.time + 0.15)))
        }
        pose.body.gaze = PipGaze(x: gaze.x * open, y: gaze.y * open)
        pose.body.head += looked
        // His ears perk as he looks up and droop as he looks down.
        pose.body.nearEar -= looked * 5 / 7
        pose.body.farEar += looked * 5 / 7
        return pose
    }
}

extension PipAct {
    // MARK: Stroll

    /// Out on the lawn right of the van: up along the van's side, where he looks up at the maple; back down toward the
    /// lawn's lip, where he looks down at the grass; and to where he came down.
    fileprivate static let strollWalk = Walk(
        stops: [
            Walk.Stop(spot: (PipHome.grassX, PipHome.grassY), pause: 0, look: nil),
            Walk.Stop(spot: (1700, 1670), pause: 1.3, look: PipGaze(x: -0.5, y: -0.8)),
            Walk.Stop(spot: (1640, 1745), pause: 1.0, look: PipGaze(x: 0.4, y: 0.85)),
            Walk.Stop(spot: (PipHome.grassX, PipHome.grassY), pause: 0.2, look: nil),
        ],
        start: 1.15
    )

    private static let strollFaces = PipFaceTrack(strollWalk.faces)

    private static func strollScene(_ t: Double, _ pose: PipHomePose) -> PipScene {
        // He lets go of the ladle in his crouch, and takes hold again once he has landed back at his spot.
        let home = strollWalk.end + 0.9
        let free = leavingLadle(t) * (1 - ease(part(t, home, home + 0.15)))
        return PipScene(pose: pose, letGo: free)
    }

    private static func strollPose(_ t: Double) -> PipHomePose {
        let grass: Spot = (PipHome.grassX, PipHome.grassY)
        let walk = strollWalk
        var pose = PipHomePose.rest
        switch t {
        case ..<0.12:
            // A little crouch first, while his paw lets go of the ladle (`leavingLadle`).
            pose.squash(part(t, 0, 0.12), by: 0.06)
        case ..<0.45:
            pose.hop(from: stand, to: bench, part(t, 0.12, 0.45), height: 50)
        case ..<0.95:
            pose.hop(from: bench, to: grass, part(t, 0.45, 0.95), height: 60)
        case ..<walk.start:
            pose.x = grass.x
            pose.y = grass.y
            pose.squash(part(t, 0.95, walk.start), by: 0.06)
        case ..<walk.end:
            pose = walk.pose(at: t)
        case ..<(walk.end + 0.45):
            pose.hop(from: grass, to: bench, part(t, walk.end, walk.end + 0.45), height: 60)
            pose.facesLeft = true
        case ..<(walk.end + 0.9):
            pose.hop(from: bench, to: stand, part(t, walk.end + 0.45, walk.end + 0.9), height: 50)
            pose.facesLeft = true
        default:
            pose.squash(part(t, walk.end + 0.9, walk.end + 1.1), by: 0.06)
        }
        return pose
    }

    // MARK: Potter

    /// Along the van's floor to the edge of the rug, where the cat sleeps and he looks down at it, and home again. (On
    /// the rug, behind the open door's cream edge, and far enough back that the walk there passes the door frame's
    /// corner on the floor: `HomeGround.floorLanding`.)
    fileprivate static let potterWalk = Walk(
        stops: [
            Walk.Stop(spot: stand, pause: 0, look: nil),
            Walk.Stop(spot: (1092, 1612), pause: 2.2, look: PipGaze(x: 0.6, y: 0.6)),
            Walk.Stop(spot: stand, pause: 0, look: nil),
        ],
        start: 0.1
    )

    private static let potterFaces = PipFaceTrack(potterWalk.faces)

    private static func potterPose(_ t: Double) -> PipHomePose {
        t >= potterWalk.end ? .rest : potterWalk.pose(at: t)
    }

    private static func potterScene(_ t: Double, _ pose: PipHomePose) -> PipScene {
        let walk = potterWalk
        var props: [PipProp] = []
        // By the cat, a heart pops up over it.
        let beside = walk.start + hypot(stand.x - 1092, stand.y - 1612) / Walk.pace
        let u = (t - beside - 0.3) / 1.6
        if u > 0, u < 1 {
            props.append(PipProp(
                .heart, x: 905 + 5 * sin(6 * u), y: 1540 - 60 * (1 - (1 - u) * (1 - u)), turn: 0.1 * sin(5 * u),
                size: 0.8 * min(1, u / 0.18), opacity: min(1, u / 0.15) * (1 - ease(part(u, 0.55, 1)))
            ))
        }
        // He lets go of the ladle before he turns away from it to set off. By the cat he is far from it, so his paw
        // hangs anyway, and it comes out again over his last few steps home, facing it.
        let free = ease(part(t, 0, walk.start)) * (1 - ease(part(t, beside, beside + 0.5)))
        return PipScene(pose: pose, props: props, letGo: free)
    }
}
