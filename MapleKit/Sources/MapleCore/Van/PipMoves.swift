import Foundation

/// What Pip does at the maple once a session has ended, before its receipt: it plays once, after the end, so the
/// session's end never waits on it (the apps come back the moment the member ends it).
public enum PipMoment: Sendable, Equatable {
    /// Finished: he climbs down and carries his basket home (`VanFilm.end`).
    case walkBack
    /// Ended early, or released: he falls out of the tree and his basket spills (`PipFall`, in `VanFilm.endEarly`).
    case tumble

    /// Nil for a way out the van doesn't offer (Locked's 10-second hold): the receipt comes straight away.
    public init?(after reason: EndReason) {
        switch reason {
        case .completed: self = .walkBack
        case .endedEarly, .releaseAll: self = .tumble
        case .emergencyRelease: return nil
        }
    }

    /// The moment after `session` ended; nil while it runs, and for an evening session, which ends with the morning.
    public init?(after session: SessionRecord) {
        guard !session.plan.isEvening, let reason = session.endReason else { return nil }
        self.init(after: reason)
    }
}

/// Where Pip is, measured from where he sits in the fork of the maple, in the tree picture's own units
/// (`VanCanvas.tree`), and how his body is. He never turns over as a whole. Pure.
public struct PipPose: Sendable, Equatable {
    /// Across and down from his seat.
    public let x: Double
    public let y: Double
    /// 1 is his own height; less as he lands, more as he stretches.
    public let squash: Double
    /// His feet, tucked up while he drops.
    public let feet: PipFeet.Pair
    /// His head, chest, ears, arms, tail, eyes and face.
    public let body: PipBody

    public init(x: Double, y: Double, squash: Double = 1, feet: PipFeet.Pair = .still, body: PipBody = .rest) {
        self.x = x
        self.y = y
        self.squash = squash
        self.feet = feet
        self.body = body
    }

    public static let seated = PipPose(x: 0, y: 0)
}

/// How his figure is drawn in the maple: his close-up (`PipBendPoint`), smaller, squashed about his feet. The app's
/// figure (`VanTreePip`) and the basket that hangs from his paw both read it here.
public enum PipMapleFigure {
    /// The maple scene's pixels to one of his close-up's (`PIP_SCALE` in the art script).
    public static let scale = 0.61
    /// Between his feet, where he stands, breathes and squashes from.
    public static let feet = PipBendPoint(500, 690)
    /// The middle of his square, which his figure is placed by, and the size of the square.
    public static let middle = PipBendPoint(495, 425)
    public static let square = (width: 610.0, height: 580.0)

    /// Where the pail is while it hangs upright from his paw: `x` and `y` are his feet from the fork's, `body` and
    /// `squash` how he is, and `pailSquash` how much of a squash the pail itself is drawn with.
    static func pailInPaw(x: Double, y: Double, body: PipBody, squash: Double, pailSquash: Double = 1) -> PailPose {
        let grip = PipBasketHold.grip
        let paw = PipBend(body: body, limb: .farArm).forward(grip)
        func wider(_ squash: Double) -> Double { 1 + (1 - squash) * 0.5 }
        // From his paw to the pail's middle, and what both are when he hangs it in the fork as drawn.
        let hang = PipBendPoint(middle.x + PipFall.pailX / scale - grip.x, middle.y + PipFall.pailY / scale - grip.y)
        return PailPose(
            x: x + scale * ((paw.x - feet.x) * wider(squash) - (grip.x - feet.x) + hang.x * (wider(pailSquash) - 1)),
            y: y + scale * ((paw.y - feet.y) * squash - (grip.y - feet.y) + hang.y * (pailSquash - 1)), turn: 0, squash: pailSquash
        )
    }
}

/// The pail, once it is out of Pip's paw: its middle, moved from where it hung, and its turn about its middle.
public struct PailPose: Sendable, Equatable {
    public let x: Double
    public let y: Double
    /// Clockwise, in radians: 0 is upright with its mouth up, π upside down, 3π/2 on its side with its mouth left.
    public let turn: Double
    /// Its height beside its own, about its middle: below 1 as he squashes with it in his paw, wider by half as much.
    public var squash = 1.0

    public static let hanging = PailPose(x: 0, y: 0, turn: 0)
}

/// A session ended early (spec `2026-11-30-pip-alive-design.md` §2.8). Pip wobbles in the fork, surprised, slips, and
/// drops feet first along the old path to the grass, his arms up, his ears flared and his feet tucked, looking down at
/// where he'll land. He lands in the big squash with a puff of dust, and his belly springs back. He stands dazed, his
/// head wobbling side to side less and less, with the oops face and its sweat drop; shakes it off; and is content. He
/// never turns over: it is a tumble, never a punishment. His basket flies off, turns over and spills its leaves, which
/// flutter down over the grass, as they always have (syrup van design §6.6).
///
/// Everything is measured from his seat in the fork, in the tree picture's units, as `PipPose` is.
public enum PipFall {
    /// Long enough for the last leaf to land.
    public static let seconds = 3.5
    /// Where he lands, from his seat.
    public static let landingX = 200.0
    public static let landingY = 930.0

    /// The pail's middle while it hangs from his paw, and its mouth from its middle, upright: `PAIL_MIDDLE` and
    /// `PAIL_MOUTH` in the art script, in Pip's square at `PIP_SCALE`.
    public static let pailX = 115.3
    public static let pailY = 113.5
    public static let mouthX = 0.0
    public static let mouthY = -48.2
    /// Where the pail comes to rest, from where it hung: on the grass to Pip's right, on its side, mouth toward him.
    public static let pailRestX = 390.0
    public static let pailRestY = 960.0
    public static let pailRestTurn = 1.5 * Double.pi

    /// The grass the leaves land on: its top and bottom, its left and right, from his seat.
    public static let groundTop = 1040.0
    public static let groundBottom = 1210.0
    public static let grassLeft = -315.0
    public static let grassRight = 640.0

    private static let slips = 0.25
    static let letGo = 0.34
    private static let lands = 1.05
    private static let up = 1.35
    private static let settled = 2.4
    /// He has shaken it off.
    static let shaken = 2.8
    private static let pailLands = 1.2
    private static let pailSettles = 0.45

    /// His faces: as drawn, surprised as he wobbles and drops, oops once he is down, content once he has shaken it off.
    /// The early end's film has them too, but for the last (`VanFilm.endEarly`): there he has his basket to find first.
    static let faces = PipFaceTrack([(0, .asDrawn), (0.15, .surprised), (up, .oops), (shaken, .content)])

    public static func pose(at time: Double) -> PipPose {
        guard time.isFinite, time > 0 else { return .seated }
        let t = min(time, seconds)
        let aim = motion(at: t)
        // His ears, arms and tail trail his head and chest, and his eyes catch up, as springs; they ease into the moves
        // as designed over the last 0.3 s, so his last frame is exactly at rest.
        let springing = PipFollow.through(at: t, since: 0) { motion(at: $0) }
        var body = springing.body.eased(toward: aim.body, by: PipCurve.ease(PipCurve.part(t, seconds - 0.3, seconds)))
        body.face = PipBlink.applied(to: faces.mix(at: t), at: t, avoiding: faces.changes)
        let at = place(at: t)
        return PipPose(x: at.x, y: at.y, squash: aim.stretchY, feet: feet(at: t), body: body)
    }

    /// His moves through the fall as designed, before follow-through: his body, and his squash and stretch. He stays
    /// put in it (`x` and `lift` 0): his place is `place(at:)`, kept out of his springs, so the drop and the landing
    /// don't fling his ears or squash him past the designed shape.
    static func motion(at time: Double) -> PipFollow.Motion {
        let t = time.isFinite ? min(max(0, time), seconds) : 0
        let degree = PipCurve.degree
        var body = PipBody()
        var squash = 1.0
        if t < slips {
            // A wobble before he goes: his head and arms wave.
            let u = t / slips
            // Their wave starts and stops gently: his near arm stepped as he slipped.
            let wave = sin(.pi * u) * sin(.pi * u)
            body.head += 4 * degree * sin(2 * .pi * u)
            body.nearArm -= 10 * degree * wave
            body.farArm += 6 * degree * wave
        }
        // Feet first: his arms up, his ears flared up and his tail out, a little stretched; it eases off just before he
        // reaches the grass. His arms come down as he lands.
        let dropping = PipCurve.ease(PipCurve.part(t, slips, slips + 0.2)) * (1 - PipCurve.ease(PipCurve.part(t, lands - 0.15, lands)))
        let armsUp = PipCurve.ease(PipCurve.part(t, slips, slips + 0.25)) * (1 - PipCurve.ease(PipCurve.part(t, lands - 0.05, up)))
        body.nearArm -= 20 * degree * armsUp
        body.farArm -= 20 * degree * armsUp
        body.nearEar += 10 * degree * dropping
        body.farEar -= 10 * degree * dropping
        body.tail -= 6 * degree * dropping
        body.head += 3 * degree * dropping
        squash += 0.04 * dropping
        if t >= lands, t < up {
            // The big squash: his head nods with it, his ears flop, his arms and tail are flung down.
            // They start and stop gently, where his squash is a thud: with its corners his head and ears stepped.
            let thud = sin(.pi * (t - lands) / (up - lands))
            let bump = thud * thud
            squash -= 0.25 * thud
            body.head += 6 * degree * bump
            body.nearEar -= 8 * degree * bump
            body.farEar += 8 * degree * bump
            body.nearArm += 5 * degree * bump
            body.farArm += 5 * degree * bump
            body.tail += 4 * degree * bump
        }
        if t >= up, t < settled {
            // Dazed: his head wobbles side to side, less and less, and his eyes wander. His belly springs back.
            let v = (t - up) / (settled - up)
            body.head += 6 * degree * sin(2 * .pi * 2.2 * (t - up)) * (1 - v) * (1 - v)
            body.gaze = PipGaze(x: 0.35 * sin(2 * .pi * 1.1 * (t - up)) * (1 - v), y: 0.15 * sin(2 * .pi * 0.7 * (t - up)) * (1 - v))
            squash += belly(t - up)
        } else {
            // Looking down at the grass from the moment he wobbles until he's down.
            let looking = PipCurve.ease(PipCurve.part(t, 0.05, 0.2)) * (1 - PipCurve.ease(PipCurve.part(t, lands, lands + 0.15)))
            body.gaze = PipGaze(x: 0.2 * looking, y: 0.7 * looking)
        }
        if t >= settled, t < shaken {
            // He shakes it off: a quick shake of his head, his ears flapping behind it.
            let swell = sin(.pi * (t - settled) / (shaken - settled))
            let beat = 2 * Double.pi * 6 * (t - settled)
            body.head += 7 * degree * sin(beat) * swell
            body.nearEar += 5 * degree * sin(beat - 0.8) * swell
            body.farEar -= 5 * degree * sin(beat - 0.8) * swell
        }
        return PipFollow.Motion(body: body, stretchX: 1 + (1 - squash) * 0.5, stretchY: squash)
    }

    /// His feet: tucked up as he drops, planted again just before he lands.
    static func feet(at time: Double) -> PipFeet.Pair {
        let t = time.isFinite ? time : 0
        let tucked = PipCurve.ease(PipCurve.part(t, slips, slips + 0.15)) * (1 - PipCurve.ease(PipCurve.part(t, lands - 0.08, lands)))
        return PipFeet.scaled(PipFeet.tucked, by: tucked)
    }

    /// His belly springing back after the big squash: the squash spring's own swing (`PipSpring.squash`), set off at
    /// the speed the squash leaves him with, `s` seconds after it, and gone by 0.5 s.
    private static func belly(_ s: Double) -> Double {
        let omega = 2 * Double.pi * PipSpring.squash.frequency
        let damping = PipSpring.squash.damping
        let swing = omega * (1 - damping * damping).squareRoot()
        let speed = 0.25 * Double.pi / (up - lands)
        return speed / swing * exp(-damping * omega * s) * sin(swing * s) * (1 - PipCurve.ease(PipCurve.part(s, 0.3, 0.5)))
    }

    /// Where he is, from his seat: in the fork until he slips, then feet first along the old path, quicker as he goes,
    /// and on the grass from the moment he lands.
    private static func place(at t: Double) -> (x: Double, y: Double) {
        if t <= slips { return (0, 0) }
        if t >= lands { return (landingX, landingY) }
        let u = (t - slips) / (lands - slips)
        return (landingX * u, landingY * u * u)
    }

    // MARK: The pail

    /// The pail as he lets go of it, and how far it tips beyond its even turn as it is flung out of his paw, so that it
    /// is over in time to pour its leaves on the grass.
    private static let flung = carried(at: letGo)
    private static let flick = 0.7

    public static func pail(at time: Double) -> PailPose {
        guard time.isFinite, time > 0 else { return .hanging }
        if time < letGo { return carried(at: time) }
        if time < pailLands {
            // Flung up and out to the right as he slips, turning over as it goes (upside down halfway), and down onto
            // its side.
            let start = flung
            let u = (time - letGo) / (pailLands - letGo)
            let toss = 420.0
            return PailPose(
                x: start.x + (pailRestX - start.x) * u,
                y: start.y + (pailRestY - start.y) * u - 4 * toss * u * (1 - u),
                turn: flick * PipCurve.ease(u / 0.25) + (pailRestTurn - flick) * u
            )
        }
        // A little bounce and a rock, and it lies still.
        let w = min(1, (time - pailLands) / pailSettles)
        return PailPose(
            x: pailRestX, y: pailRestY - 34 * sin(.pi * w) * (1 - w), turn: pailRestTurn + 0.18 * sin(2 * .pi * 1.6 * w) * (1 - w)
        )
    }

    /// In his paw: it hangs upright from where his body's bend and his squash (about his feet) put that paw, as his
    /// figure draws it.
    private static func carried(at time: Double) -> PailPose {
        let pip = pose(at: time)
        return PipMapleFigure.pailInPaw(x: pip.x, y: pip.y, body: pip.body, squash: pip.squash)
    }

    /// How far his far paw is out: holding the pail until he lets go, then empty and up in the air with his other arm all
    /// the way down, and in as he squashes on the grass. (Brought in as the pail flew, that arm hung at his side through
    /// the drop, and only one was up.)
    public static func pawOut(at time: Double) -> Double {
        guard time.isFinite else { return 1 }
        return 1 - PipCurve.ease(PipCurve.part(time, lands, up))
    }

    /// The middle of the pail's mouth, from his seat.
    public static func mouth(at time: Double) -> (x: Double, y: Double) {
        let pail = pail(at: time)
        let c = cos(pail.turn)
        let s = sin(pail.turn)
        return (pailX + pail.x + mouthX * c - mouthY * s, pailY + pail.y + mouthX * s + mouthY * c)
    }

    // MARK: The spilled leaves

    /// Leaves that pour out while the pail is upside down, and more that jump out as it lands.
    private static let pourCount = 16
    private static let jumpCount = 6
    public static let spillCount = pourCount + jumpCount

    /// One of the pail's leaves, from Pip's seat like his own pose.
    public struct Spilled: Sendable, Equatable {
        public let x: Double
        public let y: Double
        public let turn: Double
        /// Beside a leaf of the picture (1).
        public let size: Double
        /// Which of the three leaf colours.
        public let colour: Int
        public let opacity: Double
    }

    /// The pail's leaves at `time`: none until the pail tips, then each out of its mouth, fluttering down to its own
    /// place on the grass, where it stays.
    public static func spill(at time: Double) -> [Spilled] {
        let t = time.isFinite ? time : 0
        return (0 ..< spillCount).map { leaf($0, at: t) }
    }

    /// How many of the `heap` leaves the session's basket showed are still in the pail: each spilt leaf that has
    /// left its mouth has left the heap, and when the last has gone the pail is empty.
    public static func heapLeft(at time: Double, from heap: Int) -> Int {
        guard heap > 0 else { return 0 }
        guard time.isFinite else { return heap }
        let thrown = (0 ..< spillCount).filter { launch($0).time <= time }.count
        return Int((Double(heap) * Double(spillCount - thrown) / Double(spillCount)).rounded(.up))
    }

    private static func leaf(_ index: Int, at time: Double) -> Spilled {
        let throwing = launch(index)
        let size = 0.65 + 0.4 * unit(index, 11)
        let colour = min(2, Int(unit(index, 12) * 3))
        let startTurn = (unit(index, 13) - 0.5) * 2 * .pi
        guard time >= throwing.time else {
            return Spilled(x: throwing.x, y: throwing.y, turn: startTurn, size: size, colour: colour, opacity: 0)
        }
        // Air holds a leaf back: it slows sideways, and falls no faster than its own steady speed.
        let drag = 2.6
        let glide = 2.4
        let steady = 380 + 140 * unit(index, 4)
        let swing = 36 + 24 * unit(index, 5)
        let beat = 6 + 3 * unit(index, 6)
        let phase = 2 * .pi * unit(index, 7)
        let spin = (unit(index, 8) - 0.5) * 3
        let ground = groundTop + (groundBottom - groundTop) * unit(index, 9)
        // How far it drifts sideways in all, kept so it lands on the grass.
        let reach = min(max(throwing.dx / glide, grassLeft + swing + 20 - throwing.x), grassRight - swing - 20 - throwing.x)
        func x(_ s: Double) -> Double {
            throwing.x + reach * (1 - exp(-glide * s)) + swing * sin(beat * s + phase) * (1 - exp(-3 * s))
        }
        func y(_ s: Double) -> Double {
            throwing.y + steady * s + (throwing.dy - steady) * (1 - exp(-drag * s)) / drag
        }
        func turn(_ s: Double) -> Double {
            startTurn + spin * (1 - exp(-2 * s)) + 0.55 * cos(beat * s + phase) * (1 - exp(-3 * s))
        }
        // When it lands: after the top of its rise, the moment it comes down to its ground.
        var low = throwing.dy < 0 ? log((steady - throwing.dy) / steady) / drag : 0
        var high = 12.0
        if y(low) >= ground { high = low } else {
            for _ in 0 ..< 40 {
                let middle = (low + high) / 2
                if y(middle) < ground { low = middle } else { high = middle }
            }
        }
        let s = min(time - throwing.time, high)
        return Spilled(x: x(s), y: min(y(s), ground), turn: turn(s), size: size, colour: colour, opacity: 1)
    }

    /// When and where a leaf leaves the pail, and how fast (from his seat, per second).
    private static func launch(_ index: Int) -> (time: Double, x: Double, y: Double, dx: Double, dy: Double) {
        if index < pourCount {
            // Poured: out of the mouth while it faces down, thrown along it and spread across it.
            let time = 0.58 + 0.37 * (Double(index) / Double(pourCount - 1)) * 0.8 + 0.37 * 0.2 * unit(index, 1)
            let mouth = mouth(at: time)
            let before = self.mouth(at: time - 1.0 / 240)
            let after = self.mouth(at: time + 1.0 / 240)
            let turn = pail(at: time).turn
            let along = 300 + 400 * unit(index, 2)
            let across = -600 + 1200 * unit(index, 3)
            let dx = 0.3 * (after.x - before.x) * 120 + sin(turn) * along + cos(turn) * across
            let dy = 0.3 * (after.y - before.y) * 120 - cos(turn) * along + sin(turn) * across
            return (time, mouth.x, mouth.y, dx, dy)
        }
        // Jumped: up out of the mouth as the pail hits the grass, mostly back toward Pip.
        let mouth = mouth(at: pailLands)
        let jump = index - pourCount
        return (pailLands + 0.02 * Double(jump), mouth.x, mouth.y, -620 + 900 * unit(index, 2), -600 + 260 * unit(index, 3))
    }

    // MARK: Dust

    /// A soft puff of dust, from his seat.
    public struct Dust: Sendable, Equatable {
        public let x: Double
        public let y: Double
        public let radius: Double
        public let opacity: Double
    }

    /// Dust rising where he lands, and a little where the pail lands.
    public static func dust(at time: Double) -> [Dust] {
        let t = time.isFinite ? time : 0
        let his = (0 ..< 6).map { index in
            puff(at: t, from: lands, lasting: 0.75, x: landingX - 110 + 44 * Double(index), y: landingY + 150, side: Double(index) - 2.5)
        }
        let pails = (0 ..< 4).map { index in
            puff(
                at: t, from: pailLands, lasting: 0.6, x: pailX + pailRestX - 70 + 46 * Double(index), y: pailY + pailRestY + 50,
                side: Double(index) - 1.5
            )
        }
        return his + pails
    }

    private static func puff(at time: Double, from start: Double, lasting: Double, x: Double, y: Double, side: Double) -> Dust {
        let u = (time - start) / lasting
        guard u > 0, u < 1 else { return Dust(x: x, y: y, radius: 14, opacity: 0) }
        return Dust(
            x: x + side * 24 * u, y: y - 40 * u, radius: 14 + 34 * u, opacity: 0.55 * (1 - u) * (1 - u) * min(1, u / 0.1)
        )
    }

    private static func unit(_ index: Int, _ salt: Int) -> Double {
        FallingLeaves.unit(index, 101, salt)
    }
}

extension PipBody {
    /// Part of the way from this body to `other`, angle by angle and eyes too, exactly `other`'s at 1; the face stays
    /// this one's. For easing springs into a move's own pose, and handing one move to the next.
    func eased(toward other: PipBody, by amount: Double) -> PipBody {
        let u = amount.isFinite ? min(1, max(0, amount)) : 0
        guard u > 0 else { return self }
        var out = other
        out.face = face
        guard u < 1 else { return out }
        func mix(_ a: Double, _ b: Double) -> Double { a + (b - a) * u }
        out.head = mix(head, other.head)
        out.chest = mix(chest, other.chest)
        out.nearEar = mix(nearEar, other.nearEar)
        out.farEar = mix(farEar, other.farEar)
        out.nearArm = mix(nearArm, other.nearArm)
        out.farArm = mix(farArm, other.farArm)
        out.tail = mix(tail, other.tail)
        out.gaze = PipGaze(x: mix(gaze.x, other.gaze.x), y: mix(gaze.y, other.gaze.y))
        return out
    }
}
