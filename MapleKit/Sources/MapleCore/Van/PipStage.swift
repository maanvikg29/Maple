import Foundation

/// Pip on home's picture over time (spec `2026-11-30-pip-alive-design.md` §2.2, §2.3, §2.9). He idles until something
/// happens: an act, a finger picking him up or letting him go, a tap, the evening coming or going. Each starts a new
/// stretch of what he does, and each part of him eases from the old stretch into the new over a quarter of a second;
/// his face changes one change at a time; he blinks on top of it all. He never looks round with his eyes shut: they
/// open before he looks at something new, and close once he has. Under Reduce Motion he stands as the picture has him
/// and only his face answers. Pure: the same moment of the same stage is always the same frame.
public struct PipStage: Sendable, Equatable {
    /// How long a hand-over from one stretch to the next takes.
    public static let handOver = 0.25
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
    /// His face under Reduce Motion.
    private var stillFace = PipStillFace()
    /// When home's moving picture started, on the stage's clock: its falling leaves can catch his eye. nil: no leaves.
    public var ambienceStart: Double?

    public init() {}

    /// Home comes on screen, for the first time or again, with its moving picture started at `ambienceStart`: from its
    /// first frame he idles as he does at that time of day, with nothing to ease from. An act under way, or one asked for a
    /// moment ahead, goes on.
    public mutating func homeOpens(at now: Double, evening on: Bool, ambienceStart: Double?) {
        guard now.isFinite else { return }
        self.ambienceStart = ambienceStart
        keepUp(with: now)
        stillFace = PipStillFace(evening: on)
        if isBusy(at: now) || segments[segments.count - 1].entered > now {
            setEvening(on, at: now)
        } else {
            evening = on
            segments = [Segment(layer: .idle, start: -.infinity, entered: -.infinity, evening: on)]
        }
    }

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
    /// the middle of anything else, he carries on. `still` (Reduce Motion): he smiles for a moment (`PipStillFace`), and
    /// that is all.
    public mutating func tapped(at now: Double, still: Bool = false) {
        guard now.isFinite else { return }
        keepUp(with: now)
        stillFace.tapped(at: now)
        if still { return }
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
    /// (`PipAttention`). One too far from his spot, or too soon after the last, is let go, and so is one on him, or while
    /// he is held.
    public mutating func touched(at now: Double, x: Double, y: Double) {
        let touch = PipAttention.Touch(x: x, y: y, at: now)
        guard PipAttention.reaches(touch, from: .rest), !isHeld else { return }
        keepUp(with: now)
        guard !scene(at: now).pose.contains(x: x, y: y) else { return }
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
        stillFace.setEvening(on, at: now)
        for index in segments.indices where segments[index].entered > now { segments[index].evening = on }
        guard let newest = segments.lastIndex(where: { $0.entered <= now }) else { return }
        if case .idle = current(at: now).layer {
            segments.insert(Segment(layer: .idle, start: now, entered: now, evening: on), at: newest + 1)
            forget(at: now)
        } else {
            segments[newest].evening = on
        }
    }

    /// Under Reduce Motion, when his face next fades from one to another, or is fading at `now`; nil when it stays as it
    /// is. Nothing else moves then, so home's picture need only be drawn while one is under way.
    public func nextStillFade(after now: Double) -> Range<Double>? {
        stillFace.nextFade(after: now)
    }

    /// The frame to draw. `still` (Reduce Motion) is the picture as it is, with only his face answering (`PipStillFace`).
    public func scene(at now: Double, still: Bool = false) -> PipScene {
        if still {
            var scene = PipScene.rest
            if case let .held(x, y, facesLeft, _) = segments[segments.count - 1].layer {
                // Under the finger, as he is picked up: no kicks, no wriggle.
                scene = PipCarry.held(feetX: x, feetY: y, facesLeft: facesLeft, time: 0)
                scene.pose.body = .rest
            }
            scene.pose.body.face = stillFace.mix(at: now)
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
        stillFace.keepUp(with: now)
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
        let amount = PipCurve.smoother(since / Self.handOver)
        var scene = Self.handedOver(from: before, to: own, amount)
        if wait > 0 {
            // His eyes open first, and then he looks.
            let looks = PipCurve.smoother((since - wait) / Self.handOver)
            let (a, b) = (before.pose.body, own.pose.body)
            scene.pose.body.head = PipCurve.mix(a.head, b.head, looks)
            scene.pose.body.gaze = Self.mix(a.gaze, b.gaze, looks)
        }
        if since < Self.handOver {
            // (Just before the end the easing has already rounded to 1, and the old props are gone.)
            Self.handOverPaw(&scene, from: before, to: own, segment, since: since, keepsOldProps: amount < 1)
        }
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
    /// twirling, a rake, a caught leaf) stays at it until it has let go; a rake or a leaf is gone with it. `scene` has the old
    /// props first while `keepsOldProps` (`handedOver`).
    private static func handOverPaw(_ scene: inout PipScene, from before: PipScene, to after: PipScene, _ segment: Segment, since: Double, keepsOldProps: Bool) {
        let off = PipCurve.smoother(PipCurve.part(since, 0, pawOff))
        let on = PipCurve.smoother(PipCurve.part(since, pawOn, handOver))
        let was = segment.facedLeft == after.pose.facesLeft ? before.handOut : 0
        if segment.heldSomething {
            scene.handingOver = was * (1 - off) + after.handOut * on
            if after.ladleTurn == nil, was > 0, since < pawOff { scene.ladleTurn = before.ladleTurn }
            guard keepsOldProps else { return }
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
