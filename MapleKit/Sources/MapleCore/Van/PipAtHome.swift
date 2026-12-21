import Foundation

/// Marks on home's picture, in its own pixels (`VanCanvas.home`), that Pip's acts are built around.
public enum PipHome {
    /// Where his feet stand in the picture.
    public static let standX = 1185.0
    public static let standY = 1650.0
    /// His reaching paw, from his feet: where the ladle's handle is, and where a rake is held.
    public static let pawX = 71.0
    public static let pawY = -135.0
    /// The middle of him, from his feet: what he turns about.
    public static let middleX = -7.0
    public static let middleY = -115.0
    /// The middle of his head, from his feet.
    public static let headX = 18.0
    public static let headY = -190.0
    /// Feet to ear tips.
    public static let height = 260.0
    /// The bench outside the door, and the grass beyond it.
    public static let benchX = 1265.0
    public static let benchY = 1748.0
    public static let grassX = 1560.0
    public static let grassY = 1800.0
    /// His feet when he is in the leaf basket, and his size there (he must fit).
    public static let basketX = 322.0
    public static let basketY = 1832.0
    public static let basketSize = 0.62
    /// Where his small wicker basket stands on the bench, waiting: the middle of its bottom, near the bench's front
    /// left, in front of where he stands.
    public static let benchBasketX = 1190.0
    public static let benchBasketY = 1792.0
}

/// How Pip stands on home's picture at one moment. Pure.
///
/// An act can move him, lift him, turn him, squash and stretch him, flip him and make him smaller, step his two feet,
/// which are cut apart from him, and bend him (`body`: his head, chest, ears, arms and tail, where his eyes look, and
/// his face).
public struct PipHomePose: Sendable, Equatable {
    /// Where his feet are on the ground, in the picture's pixels.
    public var x: Double
    public var y: Double
    /// Off the ground by this much; his shadow stays down.
    public var lift = 0.0
    /// Turned about his middle, in radians, clockwise.
    public var turn = 0.0
    /// Wider and taller than himself, from his feet: 1 is as drawn.
    public var stretchX = 1.0
    public var stretchY = 1.0
    /// 1 is his own size.
    public var size = 1.0
    /// The picture has him facing right.
    public var facesLeft = false
    /// His bending parts, where his eyes look, and his face (`PipBody`).
    public var body = PipBody.rest
    /// How much of his shadow shows: 1 on the ground, 0 when he is far off it or out of sight.
    public var shadow = 1.0
    /// His feet, which are cut apart from him so they can step (`PipFeet`).
    public var feet = PipFeet.Pair.still

    public init(x: Double, y: Double) {
        self.x = x
        self.y = y
    }

    /// As the picture has him.
    public static let rest = PipHomePose(x: PipHome.standX, y: PipHome.standY)

    /// Whether a place in the picture is on him: his tail is behind him (on his left as drawn, his right facing left).
    public func contains(x px: Double, y py: Double) -> Bool {
        guard px.isFinite, py.isFinite else { return false }
        let feet = y - lift
        let behind = 150 * size
        let ahead = 90 * size
        let left = facesLeft ? x - ahead : x - behind
        let right = facesLeft ? x + behind : x + ahead
        return px >= left && px <= right && py >= feet - 265 * size && py <= feet + 12
    }
}

/// One of Pip's paws: a point of his close-up drawing, and the layer that carries it.
public enum PipPaw: Sendable, Equatable {
    /// His near paw, on his tummy at rest.
    case near
    /// His far paw reaching out, as it grips the ladle's handle.
    case far
    /// His far paw hanging at rest, when it holds nothing.
    case farRest

    var point: PipBendPoint {
        switch self {
        case .near: PipBendPoint(465, 523)
        case .far: PipBendPoint(632, 410)
        case .farRest: PipBendPoint(590, 497)
        }
    }

    var limb: PipLimb {
        switch self {
        case .near: .nearArm
        case .far: .farArm
        case .farRest: .farArmRest
        }
    }
}

extension PipHomePose {
    /// A point of his drawing (his close-up's pixels, `pip-from-van.jpg`), where it is on home's picture now. It is
    /// bent with his body (`PipBend`, through `limb`'s layer), stretched from his feet, sized, flipped and placed with
    /// him. His feet are at (490, 680) in the close-up, which is drawn at half size at home. A whole-body `turn` is
    /// not counted. That is harmless while the acts that place things with it set no turn, and Task 23 removes `turn`.
    public func place(_ point: PipBendPoint, limb: PipLimb) -> (x: Double, y: Double) {
        let bent = PipBend(body: body, limb: limb).forward(point)
        let across = (bent.x - 490) / 2 * size * stretchX
        let down = (bent.y - 680) / 2 * size * stretchY
        return (x + (facesLeft ? -across : across), y - lift + down)
    }

    /// One of his paws, where it is on home's picture now.
    public func paw(_ which: PipPaw) -> (x: Double, y: Double) {
        place(which.point, limb: which.limb)
    }

    /// His reaching paw, where it grips the ladle's handle, a rake or a caught leaf.
    public var paw: (x: Double, y: Double) {
        paw(.far)
    }

    /// The top of his head, between his ears, where it is on home's picture now.
    public var headTop: (x: Double, y: Double) {
        place(PipBendPoint(526, 172), limb: .none)
    }
}

/// Something beside Pip in an act: a heart, a music note, a "z", a rake, a leaf.
public struct PipProp: Sendable, Equatable {
    public enum Kind: Sendable, Hashable {
        case heart
        case note
        case zed
        /// Placed by the top of its handle, where it is held.
        case rake
        /// One of the three leaf colours: 0, 1 or 2.
        case leaf(Int)
    }

    public var kind: Kind
    /// Its middle (the rake: its grip), in the picture's pixels.
    public var x: Double
    public var y: Double
    public var turn: Double
    /// 1 is its own size.
    public var size: Double
    public var opacity: Double
    /// Drawn over Pip, not behind him.
    public var inFront: Bool

    public init(_ kind: Kind, x: Double, y: Double, turn: Double = 0, size: Double = 1, opacity: Double = 1, inFront: Bool = true) {
        self.kind = kind
        self.x = x
        self.y = y
        self.turn = turn
        self.size = size
        self.opacity = min(1, max(0, opacity))
        self.inFront = inFront
    }
}

/// The rake's drawing (`VanPipRake`, 120 by 300 px on home's picture), for holding it and for keeping its tines on
/// the lawn. Measured from that picture's own pixels, down its handle from the handle's top and out from its middle.
public enum PipRake {
    public static let length = 300.0
    /// Where he grips it. (It was 45: the handle's top crossed his cheek and his far eye.)
    public static let grip = 12.0
    /// Its head is a fan of seven tines. Where the two outer ones end: how far down, and how far to either side.
    public static let head = 270.0
    public static let halfWidth = 42.0
    /// How much further down the middle one ends.
    public static let tines = 20.0

    /// Where each tine ends, left to right.
    private static let ends: [(across: Double, down: Double)] = [
        (-halfWidth, head), (-31, 280), (-18, 286), (0, head + tines), (18, 286), (31, 280), (halfWidth, head),
    ]

    /// The ends of its seven tines, for a rake gripped at (`x`, `y`) and turned by `turn` about its grip, the way
    /// `VanPipLayer` draws it (clockwise on the screen).
    public static func ground(x: Double, y: Double, turn: Double, size: Double = 1) -> [(x: Double, y: Double)] {
        ends.map { end in
            let reach = end.down - grip
            return (
                x + size * (end.across * cos(turn) - reach * sin(turn)),
                y + size * (end.across * sin(turn) + reach * cos(turn))
            )
        }
    }
}

/// One frame of Pip at home: himself and whatever is with him.
public struct PipScene: Sendable, Equatable {
    /// His small wicker basket, the one he fills in the maple (spec `2026-11-29-pip-films-design.md` §2.1).
    public enum Basket: Sendable, Equatable {
        /// On the bench by the door, waiting for the next session.
        case bench
        /// In his paw, with this many leaves heaped in it (0 to `PipBasket.heapSlots`), tipped forward by `tip` radians
        /// about where he holds its handle (0 hangs straight).
        case carried(heap: Int, tip: Double)
        /// Not at home: with him in the maple.
        case away
    }

    public var pose: PipHomePose
    public var props: [PipProp]
    /// nil while the ladle hangs on its knob; in his paw, how far round it has turned (radians, clockwise).
    public var ladleTurn: Double?
    /// He is in the leaf basket: its front and the leaves heaped at it are drawn over him.
    public var inBasket: Bool
    public var basket: Basket
    /// Picked up and carried by a finger (`PipCarry.held`).
    public var isHeld: Bool
    /// How far his far paw is out to grip something an act puts in it (a caught leaf, a rake), 0 to 1.
    public var grip: Double
    /// How far he has let go of the ladle's handle, 0 to 1: to use both paws at his spot (juggling, dancing, the stretch
    /// before his nap), around a hop or a trip away from it, and while he is held and all the way home once let go, until
    /// he has turned round to it.
    public var letGo: Double
    /// How far his far paw is out while one stretch of what he does hands over to the next (`PipStage`), which knows how
    /// far out it was before; nil at any other time, when what he does now says it (`handOut`).
    var handingOver: Double?

    public init(
        pose: PipHomePose = .rest, props: [PipProp] = [], ladleTurn: Double? = nil, inBasket: Bool = false, basket: Basket = .bench,
        isHeld: Bool = false, grip: Double = 0, letGo: Double = 0
    ) {
        self.pose = pose
        self.props = props
        self.ladleTurn = ladleTurn
        self.inBasket = inBasket
        self.basket = basket
        self.isHeld = isHeld
        self.grip = grip
        self.letGo = letGo
    }

    /// As the picture has it.
    public static let rest = PipScene()

    /// How far his far paw is out (1), as the picture draws it gripping the ladle, rather than hanging at his side (0)
    /// (the owner, 29 Nov 2026: the hand comes out only when he holds the big spoon). Out with the ladle in his paw or
    /// his basket in it, and as far as `grip` has it out for something an act puts in it. At his spot, where the ladle
    /// hangs by his paw, it is out as far as `letGo` leaves it: that brings it off and back gently in an act, and at the
    /// end of his way home. Away from his spot it is never on the ladle: it goes from 4 to 20 px off, across or up, so
    /// walking back from the cat it comes out over his last few steps. Picked up, his paws hang. While he goes from one
    /// thing to the next the stage says how far (`handingOver`).
    public var handOut: Double {
        if let handingOver { return handingOver }
        if isHeld { return 0 }
        if ladleTurn != nil { return 1 }
        if case .carried = basket { return 1 }
        let gripping = grip.isFinite ? min(1, max(0, grip)) : 0
        let free = letGo.isFinite ? min(1, max(0, letGo)) : 0
        // How far his feet are from where he stands at the ladle, across and up: he lets go as he leaves the ground.
        let away = hypot(pose.x - PipHome.standX, pose.y - pose.lift - PipHome.standY)
        guard away.isFinite else { return gripping }
        return max(gripping, (1 - free) * (1 - min(1, max(0, (away - 4) / 16))))
    }
}

/// Pip when he isn't doing anything (spec `2026-11-30-pip-alive-design.md` §2.2, §2.3). He breathes, his head rising and
/// falling with each breath; his tail swishes and his far ear flicks. His eyes go to a new spot every 2 to 4.5 s, and on
/// every second look his head follows them 0.15 s later, up to 6°, his ears perking or drooping a moment after. Now and
/// then a face passes, more often in the evening. Something near him (`PipAttention`) can catch his eye. While a passing
/// face has his eyes closed he looks at nothing new: his gaze, head and ears wait until they are open. Blinks are laid
/// on top (`PipBlink`). Pure: the same moment is always the same frame.
public enum PipIdle {
    /// His pose at his spot.
    public static func pose(at time: Double, evening: Bool = false, attention: PipAttention = .none) -> PipHomePose {
        let t = clock(time)
        var pose = PipHomePose.rest
        let breath = sin(2 * .pi * t / 3.4)
        pose.stretchY = 1 + 0.012 * breath
        pose.stretchX = 1 - 0.006 * breath
        pose.body = body(at: time, evening: evening, attention: attention, from: .rest)
        return pose
    }

    /// His body alone, with nothing catching his eye: for anywhere he idles, at home or in the maple between catches.
    /// Blinks are not laid on.
    public static func body(at time: Double, evening: Bool = false) -> PipBody {
        body(at: time, evening: evening, attention: .none, from: .rest)
    }

    /// When his idle face changes near `time`, on `time`'s own clock, for blinks to keep clear of.
    public static func faceChanges(around time: Double, evening: Bool) -> [Double] {
        let t = clock(time)
        let offset = time.isFinite ? time - t : 0
        return PipFaceTrack(faceKeys(around: t, evening: evening)).changes.map { $0 + offset }
    }

    /// His pose at his spot with his blinks laid on (`PipBlink`), clear of his passing faces: for anywhere that shows him
    /// idling by himself.
    public static func blinkingPose(at time: Double, evening: Bool = false) -> PipHomePose {
        var idle = pose(at: time, evening: evening)
        idle.body.face = PipBlink.applied(to: idle.body.face, at: time, avoiding: faceChanges(around: time, evening: evening))
        return idle
    }

    static func body(at time: Double, evening: Bool, attention: PipAttention, from pose: PipHomePose) -> PipBody {
        let t = clock(time)
        let degree = PipCurve.degree
        let own = look(at: t, evening: evening)
        var gaze = own.gaze
        var head = own.head
        var earHead = look(at: t - earLag, evening: evening).head
        // Whatever catches his eye takes it, each look over the ones beneath; his head follows 0.15 s later, and his
        // ears a moment after that. While a passing face has his eyes closed, nothing does.
        let lags = [0, headLag, headLag + earLag]
        let seen = attention.looks(atEach: lags.map { time - $0 }, from: pose)
        let noticing = lags.map { notices(at: t - $0, evening: evening) }
        for eyes in seen[0] {
            let weight = eyes.weight * noticing[0]
            gaze = PipGaze(x: PipCurve.mix(gaze.x, eyes.gaze.x, weight), y: PipCurve.mix(gaze.y, eyes.gaze.y, weight))
        }
        for late in seen[1] {
            head = PipCurve.mix(head, 6 * degree * late.gaze.y, late.weight * late.head * noticing[1])
        }
        for later in seen[2] {
            earHead = PipCurve.mix(earHead, 6 * degree * later.gaze.y, later.weight * later.head * noticing[2])
        }
        var body = PipBody()
        body.gaze = gaze.clamped()
        body.head = head - 0.5 * degree * sin(2 * .pi * t / 3.4)
        // His ears perk as he looks up and droop as he looks down, a moment after his head.
        let perk = -earHead / (6 * degree)
        body.nearEar = 5 * degree * perk
        body.farEar = -5 * degree * perk + ear(t)
        body.tail = tail(t)
        body.face = face(at: time, evening: evening)
        return body
    }

    // MARK: Looks

    /// Where he looks when nothing catches his eye, in his own picture (he stands facing right). The even ones go with
    /// a turn of his head: ahead, up at the maple, down. The odd ones are his eyes alone: toward you, toward the pot,
    /// at the cat.
    private static let spots = [
        PipGaze(x: 0.75, y: 0.05), PipGaze(x: 0, y: 0), PipGaze(x: -0.55, y: -0.8),
        PipGaze(x: -0.8, y: -0.5), PipGaze(x: 0.15, y: 0.85), PipGaze(x: -0.85, y: 0.45),
    ]
    /// One look in each stretch this long, somewhere in its first `lookSpread` seconds: 2 to 4.5 s apart.
    private static let lookEvery = 3.25
    private static let lookSpread = 1.25
    private static let lookApart = lookEvery - lookSpread
    /// His head follows his eyes this much later, over `headTurn`, and his ears follow his head this much later.
    private static let headLag = 0.15
    private static let headTurn = 0.3
    private static let earLag = 0.1
    /// From the start of a look until his ears are still again.
    private static let lookTakes = headLag + headTurn + earLag

    /// When look `k` would start if nothing closed his eyes.
    private static func plannedStart(_ k: Int) -> Double {
        Double(k) * lookEvery + lookSpread * PipCurve.unit(k, 41)
    }

    /// When look `k` starts. One that would come while a passing face has his eyes closed, or would not be over by the
    /// time they close, waits until they are open again. The looks after it keep at least `lookApart` from it and each
    /// other, which puts them back on their planned times within four looks, well before the next face.
    private static func lookStart(_ k: Int, evening: Bool) -> Double {
        let planned = plannedStart(k)
        var start = planned
        for closing in closings(around: planned, evening: evening) {
            // The first look that waits for these closed eyes.
            let from = closing.shut - lookTakes
            var first = Int(((from - lookSpread) / lookEvery).rounded(.down))
            while plannedStart(first) < from { first += 1 }
            guard k >= first, plannedStart(first) < closing.open else { continue }
            start = max(start, closing.open + lookApart * Double(k - first))
        }
        return start
    }

    /// Even looks take an even spot and odd looks an odd one, so no two looks in a row are the same.
    private static func spot(_ k: Int) -> PipGaze {
        spots[2 * min(2, Int(PipCurve.unit(k, 42) * 3)) + (k.isMultiple(of: 2) ? 0 : 1)]
    }

    /// His head's tilt after look `k`: it follows every second look, up to 6°.
    private static func headAfter(_ k: Int) -> Double {
        6 * PipCurve.degree * spot(k.isMultiple(of: 2) ? k : k - 1).y
    }

    /// Where his eyes are at `t` (on the wrapped clock), and his head's tilt.
    static func look(at t: Double, evening: Bool = false) -> (gaze: PipGaze, head: Double) {
        var k = Int((t / lookEvery).rounded(.down))
        var start = lookStart(k, evening: evening)
        while start > t {
            k -= 1
            start = lookStart(k, evening: evening)
        }
        let eyes = PipCurve.ease(PipCurve.part(t, start, start + 0.08))
        let from = spot(k - 1)
        let to = spot(k)
        let gaze = PipGaze(x: PipCurve.mix(from.x, to.x, eyes), y: PipCurve.mix(from.y, to.y, eyes))
        let turning = PipCurve.ease(PipCurve.part(t, start + headLag, start + headLag + headTurn))
        return (gaze, PipCurve.mix(headAfter(k - 1), headAfter(k), turning))
    }

    /// How much something near him can take his eyes at `t` (on the wrapped clock): not at all while a passing face has
    /// them closed. It lets go early enough before they close for his head and ears, which come after his eyes, to be
    /// still by then, and comes back once they are open.
    private static func notices(at t: Double, evening: Bool) -> Double {
        let edge = 0.2
        return closings(around: t, evening: evening).reduce(1) { most, closing in
            min(most, 1 - PipCurve.window(t, closing.shut - headLag - earLag - edge, closing.open + edge, edge: edge))
        }
    }

    // MARK: Faces

    /// His idle face at `time` (blinks not laid on).
    static func face(at time: Double, evening: Bool) -> PipFaceMix {
        let t = clock(time)
        return PipFaceTrack(faceKeys(around: t, evening: evening)).mix(at: t)
    }

    /// His idle face keys around `start` and around `end`, on their clock, sorted: the face showing at `start` and the
    /// changes just after it, and those around `end`. The stage joins them to what comes before and after.
    static func faceKeys(from start: Double, until end: Double, evening: Bool) -> [(time: Double, face: PipFace)] {
        var keys: [(time: Double, face: PipFace)] = []
        for time in [start, end] where time.isFinite {
            let t = clock(time)
            let offset = time - t
            keys += faceKeys(around: t, evening: evening).map { (time: $0.time + offset, face: $0.face) }
        }
        return keys.sorted { $0.time < $1.time }
    }

    /// One of his passing faces (spec §2.3): every 20 to 40 s content for 2 s or cheeky for 1.5 s; in the evening every 12
    /// to 25 s, two times in three sleepy for 3 s.
    private static func passing(_ index: Int, evening: Bool) -> (face: PipFace, start: Double, seconds: Double) {
        let salt = evening ? 30 : 20
        let start = Double(index) * faceEvery(evening) + (evening ? 6.5 : 10) * PipCurve.unit(index, salt)
        let roll = PipCurve.unit(index, salt + 1)
        if evening && roll < 2.0 / 3 { return (.sleepy, start, 3) }
        return roll < (evening ? 5.0 / 6 : 0.5) ? (.content, start, 2) : (.cheeky, start, 1.5)
    }

    /// One passing face comes in each stretch this long.
    private static func faceEvery(_ evening: Bool) -> Double {
        evening ? 18.5 : 30
    }

    /// His idle faces near `t` on the wrapped clock: as drawn, but for the passing ones. The next stretch's face is in it
    /// too: it can come just after the stretch `t` is in ends.
    private static func faceKeys(around t: Double, evening: Bool) -> [(time: Double, face: PipFace)] {
        let k = Int((t / faceEvery(evening)).rounded(.down))
        var keys: [(time: Double, face: PipFace)] = []
        for index in k - 1 ... k + 1 {
            let (face, start, seconds) = passing(index, evening: evening)
            keys.append((start - 1, .asDrawn))
            keys.append((start, face))
            keys.append((start + seconds, .asDrawn))
        }
        return keys
    }

    /// When passing faces near `t` (on the wrapped clock) have his eyes closed: from when they start to close until they
    /// are open again. Only content closes both: cheeky winks, and sleepy is half open.
    private static func closings(around t: Double, evening: Bool) -> [(shut: Double, open: Double)] {
        let k = Int((t / faceEvery(evening)).rounded(.down))
        return (k - 1 ... k + 1).compactMap { index in
            let (face, start, seconds) = passing(index, evening: evening)
            return face.eyesClosed ? (start, start + seconds + PipFaceTrack.dissolve) : nil
        }
    }

    // MARK: Breath, tail and ear

    /// The time, wrapped every billion seconds (about 31 years) rather than held there, so he never stops in 2032.
    private static func clock(_ time: Double) -> Double {
        guard time.isFinite else { return 0 }
        let t = time.truncatingRemainder(dividingBy: 1e9)
        return t < 0 ? t + 1e9 : t
    }

    /// A slow swish with a quicker one on top. Small: the tail's edge behind his back is painted, not his.
    private static func tail(_ t: Double) -> Double {
        0.034 * sin(2 * .pi * t / 2.7) + 0.012 * sin(2 * .pi * t / 0.95 + 1)
    }

    /// Two quick flicks, each starting and stopping gently, then stillness.
    private static func ear(_ t: Double) -> Double {
        let phase = t - 5.6 * (t / 5.6).rounded(.down)
        for start in [0.8, 1.15] where phase > start && phase < start + 0.2 {
            let flick = PipCurve.bump((phase - start) / 0.2)
            return 0.12 * flick * flick
        }
        return 0
    }
}

/// Which act comes next unprompted, and how long he waits first. Pure: the dice are the caller's.
public enum PipDirector {
    /// The first, with nothing before it, comes 3 to 7 seconds after home opens; then one every 6 to 12 seconds, so he
    /// never seems stuck in one place (the owner, 28 Nov 2026).
    public static func next(after last: PipAct?, roll: UInt64) -> (wait: Double, act: PipAct) {
        let acts = PipAct.unprompted.filter { $0 != last }
        let wait = last == nil ? 3 + Double(roll % 401) / 100 : 6 + Double(roll % 601) / 100
        return (wait, acts[Int((roll / 2001) % UInt64(acts.count))])
    }
}

/// Pip on home's picture over time (spec `2026-11-30-pip-alive-design.md` §2.2, §2.3, §2.9). He idles until something
/// happens: an act, a finger picking him up or letting him go, a tap, the evening coming or going. Each starts a new
/// stretch of what he does, and each part of him eases from the old stretch into the new over a quarter of a second;
/// his face changes one change at a time; he blinks on top of it all. He never looks round with his eyes shut: they
/// open before he looks at something new, and close once he has. Under Reduce Motion he stands as the picture has him
/// and only his face answers. Pure: the same moment of the same stage is always the same frame.
public struct PipStage: Sendable, Equatable {
    /// How long a hand-over from one stretch to the next takes.
    public static let handOver = 0.25
    /// Under Reduce Motion, how long he looks happy after a tap.
    public static let tapFace = 1.5
    /// A face change waits until this long after the one before it, so only one happens at a time.
    static let faceGap = 0.15
    /// Stretches over this long before the newest are let go: no hand-over or face change reaches back that far. So a frame
    /// asked for more than about 1.5 s before the newest change can be wrong: the stretch it eased from is gone.
    ///
    /// A moment further than this before the newest change means the clock has gone back, and he begins again (`begunAgain`).
    /// Nothing else is so far out of order: the screen's clock and the finger's differ by milliseconds, and home asks for an
    /// act at most a second ahead. A smaller step back rights itself within these two seconds.
    static let memory = 2.0
    /// A touch this soon after the last is let go, so his eyes are on the last before they go to the next.
    static let touchSpacing = 0.2
    /// This long after a touch his eyes, his head and his ears, which come last, are all on it, and the touches before it
    /// no longer show.
    private static let touchCovers = 0.6
    /// Where a stretch opens eyes that were shut as it began, his head and eyes wait this long before they go where it has
    /// them. By then his eyes are open, even if their change had to wait for the one before it.
    private static let eyesOpenFirst = faceGap + PipFaceTrack.dissolve / 2
    /// Where a stretch begins by shutting his open eyes, the change waits this long: they shut as the hand-over ends.
    private static let eyesShutLast = handOver - PipFaceTrack.dissolve / 2
    /// An idle face that would have his eyes shut sooner than this after he begins to idle is left out: he is still
    /// coming back to where he looks.
    private static let settles = handOver + faceGap + PipFaceTrack.dissolve
    /// In a hand-over his far paw is off what it held within `pawOff`, before that arm is up, and takes hold again only
    /// from `pawOn`, once the arm is down.
    private static let pawOff = 0.11
    private static let pawOn = 0.17
    /// Something this close to his far paw, in the picture's pixels, is in it.
    private static let atPaw = 20.0

    /// What he does in one stretch.
    enum Layer: Sendable, Equatable {
        case idle
        case act(PipAct)
        /// Picked up: his feet under the finger, which way he faces, and his size when picked up.
        case held(x: Double, y: Double, facesLeft: Bool, size: Double)
        /// Let go: his way home.
        case home(PipCarry.Return)
    }

    /// One stretch: what he does; its own clock's zero (`start`); when it took over (`entered`, later than `start` when
    /// a nap skips to its waking); and whether it is evening for it (for an act or his way home, for the idling after).
    struct Segment: Sendable, Equatable {
        var layer: Layer
        var start: Double
        var entered: Double
        var evening: Bool
        /// As it took over: he faced left, and his far paw held something of the old stretch's (the ladle he twirled, a
        /// rake, a caught leaf), not the hanging ladle.
        var facedLeft = false
        var heldSomething = false
    }

    /// The stretches that can still show, oldest first, and an act asked for a moment ahead.
    private(set) var segments = [Segment(layer: .idle, start: -.infinity, entered: -.infinity, evening: false)]
    private var evening = false
    /// The touches near him that can still show, oldest first.
    private(set) var touches: [PipAttention.Touch] = []
    private var lastTap: Double?
    /// When home's moving picture started, on the stage's clock: its falling leaves can catch his eye. nil: no leaves.
    public var ambienceStart: Double?

    public init() {}

    /// He is being held.
    public var isHeld: Bool {
        if case .held = segments[segments.count - 1].layer { return true }
        return false
    }

    /// The evening is on (`setEvening(_:at:)`).
    public var isEvening: Bool {
        evening
    }

    /// Picked up, or moved while held: whatever he was doing stops, and his feet are at `feet…`.
    public mutating func hold(at now: Double, feetX: Double, feetY: Double, velocityX: Double) {
        guard now.isFinite else { return }
        keepUp(with: now)
        let feet = HomeGround.clamp(x: feetX, y: feetY)
        // He faces the way he is dragged, once it is clearly one way.
        let dragged: Bool? = velocityX.isFinite && abs(velocityX) > 400 ? velocityX < 0 : nil
        let last = segments.count - 1
        if case let .held(_, _, facesLeft, size) = segments[last].layer {
            segments[last].layer = .held(x: feet.x, y: feet.y, facesLeft: dragged ?? facesLeft, size: size)
            return
        }
        // He keeps facing the way he was, at the size he was, whatever he was doing.
        let was = scene(at: now).pose
        let held = Layer.held(x: feet.x, y: feet.y, facesLeft: dragged ?? was.facesLeft, size: was.size)
        push(Segment(layer: held, start: now, entered: now, evening: evening))
    }

    /// Let go with his feet at `feet…`: he makes his way home.
    public mutating func drop(at now: Double, feetX: Double, feetY: Double) {
        keepUp(with: now)
        guard now.isFinite, case let .held(_, _, facesLeft, _) = segments[segments.count - 1].layer else { return }
        let way = PipCarry.Return(x: feetX, y: feetY, facesLeft: facesLeft)
        push(Segment(layer: .home(way), start: now, entered: now, evening: evening))
    }

    /// The act he is in the middle of.
    public func act(at now: Double) -> PipAct? {
        guard now.isFinite, case let .act(act) = current(at: now).layer else { return nil }
        return act
    }

    /// In an act, held, or on his way home.
    public func isBusy(at now: Double) -> Bool {
        guard now.isFinite else { return isHeld }
        if case .idle = current(at: now).layer { return false }
        return true
    }

    /// He starts an act, unless he is in the middle of one (`cuttingIn` starts it anyway). Never while he is held or on
    /// his way home. `now` can be a moment ahead (under `memory`): he idles until then, and picking him up or tapping him
    /// first wins.
    public mutating func play(_ act: PipAct, at now: Double, cuttingIn: Bool = false) {
        guard now.isFinite, !isHeld else { return }
        keepUp(with: now)
        switch current(at: now).layer {
        case .held, .home:
            return
        case .act where !cuttingIn:
            return
        case .act, .idle:
            break
        }
        push(Segment(layer: .act(act), start: now, entered: now, evening: evening))
    }

    /// He was tapped: idle, he hops; napping, he wakes (the nap goes on from its waking, eased into like any change); in
    /// the middle of anything else, he carries on. Under Reduce Motion he looks happy for a moment.
    public mutating func tapped(at now: Double) {
        guard now.isFinite else { return }
        keepUp(with: now)
        lastTap = now
        let segment = current(at: now)
        switch segment.layer {
        case .held, .home:
            return
        case .idle:
            play(.hop, at: now)
        case let .act(act):
            guard let wakes = act.wakesAt, now - segment.start < wakes else { return }
            push(Segment(layer: .act(act), start: now - wakes, entered: now, evening: segment.evening))
        }
    }

    /// A touch on home's picture near him but not on him, in its pixels: while he idles, he looks at it
    /// (`PipAttention`). One too far from his spot, or too soon after the last, is let go.
    public mutating func touched(at now: Double, x: Double, y: Double) {
        let touch = PipAttention.Touch(x: x, y: y, at: now)
        guard PipAttention.reaches(touch, from: .rest) else { return }
        keepUp(with: now)
        if let last = touches.last, now - last.at < Self.touchSpacing { return }
        touches.append(touch)
        // One is forgotten once the one after it has all of him.
        while touches.count > 1, touches[1].at <= now - Self.touchCovers { touches.removeFirst() }
    }

    /// The evening comes (`on`) or goes. Idle, his passing faces change at once, as any face changes; in an act or on his
    /// way home, from when he idles again.
    public mutating func setEvening(_ on: Bool, at now: Double) {
        guard now.isFinite, on != evening else { return }
        keepUp(with: now)
        evening = on
        for index in segments.indices where segments[index].entered > now { segments[index].evening = on }
        guard let newest = segments.lastIndex(where: { $0.entered <= now }) else { return }
        if case .idle = current(at: now).layer {
            segments.insert(Segment(layer: .idle, start: now, entered: now, evening: on), at: newest + 1)
            forget(at: now)
        } else {
            segments[newest].evening = on
        }
    }

    /// His face under Reduce Motion (spec §2.9): happy for 1.5 s after a tap, sleepy in the evening, otherwise as drawn.
    /// The app fades between them, since nothing else moves then.
    public func stillFace(at now: Double) -> PipFace {
        if let lastTap, now >= lastTap, now - lastTap < Self.tapFace { return .happy }
        return evening ? .sleepy : .asDrawn
    }

    /// The frame to draw. `still` (Reduce Motion) is the picture as it is, with only his face answering.
    public func scene(at now: Double, still: Bool = false) -> PipScene {
        if still {
            var scene = PipScene.rest
            if case let .held(x, y, facesLeft, _) = segments[segments.count - 1].layer {
                // Under the finger, as he is picked up: no kicks, no wriggle.
                scene = PipCarry.held(feetX: x, feetY: y, facesLeft: facesLeft, time: 0)
                scene.pose.body = .rest
            }
            scene.pose.body.face = .still(stillFace(at: now))
            return scene
        }
        guard now.isFinite else { return PipScene(pose: PipIdle.pose(at: now)) }
        let stretches = timeline(at: now)
        let track = faceTrack(stretches, at: now)
        var scene = blended(stretches, upTo: Self.newest(of: stretches, at: now), at: now, track)
        scene.pose.body.face = PipBlink.applied(to: track.mix(at: now), at: now, avoiding: track.changes)
        return scene
    }

    /// His face at `now` with no blink laid on.
    func face(at now: Double) -> PipFaceMix {
        faceTrack(at: now).mix(at: now)
    }

    /// His faces as one track, as the stage stands at `now`.
    func faceTrack(at now: Double) -> PipFaceTrack {
        guard now.isFinite else { return PipFaceTrack([(time: 0, face: .asDrawn)]) }
        return faceTrack(timeline(at: now), at: now)
    }

    // MARK: The stretches

    /// The stretches as `now` has them, with the idling after each act or way home put in, whether or not they have begun.
    private func timeline(at now: Double) -> [Segment] {
        let segments = wentBack(to: now) ? begunAgain(at: now) : segments
        var all: [Segment] = []
        for (index, segment) in segments.enumerated() {
            all.append(segment)
            guard let seconds = Self.seconds(of: segment.layer) else { continue }
            let end = max(segment.entered, segment.start + seconds)
            let next = index + 1 < segments.count ? segments[index + 1].entered : .infinity
            if end < next {
                all.append(Segment(layer: .idle, start: end, entered: end, evening: segment.evening))
            }
        }
        return all
    }

    /// Which of `stretches` he is in at `now`: the last that has begun. Before the first, the first.
    private static func newest(of stretches: [Segment], at now: Double) -> Int {
        stretches.lastIndex { $0.entered <= now } ?? 0
    }

    /// What he is doing at `now`.
    private func current(at now: Double) -> Segment {
        let stretches = timeline(at: now)
        return stretches[Self.newest(of: stretches, at: now)]
    }

    private static func seconds(of layer: Layer) -> Double? {
        switch layer {
        case .idle, .held:
            return nil
        case let .act(act):
            return act.seconds
        case let .home(way):
            return way.seconds
        }
    }

    /// A new stretch begins, in place of any asked for after it. One from before all he remembers is let go.
    private mutating func push(_ segment: Segment) {
        guard segment.entered >= segments[0].entered else { return }
        var segment = segment
        let was = scene(at: segment.entered)
        segment.facedLeft = was.pose.facesLeft
        segment.heldSomething = was.ladleTurn != nil || was.grip > 0
        segments.removeAll { $0.entered > segment.entered }
        segments.append(segment)
        forget(at: segment.entered)
    }

    /// Lets go of the stretches nothing can reach any more at `now`.
    private mutating func forget(at now: Double) {
        while segments.count > 1, segments[1].entered <= now - Self.memory { segments.removeFirst() }
    }

    // MARK: The clock going back

    /// Whether `now` is so far before the newest change that the clock must have gone back since (`memory`).
    private func wentBack(to now: Double) -> Bool {
        let newest = segments[segments.count - 1]
        return now < (newest.entered.isFinite ? newest.entered : newest.start) - Self.memory
    }

    /// The stretches he begins again with at `now`: idling; or, held, still under the finger, as he was when picked up.
    private func begunAgain(at now: Double) -> [Segment] {
        let newest = segments[segments.count - 1]
        guard case .held = newest.layer else {
            return [Segment(layer: .idle, start: -.infinity, entered: -.infinity, evening: evening)]
        }
        return [Segment(layer: newest.layer, start: now, entered: -.infinity, evening: evening)]
    }

    /// Before a change at `now`: if the clock has gone back, forgets what is now ahead of it, which would otherwise hold him
    /// up until the clock caught up. The evening stays as it is, and so does when home's leaves began.
    private mutating func keepUp(with now: Double) {
        guard now.isFinite else { return }
        if wentBack(to: now) { segments = begunAgain(at: now) }
        if let last = touches.last, now < last.at - Self.memory { touches = [] }
        if let tap = lastTap, now < tap - Self.memory { lastTap = nil }
    }

    // MARK: Hand-overs

    /// The frame at `now` from stretch `index`, eased in from the ones before it over `handOver`. `track` is his joined
    /// faces (`faceTrack`).
    private func blended(_ stretches: [Segment], upTo index: Int, at now: Double, _ track: PipFaceTrack) -> PipScene {
        let segment = stretches[index]
        let own = frame(of: segment, at: now)
        let since = now - segment.entered
        guard index > 0, since < Self.handOver + Self.eyesOpenFirst else { return own }
        let wait = opensEyes(segment, track) ? Self.eyesOpenFirst : 0
        guard since < Self.handOver + wait else { return own }
        let before = blended(stretches, upTo: index - 1, at: now, track)
        var scene = Self.handedOver(from: before, to: own, PipCurve.smoother(since / Self.handOver))
        if wait > 0 {
            // His eyes open first, and then he looks.
            let looks = PipCurve.smoother((since - wait) / Self.handOver)
            let (a, b) = (before.pose.body, own.pose.body)
            scene.pose.body.head = PipCurve.mix(a.head, b.head, looks)
            scene.pose.body.gaze = Self.mix(a.gaze, b.gaze, looks)
        }
        if since < Self.handOver { Self.handOverPaw(&scene, from: before, to: own, segment, since: since) }
        return scene
    }

    /// Whether `segment` begins with his eyes shut, or shutting, and opens them. An act that means them shut (asleep,
    /// dancing) doesn't.
    private func opensEyes(_ segment: Segment, _ track: PipFaceTrack) -> Bool {
        guard let index = track.keys.lastIndex(where: { $0.time <= segment.entered }) else { return false }
        let key = track.keys[index]
        let stillOpening = index > 0 && track.keys[index - 1].face.eyesClosed && segment.entered - key.time < PipFaceTrack.dissolve / 2
        guard key.face.eyesClosed || stillOpening else { return false }
        return !Self.first(of: faceKeys(of: segment, until: segment.entered), at: segment.entered).eyesClosed
    }

    /// One stretch's own frame at `now`. An act or a way home that has ended stays as it ended.
    private func frame(of segment: Segment, at now: Double) -> PipScene {
        switch segment.layer {
        case .idle:
            let attention = PipAttention(touches: touches, ambienceStart: ambienceStart)
            return PipScene(pose: PipIdle.pose(at: now, evening: segment.evening, attention: attention))
        case let .act(act):
            return act.scene(at: min(now - segment.start, act.seconds))
        case let .held(x, y, facesLeft, size):
            return PipCarry.held(feetX: x, feetY: y, facesLeft: facesLeft, time: now - segment.start, size: size)
        case let .home(way):
            return way.scene(at: min(now - segment.start, way.seconds))
        }
    }

    /// From `before` to `after`, `amount` of the way: his bending parts, where he looks, his stretch, his grip and how
    /// far he has let go of the ladle ease across, and so do his feet's steps and how much his shadow shows; where he
    /// is, his size and which way he faces are already the new stretch's; the old stretch's props fade.
    static func handedOver(from before: PipScene, to after: PipScene, _ amount: Double) -> PipScene {
        var scene = after
        let (a, b) = (before.pose.body, after.pose.body)
        func mix(_ x: Double, _ y: Double) -> Double {
            PipCurve.mix(x, y, amount)
        }
        func mix(_ x: PipFeet.Foot, _ y: PipFeet.Foot) -> PipFeet.Foot {
            PipFeet.Foot(lift: mix(x.lift, y.lift), tilt: mix(x.tilt, y.tilt))
        }
        scene.pose.body.head = mix(a.head, b.head)
        scene.pose.body.chest = mix(a.chest, b.chest)
        scene.pose.body.nearEar = mix(a.nearEar, b.nearEar)
        scene.pose.body.farEar = mix(a.farEar, b.farEar)
        scene.pose.body.nearArm = mix(a.nearArm, b.nearArm)
        scene.pose.body.farArm = mix(a.farArm, b.farArm)
        scene.pose.body.tail = mix(a.tail, b.tail)
        scene.pose.body.gaze = Self.mix(a.gaze, b.gaze, amount)
        scene.pose.stretchX = mix(before.pose.stretchX, after.pose.stretchX)
        scene.pose.stretchY = mix(before.pose.stretchY, after.pose.stretchY)
        scene.pose.feet = PipFeet.Pair(near: mix(before.pose.feet.near, after.pose.feet.near), far: mix(before.pose.feet.far, after.pose.feet.far))
        scene.pose.shadow = mix(before.pose.shadow, after.pose.shadow)
        scene.grip = mix(before.grip, after.grip)
        scene.letGo = mix(before.letGo, after.letGo)
        if amount < 1 {
            scene.props = before.props.map { prop in
                var fading = prop
                fading.opacity *= 1 - amount
                return fading
            } + after.props
        }
        return scene
    }

    private static func mix(_ a: PipGaze, _ b: PipGaze, _ amount: Double) -> PipGaze {
        PipGaze(x: PipCurve.mix(a.x, b.x, amount), y: PipCurve.mix(a.y, b.y, amount))
    }

    /// How far out his far paw is, `since` seconds into the hand-over to `segment`. It lets go first and takes hold last,
    /// so it is never on the ladle while its arm is up. On the ladle before and after, it stays there. Turned round to
    /// face the other way, it is down at once: what it held is behind him now. Something else it held (a ladle he was
    /// twirling, a rake, a caught leaf) stays at it until it has let go; a rake or a leaf is gone with it.
    private static func handOverPaw(_ scene: inout PipScene, from before: PipScene, to after: PipScene, _ segment: Segment, since: Double) {
        let off = PipCurve.smoother(PipCurve.part(since, 0, pawOff))
        let on = PipCurve.smoother(PipCurve.part(since, pawOn, handOver))
        let was = segment.facedLeft == after.pose.facesLeft ? before.handOut : 0
        if segment.heldSomething {
            scene.handingOver = was * (1 - off) + after.handOut * on
            if after.ladleTurn == nil, was > 0, since < pawOff { scene.ladleTurn = before.ladleTurn }
            let (from, to) = (before.pose.paw, scene.pose.paw)
            for (index, prop) in before.props.enumerated() where hypot(prop.x - from.x, prop.y - from.y) < atPaw {
                scene.props[index].x += to.x - from.x
                scene.props[index].y += to.y - from.y
                scene.props[index].opacity = was > 0 ? prop.opacity * (1 - off) : 0
            }
        } else {
            scene.handingOver = (1 - (1 - was) * (1 - on)) * (1 - (1 - after.handOut) * off)
        }
    }

    // MARK: His face

    /// Each stretch's own face keys, and at each hand-over the face of the stretch coming in, joined into one track. The
    /// coming keys are in it too, so a blink can keep clear of them. A change waits until `faceGap` after the one before
    /// it, so only one happens at a time and none pops; one that would wait past the next key is skipped, since the next
    /// would replace it before it showed.
    private func faceTrack(_ stretches: [Segment], at now: Double) -> PipFaceTrack {
        var keys: [(time: Double, face: PipFace, entering: Bool)] = []
        for (index, segment) in stretches.enumerated() {
            let next = index + 1 < stretches.count ? stretches[index + 1].entered : .infinity
            let own = faceKeys(of: segment, until: max(segment.entered, min(now, next)))
            if segment.entered.isFinite {
                // It comes in with the face it has at that moment.
                keys.append((segment.entered, Self.first(of: own, at: segment.entered), true))
            }
            keys += own.filter { $0.time > segment.entered && $0.time < next }.map { ($0.time, $0.face, false) }
        }
        var joined: [(time: Double, face: PipFace)] = []
        var lastChange = -Double.infinity
        for (index, key) in keys.enumerated() {
            guard let showing = joined.last?.face else {
                joined.append((key.time, key.face))
                continue
            }
            guard key.face != showing else { continue }
            // Coming in with eyes shut, he shuts them once he is done looking.
            let shuts = key.entering && key.face.eyesClosed && !showing.eyesClosed
            let time = max(key.time + (shuts ? Self.eyesShutLast : 0), lastChange + Self.faceGap)
            if index + 1 < keys.count, time >= keys[index + 1].time { continue }
            joined.append((time: time, face: key.face))
            lastChange = time
        }
        return PipFaceTrack(joined)
    }

    /// The face `keys` show at `time`.
    private static func first(of keys: [(time: Double, face: PipFace)], at time: Double) -> PipFace {
        (keys.last { $0.time <= time } ?? keys.first)?.face ?? .asDrawn
    }

    /// One stretch's face keys on the stage's clock.
    private func faceKeys(of segment: Segment, until end: Double) -> [(time: Double, face: PipFace)] {
        switch segment.layer {
        case .idle:
            // Coming back to idling, he doesn't shut his eyes, or keep them shut, before he is back where he looks.
            return PipIdle.faceKeys(from: segment.entered, until: end, evening: segment.evening)
                .filter { !($0.face.eyesClosed && $0.time < segment.entered + Self.settles) }
        case let .act(act):
            return Self.keys(of: act.faces, from: segment.start)
        case .held:
            return Self.keys(of: PipCarry.heldFaces, from: segment.start)
        case let .home(way):
            return Self.keys(of: way.faces, from: segment.start)
        }
    }

    private static func keys(of track: PipFaceTrack, from start: Double) -> [(time: Double, face: PipFace)] {
        guard !track.keys.isEmpty else { return [(time: start, face: .asDrawn)] }
        return track.keys.map { (time: start + $0.time, face: $0.face) }
    }
}

extension PipScene {
    /// How much of each of his two far-arm drawings shows for a `handOut`: they cross-fade, so the hanging arm is
    /// gone exactly as the reaching one arrives (drawn solid until then, he had three arms for a moment).
    public static func farArms(handOut: Double) -> (resting: Double, reaching: Double) {
        let out = handOut.isFinite ? min(1, max(0, handOut)) : 0
        return (1 - out, out)
    }
}
