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
    /// walking back from the cat it comes out over his last few steps. Picked up, his paws hang.
    public var handOut: Double {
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

/// Pip is never quite still: he breathes, his tail swishes and one ear flicks. Pure: the same moment is always
/// the same frame.
public enum PipIdle {
    public static func pose(at time: Double) -> PipHomePose {
        let t = clock(time)
        var pose = PipHomePose.rest
        let breath = sin(2 * .pi * t / 3.4)
        pose.stretchY = 1 + 0.012 * breath
        pose.stretchX = 1 - 0.006 * breath
        pose.body.tail = tail(t)
        pose.body.farEar = ear(t)
        pose.body.face = .still(blinking(t) ? .content : .asDrawn)
        return pose
    }

    /// His tail and ear go on while he does something else, and he blinks.
    public static func liven(_ pose: inout PipHomePose, at time: Double) {
        let t = clock(time)
        let shut = pose.body.face.main.eyesClosed
        pose.body.tail += tail(t) * (shut ? 0.4 : 1)
        pose.body.farEar += shut ? 0 : ear(t)
        if blinking(t), pose.body.face.main.eyesOpen {
            pose.body.face = .still(pose.body.face.main.blinking)
        }
    }

    /// A blink of 0.12 seconds every 3 to 5 seconds, its moment in each stretch set by the stretch alone.
    private static func blinking(_ t: Double) -> Bool {
        let stretch = 4.0
        let index = (t / stretch).rounded(.down)
        let within = t - index * stretch
        let at = 0.4 + 3.2 * (0.5 + 0.5 * sin(index * 12.9898))
        return within >= at && within < at + 0.12
    }

    /// The time, wrapped every billion seconds (about 31 years) rather than held there, so he never stops in 2032.
    private static func clock(_ time: Double) -> Double {
        time.isFinite ? abs(time).truncatingRemainder(dividingBy: 1e9) : 0
    }

    /// A slow swish with a quicker one on top. Small: the tail's edge behind his back is painted, not his.
    private static func tail(_ t: Double) -> Double {
        0.034 * sin(2 * .pi * t / 2.7) + 0.012 * sin(2 * .pi * t / 0.95 + 1)
    }

    /// Two quick flicks, then stillness.
    private static func ear(_ t: Double) -> Double {
        let phase = t.truncatingRemainder(dividingBy: 5.6)
        for start in [0.8, 1.15] where phase > start && phase < start + 0.2 {
            return 0.12 * sin(.pi * (phase - start) / 0.2)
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

/// What Pip is doing at home, on any clock that only runs forward (seconds). Pure.
public struct PipStage: Sendable, Equatable {
    private var playing: PipAct?
    private var began = 0.0
    /// Picked up: where his feet are under the finger, how fast it moves across, and when he was picked up.
    private var holding: (x: Double, y: Double, since: Double)?
    /// Let go: his way home, and when it began.
    private var returning: (way: PipCarry.Return, began: Double)?
    /// Which way he faces while held and let go, and his size when picked up (he grows back to his own).
    private var facesLeft = false
    private var grabbedSize = 1.0

    public init() {}

    public static func == (a: PipStage, b: PipStage) -> Bool {
        a.playing == b.playing && a.began == b.began && a.facesLeft == b.facesLeft && a.grabbedSize == b.grabbedSize
            && a.holding?.x == b.holding?.x && a.holding?.y == b.holding?.y
            && a.holding?.since == b.holding?.since
            && a.returning?.way == b.returning?.way && a.returning?.began == b.returning?.began
    }

    /// He is being held.
    public var isHeld: Bool { holding != nil }

    /// Picked up, or moved while held: whatever he was doing stops, and his feet are at `feet…`.
    public mutating func hold(at now: Double, feetX: Double, feetY: Double, velocityX: Double) {
        guard now.isFinite else { return }
        if holding == nil {
            // He keeps facing the way he was, at the size he was, whatever he was doing.
            let was = scene(at: now).pose
            facesLeft = was.facesLeft
            grabbedSize = was.size
        }
        let feet = HomeGround.clamp(x: feetX, y: feetY)
        // He faces the way he is dragged, once it is clearly one way.
        if velocityX.isFinite, abs(velocityX) > 400 { facesLeft = velocityX < 0 }
        holding = (feet.x, feet.y, holding?.since ?? now)
        playing = nil
        returning = nil
    }

    /// Let go with his feet at `feet…`: he makes his way home.
    public mutating func drop(at now: Double, feetX: Double, feetY: Double) {
        guard now.isFinite, holding != nil else { return }
        holding = nil
        returning = (PipCarry.Return(x: feetX, y: feetY, facesLeft: facesLeft), now)
    }

    /// On his way home. A frame drawn for a moment a little before he was let go (the screen's clock and the finger's
    /// are not quite the same) shows him where he was let go, not back at his spot for a frame.
    private func homeward(at now: Double) -> Bool {
        guard let returning else { return false }
        return now.isFinite && now - returning.began < returning.way.seconds
    }

    /// The act he is in the middle of.
    public func act(at now: Double) -> PipAct? {
        guard let playing, now.isFinite, now >= began, now - began < playing.seconds else { return nil }
        return playing
    }

    /// In an act, held, or on his way home.
    public func isBusy(at now: Double) -> Bool {
        isHeld || homeward(at: now) || act(at: now) != nil
    }

    /// He starts an act, unless he is in the middle of one (`cuttingIn` starts it anyway). Never while he is held or on
    /// his way home.
    public mutating func play(_ act: PipAct, at now: Double, cuttingIn: Bool = false) {
        guard now.isFinite, !isHeld, !homeward(at: now), cuttingIn || !isBusy(at: now) else { return }
        playing = act
        began = now
    }

    /// He was tapped: idle, he hops; napping, he wakes; in the middle of anything else, he carries on.
    public mutating func tapped(at now: Double) {
        if isHeld || homeward(at: now) { return }
        guard let act = act(at: now) else {
            play(.hop, at: now)
            return
        }
        if let wakes = act.wakesAt, now - began < wakes {
            began = now - wakes
        }
    }

    /// The frame to draw. `still` (Reduce Motion) is the picture as it is.
    public func scene(at now: Double, still: Bool = false) -> PipScene {
        if let holding {
            var scene = PipCarry.held(
                feetX: holding.x, feetY: holding.y, facesLeft: facesLeft, time: now - holding.since,
                size: grabbedSize
            )
            if !still { PipIdle.liven(&scene.pose, at: now) }
            return scene
        }
        if still { return .rest }
        if let returning, homeward(at: now) {
            var scene = returning.way.scene(at: now - returning.began)
            PipIdle.liven(&scene.pose, at: now)
            return scene
        }
        guard let act = act(at: now) else { return PipScene(pose: PipIdle.pose(at: now)) }
        var scene = act.scene(at: now - began)
        PipIdle.liven(&scene.pose, at: now)
        return scene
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
