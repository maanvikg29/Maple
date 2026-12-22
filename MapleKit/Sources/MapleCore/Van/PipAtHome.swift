import Foundation

/// Marks on home's picture, in its own pixels (`VanCanvas.home`), that Pip's acts are built around.
public enum PipHome {
    /// Where his feet stand in the picture.
    public static let standX = 1185.0
    public static let standY = 1650.0
    /// His reaching paw, from his feet: where the ladle's handle is, and where a rake is held.
    public static let pawX = 71.0
    public static let pawY = -135.0
    /// The middle of him, from his feet: a touch this close to it catches his eye (`PipAttention`).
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
/// An act can move him, lift him, squash and stretch him, flip him and make him smaller, step his two feet, which are
/// cut apart from him, and bend him (`body`: his head, chest, ears, arms and tail, where his eyes look, and his face).
/// He never turns as a whole; he bends instead (the owner, 29 Nov 2026: "remove pip doing rotation").
public struct PipHomePose: Sendable, Equatable {
    /// Where his feet are on the ground, in the picture's pixels.
    public var x: Double
    public var y: Double
    /// Off the ground by this much; his shadow stays down.
    public var lift = 0.0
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

/// The small basket in his paw at home: where his far paw holds its handle, and where its foot hangs from there.
public enum PipBasketHold {
    /// In his close-up (`PipSquare.grip`), carried by his far arm.
    public static let grip = PipBendPoint(636, 430)
    /// From the grip to the middle of the basket's foot, in close-up px, facing right, hanging straight.
    public static let hang = (x: 48.0, y: 260.0)

    /// The top of the handle of the basket waiting on the bench (`PipHome.benchBasketX`), on home's picture. Home has it as
    /// it was drawn, turned as he holds it facing right. In the films it stands turned the other way (`facesLeft`), its
    /// handle leaning toward him, since that is how he takes it and sets it down.
    public static func waiting(facesLeft: Bool) -> (x: Double, y: Double) {
        (PipHome.benchBasketX + (facesLeft ? 1 : -1) * hang.x / 2, PipHome.benchBasketY - hang.y / 2)
    }

    /// Where the grip is on home's picture.
    public static func hold(_ pose: PipHomePose) -> (x: Double, y: Double) {
        pose.place(grip, limb: .farArm)
    }

    /// A point of the basket, given from its grip in home px facing right, for a basket turned by `tip` about the
    /// grip (clockwise facing right, mirrored with him).
    public static func point(_ pose: PipHomePose, tip: Double, x: Double, y: Double) -> (x: Double, y: Double) {
        let at = hold(pose)
        let side = pose.facesLeft ? -1.0 : 1.0
        let (c, s) = (cos(tip), sin(tip))
        // It stretches with him, as his figure is drawn.
        return (at.x + side * pose.size * pose.stretchX * (x * c - y * s), at.y + pose.size * pose.stretchY * (x * s + y * c))
    }

    /// The middle of the basket's foot: what stands on the bench when he sets it down.
    public static func foot(_ pose: PipHomePose, tip: Double = 0) -> (x: Double, y: Double) {
        point(pose, tip: tip, x: hang.x / 2, y: hang.y / 2)
    }
}

extension PipHomePose {
    /// A point of his drawing (his close-up's pixels, `pip-from-van.jpg`), where it is on home's picture now. It is
    /// bent with his body (`PipBend`, through `limb`'s layer), stretched from his feet, sized, flipped and placed with
    /// him. His feet are at (490, 680) in the close-up, which is drawn at half size at home.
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
    /// The basket in his paw is drawn in front of him, and the paw that holds it: while he tips it out. It changes over only
    /// as it hangs straight, where hardly any of it is over him.
    public var basketInFront = false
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
    static func tail(_ t: Double) -> Double {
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

extension PipScene {
    /// How much of each of his two far-arm drawings shows for a `handOut`: they cross-fade, so the hanging arm is
    /// gone exactly as the reaching one arrives (drawn solid until then, he had three arms for a moment).
    public static func farArms(handOut: Double) -> (resting: Double, reaching: Double) {
        let out = handOut.isFinite ? min(1, max(0, handOut)) : 0
        return (1 - out, out)
    }
}
