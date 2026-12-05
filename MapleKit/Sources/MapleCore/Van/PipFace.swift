import Foundation

/// One of Pip's faces (spec `2026-11-30-pip-alive-design.md` §2.3): each eye, his mouth and what else shows. A face is
/// drawn as small overlays on his own picture, so `asDrawn` changes nothing. Pure.
public struct PipFace: Sendable, Hashable {
    /// One eye.
    public enum Eye: Sendable, Hashable {
        /// As drawn, looking wherever his gaze says.
        case open
        case wide
        /// Half closed under a lid.
        case half
        /// Closed happy: `^`.
        case happy
        /// Closed soft: `∪`. Content, asleep, and every blink.
        case soft

        /// Open, wide or half closed: it can blink and look about.
        public var isOpen: Bool {
            self == .open || self == .wide || self == .half
        }
    }

    public enum Mouth: Sendable, Hashable {
        /// His own `:3`, as drawn.
        case own
        /// Open in a smile, his tongue at the bottom.
        case smile
        /// A small `o`.
        case oh
        /// His tongue out in the middle.
        case tongueOut
        /// His tongue out at the side.
        case tongueSide
        /// Wobbly.
        case wobble
    }

    public enum Brows: Sendable, Hashable {
        /// A V over his eyes.
        case focused
        /// Raised in the middle.
        case worried
    }

    public var near: Eye
    public var far: Eye
    public var mouth: Mouth
    public var brows: Brows?
    public var blush: Bool
    public var sweat: Bool

    public init(near: Eye = .open, far: Eye = .open, mouth: Mouth = .own, brows: Brows? = nil, blush: Bool = false, sweat: Bool = false) {
        self.near = near
        self.far = far
        self.mouth = mouth
        self.brows = brows
        self.blush = blush
        self.sweat = sweat
    }

    /// The picture's own face.
    public static let asDrawn = PipFace()
    public static let happy = PipFace(near: .happy, far: .happy, mouth: .smile, blush: true)
    public static let surprised = PipFace(near: .wide, far: .wide, mouth: .oh)
    public static let sleepy = PipFace(near: .half, far: .half)
    public static let content = PipFace(near: .soft, far: .soft)
    /// A wink and his tongue out.
    public static let cheeky = PipFace(near: .happy, far: .open, mouth: .tongueOut)
    /// Open eyes, a V brow and his tongue at the side (the sheet's version b).
    public static let focused = PipFace(mouth: .tongueSide, brows: .focused)
    /// Light, never sad.
    public static let oops = PipFace(mouth: .wobble, brows: .worried, sweat: true)
    /// His yawn before a nap.
    public static let yawn = PipFace(near: .happy, far: .happy, mouth: .oh)

    /// Both eyes open, wide or half closed: he can blink, and his eyes can look about.
    public var eyesOpen: Bool {
        near.isOpen && far.isOpen
    }

    /// Both eyes closed, happy or soft.
    public var eyesClosed: Bool {
        !near.isOpen && !far.isOpen
    }

    /// This face mid-blink: both eyes closed soft, the rest kept.
    public var blinking: PipFace {
        var face = self
        face.near = .soft
        face.far = .soft
        return face
    }
}

/// A face, or two while one dissolves into the other. Pure.
public struct PipFaceMix: Sendable, Equatable {
    public var from: PipFace
    public var to: PipFace
    /// 0 shows `from`, 1 shows `to`. An amount that isn't a number finishes the dissolve.
    public var amount: Double

    public init(from: PipFace, to: PipFace, amount: Double) {
        self.from = from
        self.to = to
        self.amount = amount.isNaN ? 1 : min(1, max(0, amount))
    }

    /// One face, not dissolving.
    public static func still(_ face: PipFace) -> PipFaceMix {
        PipFaceMix(from: face, to: face, amount: 1)
    }

    /// The face that shows more: `to` from halfway on.
    public var main: PipFace {
        amount < 0.5 ? from : to
    }
}
