import Foundation

/// Pip up in the maple while a session runs, collecting leaves in his wicker basket (the owner, 28 Nov 2026: "where is
/// the animation of pip collecting the leafs", "make the bucket from classic woven wicker"). Every few seconds a leaf
/// comes down into the basket; his eyes follow it in and his head goes with them, and he is happy as it lands. Between
/// catches he looks about, breathes and blinks (spec `2026-11-30-pip-alive-design.md` §2.6). Pure: the same moment
/// always gives the same frame.
///
/// Positions are in Pip's square in the tree (`PIP_BOX` in `Scripts/art/concept/session_scene.py`, 610 by 580).
public enum PipBasket {
    /// How many leaves the basket shows heaped in it when it is full (`HEAP` in the art script).
    public static let heapSlots = 8

    /// How many leaves are heaped in the basket `fraction` of the way through the session: one as it starts, one more
    /// each eighth, all of them for the last one, so that the end film's full basket is the one he already has. A
    /// picture of the time gone, never a count of the leaves earned (the timer never shows one).
    public static func heap(fraction: Double) -> Int {
        guard fraction.isFinite else { return 1 }
        let done = min(1, max(0, fraction))
        return min(heapSlots, 1 + Int((done * Double(heapSlots)).rounded(.down)))
    }

    /// The middle of the basket's mouth, where a caught leaf goes in.
    public static let mouth = (x: 494.0, y: 372.0)
    /// Where a leaf comes from: the canopy above and to his right.
    static let source = (x: 600.0, y: 20.0)
    /// One leaf caught every this many seconds.
    public static let period = 6.0
    /// The moment of the catch clock at which the start film hands Pip to the session: between catches, with no leaf
    /// on its way, the basket still and his own face. (Handed over on the film's own clock, he looked down, smiled
    /// and his basket dipped for a leaf the film had not drawn.) The session's first leaf sets off 1.5 s later.
    public static let handOver = 4.5
    /// The part of each `period` the leaf takes to come down: it lands halfway through.
    private static let falling = 0.5
    /// Between his eyes, in his square.
    static let eyes = (x: 340.0, y: 174.0)
    /// The most his head turns up or down, with a leaf or with a look (spec §2.6: up to 6°).
    public static let headReach = 6 * Double.pi / 180
    /// His head follows his eyes this far behind, over `headTurn` for a look of his own, and his ears his head.
    static let headLag = 0.15
    private static let headTurn = 0.3
    private static let earLag = 0.1
    /// How long each catch makes him happy.
    public static let happySeconds = 0.6
    /// One breath, as at home.
    static let breathSeconds = 3.4

    public struct Leaf: Sendable, Equatable {
        public let x: Double
        public let y: Double
        public let turn: Double
        public let opacity: Double
        /// 0 as it leaves the canopy, 1 in the basket.
        public let progress: Double
    }

    public struct Catch: Sendable, Equatable {
        /// The leaf on its way down, if one is.
        public let leaf: Leaf?
        /// Where his eyes are as they follow the leaf (`PipGaze`, in his own picture): on it from the moment it leaves
        /// the canopy until he has smiled at it, ahead otherwise. They wait wherever they are while they are shut.
        public let look: PipGaze
        /// How far his head turns with the leaf, 0.15 s behind his eyes, in radians: up is negative.
        public let headTilt: Double
        /// How far the basket dips as the leaf lands, in his square's units.
        public let dip: Double

        /// Nothing on its way down, nothing to follow, the basket still: Reduce Motion, or the screen dimmed.
        public static let still = Catch(leaf: nil, look: .ahead, headTilt: 0, dip: 0)
    }

    /// The catch at `time` (seconds on any clock that only runs forward): a leaf comes swaying down from the canopy
    /// into the basket, his eyes and head follow it in, and the basket dips as it lands. Then a pause, and the next.
    public static func catching(at time: Double) -> Catch {
        let p = phase(time)
        var leaf: Leaf?
        if p < falling {
            let q = p / falling
            let place = leafSpot(q)
            let opacity = min(1, q / 0.12) * min(1, (1 - q) / 0.12)
            leaf = Leaf(x: place.x, y: place.y, turn: 2.2 * q + 0.4 * sin(5 * q), opacity: opacity, progress: q)
        }
        let eyes = held(clock(time))
        let seen = phase(eyes)
        let seeing = following(seen)
        let toward = direction(seen)
        let dip = p >= falling && p < falling + 0.14 ? 7 * sin(.pi * (p - falling) / 0.14) : 0
        return Catch(
            leaf: leaf, look: PipGaze(x: toward.x * seeing, y: toward.y * seeing),
            headTilt: headFollows(eyes, lag: headLag).turn, dip: dip
        )
    }

    /// The catch as he goes still (`body(at:stillness:)`): the leaf on its way fades and the dip eases out with him, and
    /// they come back as he wakes.
    public static func catching(at time: Double, stillness: Double) -> Catch {
        guard stillness < 1 else { return .still }
        let now = catching(at: time)
        let left = 1 - max(0, stillness)
        let leaf = now.leaf.map { Leaf(x: $0.x, y: $0.y, turn: $0.turn, opacity: $0.opacity * left, progress: $0.progress) }
        return Catch(leaf: leaf, look: now.look, headTilt: now.headTilt, dip: now.dip * left)
    }

    // MARK: Pip

    /// Pip himself at `time`, on the catches' clock.
    /// - His eyes and head are on each leaf, and he is happy for `happySeconds` from the moment it lands.
    /// - Between catches his eyes go to a new spot every 2 to 5 s, and his head follows every second look.
    /// - While he smiles or blinks his eyes are shut, and his gaze and head wait until they are open again (spec §9).
    /// - His ears perk as he looks up and droop as he looks down, a moment after his head.
    /// - His head rises and falls a little with each breath, his tail swishes as at home (`PipIdle`), and he blinks.
    /// - His chest and arms stay as drawn.
    ///
    /// Dimmed or with Reduce Motion he is `PipBody.rest` instead (`body(at:stillness:)`).
    public static func body(at time: Double) -> PipBody {
        let t = clock(time)
        let degree = PipCurve.degree
        let now = catching(at: t)
        let seeing = following(phase(held(t)))
        let idle = look(at: t).gaze
        var body = PipBody()
        body.gaze = PipGaze(x: idle.x * (1 - seeing) + now.look.x, y: idle.y * (1 - seeing) + now.look.y).clamped()
        body.head = turned(at: t, behind: 0) - 0.5 * degree * sin(2 * .pi * t / breathSeconds)
        // His ears perk as he looks up and droop as he looks down, a moment after his head, as at home.
        let perk = -turned(at: t, behind: earLag) / headReach
        body.nearEar = 5 * degree * perk
        body.farEar = -5 * degree * perk
        body.tail = PipIdle.tail(t)
        let track = PipFaceTrack(faceKeys(around: t))
        body.face = PipBlink.applied(to: track.mix(at: t), at: t, avoiding: watching(around: t))
        return body
    }

    /// How tall he stands as he breathes, beside his own height: 1.2% either way, one breath every 3.4 s, as at home.
    public static func breath(at time: Double) -> Double {
        1 + 0.012 * sin(2 * .pi * clock(time) / breathSeconds)
    }

    /// Him going still as the screen dims, or moving again: `stillness` of the way from `body(at:)` to `PipBody.rest`, the
    /// picture as drawn, his face dissolving with him.
    public static func body(at time: Double, stillness: Double) -> PipBody {
        guard stillness < 1 else { return .rest }
        let now = body(at: time)
        guard stillness > 0 else { return stillness.isNaN ? .rest : now }
        var body = now.eased(toward: .rest, by: stillness)
        body.face = PipFaceMix(from: now.face.main, to: .asDrawn, amount: stillness)
        return body
    }

    public static func breath(at time: Double, stillness: Double) -> Double {
        stillness < 1 ? 1 + (breath(at: time) - 1) * (1 - max(0, stillness)) : 1
    }

    /// His head's turn at `t` on the catches' clock, or what it was `behind` seconds before, without his breath: after his
    /// own looks, and with the leaf while he follows one.
    private static func turned(at t: Double, behind: Double) -> Double {
        let leaf = headFollows(held(t), lag: headLag + behind)
        return look(at: clock(t - behind)).head * (1 - leaf.following) + leaf.turn
    }

    /// How much his head follows the leaf, `lag` behind his eyes, and its turn with it. It waits while he smiles at the
    /// catch, and comes the last little way once his eyes are open again.
    private static func headFollows(_ t: Double, lag: Double) -> (following: Double, turn: Double) {
        let following = following(phase(t - lag))
        let since = (phase(t) - falling) * period
        var toward = direction(phase(t - lag)).y
        if since >= 0, since < smiling + 0.3 {
            let smiles = direction(falling - lag / period).y
            toward = PipCurve.mix(smiles, direction(falling).y, PipCurve.ease(PipCurve.part(since, smiling, smiling + 0.3)))
        }
        return (following, headReach * toward * following)
    }

    // MARK: His eyes shut

    /// How long his eyes are shut for the smile at each catch, until they are open again.
    private static let smiling = happySeconds + PipFaceTrack.dissolve
    /// How long his eyes and head take to catch up with the leaf after a blink.
    private static let catchUp = 0.5

    /// Moments no blink comes near (`PipBlink`), in the catch `time` is in: his face changing, the leaf setting off, when his
    /// eyes and head go to it, and the last of its way into the basket.
    private static func watching(around time: Double) -> [Double] {
        let start = (time / period).rounded(.down) * period
        let lands = start + period * falling
        return [start, start + 0.35, lands - 0.2, lands, lands + happySeconds, start + period]
    }

    /// The blinks near `t` (on the catches' clock), from when his eyes shut until they are open again.
    private static func blinks(around t: Double) -> [(shut: Double, open: Double)] {
        PipBlink.starts(around: t)
            .filter { PipBlink.isClear(from: $0, of: watching(around: $0)) }
            .map { (shut: $0, open: $0 + PipBlink.length) }
    }

    /// The moment his eyes and head follow the leaf at: now, but while he blinks the moment his eyes shut, and then back to
    /// now over `catchUp`.
    private static func held(_ t: Double) -> Double {
        guard let blink = blinks(around: t).last(where: { $0.shut < t }), t < blink.open + catchUp else { return t }
        guard t > blink.open else { return blink.shut }
        return t - PipBlink.length * (1 - PipCurve.smoother(PipCurve.part(t, blink.open, blink.open + catchUp)))
    }

    /// His faces in the catch `time` is in, on the catches' clock: as drawn, happy for `happySeconds` from the moment the
    /// leaf lands, as drawn. An end film goes on from them (`VanFilm`).
    static func faceKeys(around time: Double) -> [(time: Double, face: PipFace)] {
        let start = (clock(time) / period).rounded(.down) * period
        let lands = start + period * falling
        return [(start, .asDrawn), (lands, .happy), (lands + happySeconds, .asDrawn)]
    }

    // MARK: His own looks

    /// Where he looks between catches, in his own picture (he faces right as drawn).
    /// - Even looks go with a turn of his head: ahead, up into the canopy, down into his basket.
    /// - Odd looks are his eyes alone: toward you, back at the trunk, down at the grass behind him.
    private static let spots = [
        PipGaze(x: 0.75, y: 0.05), PipGaze(x: 0, y: 0), PipGaze(x: 0.35, y: -0.85),
        PipGaze(x: -0.8, y: -0.2), PipGaze(x: 0.55, y: 0.75), PipGaze(x: -0.6, y: 0.6),
    ]
    /// One look in each stretch this long, somewhere in its first `lookSpread` seconds: 2 to 5 s apart.
    private static let lookEvery = 3.5
    private static let lookSpread = 1.5

    /// When look `k` starts. One that a blink would fall in waits until his eyes are open again, by at most 0.7 s.
    private static func lookStart(_ k: Int) -> Double {
        let planned = Double(k) * lookEvery + lookSpread * PipCurve.unit(k, 61)
        let takes = headLag + headTurn + earLag
        return blinks(around: planned).first { planned > $0.shut - takes && planned < $0.open }?.open ?? planned
    }

    /// Even looks take an even spot and odd looks an odd one, so no two looks in a row are the same.
    private static func spot(_ k: Int) -> PipGaze {
        spots[2 * min(2, Int(PipCurve.unit(k, 62) * 3)) + (k.isMultiple(of: 2) ? 0 : 1)]
    }

    /// His head's turn after look `k`: it follows every second look, up or down, up to `headReach`.
    private static func headAfter(_ k: Int) -> Double {
        headReach * spot(k.isMultiple(of: 2) ? k : k - 1).y
    }

    /// Where his eyes are between catches at `t` (on the catches' clock), moving to each new spot in 0.08 s, and his
    /// head's turn, which follows `headLag` later over 0.3 s.
    static func look(at t: Double) -> (gaze: PipGaze, head: Double) {
        var k = Int((t / lookEvery).rounded(.down))
        if lookStart(k) > t { k -= 1 }
        let start = lookStart(k)
        let eyes = PipCurve.ease(PipCurve.part(t, start, start + 0.08))
        let from = spot(k - 1)
        let to = spot(k)
        let gaze = PipGaze(x: PipCurve.mix(from.x, to.x, eyes), y: PipCurve.mix(from.y, to.y, eyes))
        let turning = PipCurve.ease(PipCurve.part(t, start + headLag, start + headLag + headTurn))
        return (gaze, PipCurve.mix(headAfter(k - 1), headAfter(k), turning))
    }

    // MARK: The leaf

    /// How far through its catch `time` is, from 0 to 1.
    private static func phase(_ time: Double) -> Double {
        let t = clock(time)
        return t / period - (t / period).rounded(.down)
    }

    /// The catches' clock: never before 0, held at 10 million seconds (about 116 days), and 0 for a time that isn't one.
    private static func clock(_ time: Double) -> Double {
        time.isFinite ? min(max(0, time), 1e7) : 0
    }

    /// Where the leaf is `q` of the way down, swaying.
    private static func leafSpot(_ q: Double) -> (x: Double, y: Double) {
        (source.x + (mouth.x - source.x) * q + 34 * sin(2.5 * .pi * q) * (1 - q), source.y + (mouth.y - source.y) * pow(q, 1.25))
    }

    /// From his eyes toward the leaf `p` through its catch (toward the basket's mouth once it is in), as a gaze of
    /// length 1.
    private static func direction(_ p: Double) -> PipGaze {
        let place = leafSpot(min(1, p / falling))
        let dx = place.x - eyes.x
        let dy = place.y - eyes.y
        let length = hypot(dx, dy)
        return length > 0 ? PipGaze(x: dx / length, y: dy / length) : .ahead
    }

    /// How much he follows the leaf `p` through its catch: his eyes go to it as it leaves the canopy, stay with it into
    /// the basket, and leave it once he has smiled at it and they are open again.
    static func following(_ p: Double) -> Double {
        let smiled = falling + smiling / period
        return smoothstep(0, 0.08, p) * (1 - smoothstep(smiled, smiled + 0.12, p))
    }

    private static func smoothstep(_ a: Double, _ b: Double, _ x: Double) -> Double {
        let t = min(1, max(0, (x - a) / (b - a)))
        return t * t * (3 - 2 * t)
    }
}
