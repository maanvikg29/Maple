import Foundation

/// What catches Pip's eye at home while he isn't busy (spec `2026-11-30-pip-alive-design.md` §2.2): a finger on the
/// picture near him, or one of home's falling leaves passing close. Both are worked out from the time alone. Pure.
public struct PipAttention: Sendable, Equatable {
    /// A touch on home's picture, in its pixels, and when it was.
    public struct Touch: Sendable, Equatable {
        public var x: Double
        public var y: Double
        public var at: Double

        public init(x: Double, y: Double, at: Double) {
            self.x = x
            self.y = y
            self.at = at
        }
    }

    /// Where his eyes go (in his own picture), how much his head follows them (0 to 1; it comes round over 0.3 s), and
    /// how much this takes over from his own idle looks (0 to 1): it eases in and out.
    public struct Look: Sendable, Equatable {
        public var gaze: PipGaze
        public var head: Double
        public var weight: Double
    }

    /// A touch this close to his middle catches his eye, for this long.
    public static let touchReach = 400.0
    public static let touchSeconds = 1.5
    /// A leaf this close to his eyes catches them, at most once in each stretch this long.
    public static let leafReach = 300.0
    public static let leafEvery = 6.0
    /// How long he follows a leaf.
    static let leafSeconds = 2.0

    /// Touches on the picture near him, oldest first (the stage keeps those that can still show).
    public var touches: [Touch]
    /// When home's moving picture started, on the same clock as the times asked about: its falling leaves
    /// (`VanAmbience.leaves`) are worked out from it. nil: there are no leaves to follow.
    public var ambienceStart: Double?

    public init(touches: [Touch] = [], ambienceStart: Double? = nil) {
        self.touches = touches
        self.ambienceStart = ambienceStart
    }

    public static let none = PipAttention()

    /// Whether `touch` is close enough to his middle, standing as `pose` has him, to catch his eye.
    public static func reaches(_ touch: Touch, from pose: PipHomePose) -> Bool {
        guard touch.x.isFinite, touch.y.isFinite, touch.at.isFinite else { return false }
        let facing = pose.facesLeft ? -1.0 : 1.0
        let middle = (x: pose.x + facing * PipHome.middleX * pose.size, y: pose.y - pose.lift + PipHome.middleY * pose.size)
        return hypot(touch.x - middle.x, touch.y - middle.y) <= touchReach
    }

    /// What has caught his eye at `time`, standing as `pose` has him, bottom to top: a leaf, then each touch, oldest
    /// first. Each eases in and out over what is beneath it, and the lowest over his own looks. Facing left mirrors
    /// where he looks, so he looks at the thing, not away from it.
    public func looks(at time: Double, from pose: PipHomePose) -> [Look] {
        looks(atEach: [time], from: pose)[0]
    }

    /// The look on top at `time`: nil when nothing has caught his eye.
    public func look(at time: Double, from pose: PipHomePose) -> Look? {
        looks(at: time, from: pose).last
    }

    /// `looks(at:from:)` at each of `times`; one search of the leaves serves them all.
    public func looks(atEach times: [Double], from pose: PipHomePose) -> [[Look]] {
        let facing = pose.facesLeft ? -1.0 : 1.0
        let eyes = (x: pose.x, y: pose.y - pose.lift - 182 * pose.size)
        var found: [Double: (start: Double, index: Int)?] = [:]
        return times.map { time in
            guard time.isFinite else { return [] }
            var seen: [Look] = []
            if let leaf = leafLook(at: time, eyes: eyes, facing: facing, found: &found) { seen.append(leaf) }
            for touch in touches where Self.reaches(touch, from: pose) {
                if let look = Self.touchLook(touch, at: time, eyes: eyes, facing: facing) { seen.append(look) }
            }
            return seen
        }
    }

    private static func touchLook(_ touch: Touch, at time: Double, eyes: (x: Double, y: Double), facing: Double) -> Look? {
        let since = time - touch.at
        guard since >= 0, since < touchSeconds else { return nil }
        let weight = PipCurve.ease(since / 0.08) * (1 - PipCurve.ease((since - (touchSeconds - 0.2)) / 0.2))
        return Look(gaze: toward(facing * (touch.x - eyes.x), touch.y - eyes.y), head: PipCurve.ease(since / 0.3), weight: weight)
    }

    private func leafLook(at time: Double, eyes: (x: Double, y: Double), facing: Double, found: inout [Double: (start: Double, index: Int)?]) -> Look? {
        guard let ambienceStart, ambienceStart.isFinite else { return nil }
        let seconds = time - ambienceStart
        guard seconds >= 0 else { return nil }
        let slot = (seconds / Self.leafEvery).rounded(.down) * Self.leafEvery
        guard let pass = Self.firstPass(in: slot, eyes: eyes, found: &found) else { return nil }
        // At most once every `leafEvery`: not if the stretch before had one too soon before this.
        if slot >= Self.leafEvery, let before = Self.firstPass(in: slot - Self.leafEvery, eyes: eyes, found: &found),
           pass.start - before.start < Self.leafEvery {
            return nil
        }
        let since = seconds - pass.start
        guard since >= 0, since < Self.leafSeconds else { return nil }
        let leaf = VanAmbience.leaves(at: seconds)[pass.index]
        let dy = leaf.y - eyes.y
        let weight = PipCurve.ease(since / 0.08) * (1 - PipCurve.ease((since - (Self.leafSeconds - 0.2)) / 0.2))
        // His head joins in when the leaf is above him.
        let head = PipCurve.ease(-dy / 60) * PipCurve.ease(since / 0.3)
        return Look(gaze: Self.toward(facing * (leaf.x - eyes.x), dy), head: head, weight: weight)
    }

    /// The first leaf to come within reach in the first half of the stretch starting at `slot` (ambience seconds),
    /// looked for every half second, and when.
    private static func firstPass(in slot: Double, eyes: (x: Double, y: Double), found: inout [Double: (start: Double, index: Int)?]) -> (start: Double, index: Int)? {
        if let known = found[slot] { return known }
        var pass: (start: Double, index: Int)?
        search: for step in 0 ... 6 {
            let at = slot + 0.5 * Double(step)
            for (index, leaf) in VanAmbience.leaves(at: at).enumerated()
            where leaf.opacity > 0.5 && hypot(leaf.x - eyes.x, leaf.y - eyes.y) <= leafReach {
                // Not one that lands and starts again at the top of the maple while he watches it: a falling leaf only
                // goes down, so one that is higher by then has started again.
                guard VanAmbience.leaves(at: at + leafSeconds)[index].y > leaf.y else { continue }
                pass = (at, index)
                break search
            }
        }
        found[slot] = .some(pass)
        return pass
    }

    /// His gaze toward a point `dx` ahead and `dy` down from his eyes: all the way that way, less when it's very close.
    private static func toward(_ dx: Double, _ dy: Double) -> PipGaze {
        let length = max(1, hypot(dx, dy))
        let reach = 0.95 * min(1, length / 60)
        return PipGaze(x: reach * dx / length, y: reach * dy / length)
    }
}
