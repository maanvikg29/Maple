import Foundation

/// How far each of Pip's parts may go (spec `2026-11-30-pip-alive-design.md` §2.1): radians, clockwise in his own
/// picture, which faces right as drawn. These are the ranges the art script checks for cracks and folds; nothing may
/// ask for more.
public enum PipLimits {
    public static let head = 9 * Double.pi / 180
    public static let chest = 4 * Double.pi / 180
    public static let ear = 14 * Double.pi / 180
    public static let arm = 25 * Double.pi / 180
    public static let tail = 10 * Double.pi / 180
    /// How far his eyes slide inside their pale patches, in his close-up's pixels (half that at home's size).
    public static let nearEyeReach = 7.0
    public static let farEyeReachAcross = 2.5
    public static let farEyeReachUpDown = 7.0
}

/// Where Pip's eyes look, in his own picture: `x` from -1 (behind him) to 1 (ahead, his right as drawn), `y` from -1
/// (up) to 1 (down). His eyes slide that much of their reach. Pure.
public struct PipGaze: Sendable, Equatable {
    public var x: Double
    public var y: Double

    public init(x: Double = 0, y: Double = 0) {
        self.x = x
        self.y = y
    }

    public static let ahead = PipGaze()

    /// Inside the unit circle; a gaze that isn't a number looks ahead.
    public func clamped() -> PipGaze {
        guard x.isFinite, y.isFinite else { return .ahead }
        let length = hypot(x, y)
        return length <= 1 ? self : PipGaze(x: x / length, y: y / length)
    }

    /// How far his near eye slides, in his close-up's pixels.
    public var nearOffset: (x: Double, y: Double) {
        let gaze = clamped()
        return (gaze.x * PipLimits.nearEyeReach, gaze.y * PipLimits.nearEyeReach)
    }

    /// How far his far eye slides, in his close-up's pixels: its patch is narrow, so less across.
    public var farOffset: (x: Double, y: Double) {
        let gaze = clamped()
        return (gaze.x * PipLimits.farEyeReachAcross, gaze.y * PipLimits.farEyeReachUpDown)
    }
}

/// Where Pip's moving parts are at one moment (spec §2.1). Angles are radians, clockwise in his own picture: he faces
/// right as drawn, and facing left mirrors all of him. `rest` is the picture itself. Pure.
public struct PipBody: Sendable, Equatable {
    /// About his neck: forward (a nod) is positive, back (looking up) negative.
    public var head = 0.0
    /// About his waist, in big moments only: forward is positive.
    public var chest = 0.0
    public var nearEar = 0.0
    public var farEar = 0.0
    public var nearArm = 0.0
    public var farArm = 0.0
    public var tail = 0.0
    public var gaze = PipGaze.ahead
    public var face = PipFaceMix.still(.asDrawn)

    public init() {}

    public static let rest = PipBody()

    /// Every angle inside its limit, an angle that isn't a number at rest, and the gaze inside its circle.
    public func clamped() -> PipBody {
        func limit(_ value: Double, _ most: Double) -> Double {
            value.isFinite ? min(most, max(-most, value)) : 0
        }
        var body = self
        body.head = limit(head, PipLimits.head)
        body.chest = limit(chest, PipLimits.chest)
        body.nearEar = limit(nearEar, PipLimits.ear)
        body.farEar = limit(farEar, PipLimits.ear)
        body.nearArm = limit(nearArm, PipLimits.arm)
        body.farArm = limit(farArm, PipLimits.arm)
        body.tail = limit(tail, PipLimits.tail)
        body.gaze = gaze.clamped()
        return body
    }

    /// Nothing is past its limit: clamping changes nothing.
    public var isWithinLimits: Bool {
        let held = clamped()
        let pairs = [
            (head, held.head), (chest, held.chest), (nearEar, held.nearEar), (farEar, held.farEar), (nearArm, held.nearArm),
            (farArm, held.farArm), (tail, held.tail), (gaze.x, held.gaze.x), (gaze.y, held.gaze.y),
        ]
        return pairs.allSatisfy { abs($0 - $1) <= 1e-9 }
    }
}
