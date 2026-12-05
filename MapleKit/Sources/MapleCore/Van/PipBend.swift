import Foundation

/// Pip's bend (spec `2026-11-30-pip-alive-design.md` §3.1, with the planning rulings): the CPU copy of the `pipBend`
/// shader, for tests. A layer's own limb turns first, fading in across a band at its root; then the body's bones (the
/// chest about the waist, the head about the neck) blend by weights read at the point's place in his picture, so every
/// layer bends the same way and his head and body can never come apart. The tail takes the chest but never the head.
/// Angles are radians, clockwise in his own picture. Pure.
public struct PipBend: Sendable, Equatable {
    public let chest: Double
    public let head: Double
    public let limb: PipLimb
    public let limbAngle: Double

    public init(chest: Double, head: Double, limb: PipLimb, limbAngle: Double) {
        self.chest = chest
        self.head = head
        self.limb = limb
        self.limbAngle = limbAngle
    }

    /// The bend a layer gets from his body: its own limb's angle (both far arms take `farArm`), all clamped.
    public init(body: PipBody, limb: PipLimb) {
        let held = body.clamped()
        let angle: Double = switch limb {
        case .none: 0
        case .tail: held.tail
        case .farEar: held.farEar
        case .nearEar: held.nearEar
        case .nearArm: held.nearArm
        case .farArm, .farArmRest: held.farArm
        }
        self.init(chest: held.chest, head: held.head, limb: limb, limbAngle: angle)
    }

    /// Where a point of his picture is drawn.
    public func forward(_ p: PipBendPoint) -> PipBendPoint {
        var q = p
        if let g = limb.geometry, limbAngle != 0 {
            let w = Self.smoother(g.start, g.end, (p.x - g.root.x) * g.axis.x + (p.y - g.root.y) * g.axis.y)
            let turned = Self.turned(p, about: g.root, by: limbAngle)
            q = PipBendPoint(p.x + w * (turned.x - p.x), p.y + w * (turned.y - p.y))
        }
        guard chest != 0 || head != 0 else { return q }
        let wc = Self.smoother(PipBendGeometry.chestLow, PipBendGeometry.chestHigh, p.y)
        let wh = limb == .tail ? 0 : Self.headWeight(p)
        let chested = Self.turned(q, about: PipBendGeometry.waist, by: chest)
        let headed = Self.turned(Self.turned(q, about: PipBendGeometry.neck, by: head), about: PipBendGeometry.waist, by: chest)
        return PipBendPoint(
            (1 - wc) * q.x + wc * ((1 - wh) * chested.x + wh * headed.x),
            (1 - wc) * q.y + wc * ((1 - wh) * chested.y + wh * headed.y)
        )
    }

    /// Where in his picture a drawn point comes from: fixed-point steps on `forward`.
    public func source(of q: PipBendPoint) -> PipBendPoint {
        var p = q
        for _ in 0 ..< PipBendGeometry.sourceSteps {
            let f = forward(p)
            p = PipBendPoint(q.x - (f.x - p.x), q.y - (f.y - p.y))
        }
        return p
    }

    /// How much the bend grows a tiny patch at `p` (its Jacobian's determinant): 1 unchanged, below 0 folded over.
    public func stretch(at p: PipBendPoint) -> Double {
        let h = 0.5
        let right = forward(PipBendPoint(p.x + h, p.y))
        let left = forward(PipBendPoint(p.x - h, p.y))
        let down = forward(PipBendPoint(p.x, p.y + h))
        let up = forward(PipBendPoint(p.x, p.y - h))
        return ((right.x - left.x) * (down.y - up.y) - (down.x - up.x) * (right.y - left.y)) / (4 * h * h)
    }

    /// 0 at `e0`, 1 at `e1` (either way round), smooth at both ends.
    static func smoother(_ e0: Double, _ e1: Double, _ v: Double) -> Double {
        let s = min(1, max(0, (v - e0) / (e1 - e0)))
        return s * s * s * (s * (s * 6 - 15) + 10)
    }

    /// `p` turned clockwise (in the picture, y down) about `c`.
    static func turned(_ p: PipBendPoint, about c: PipBendPoint, by angle: Double) -> PipBendPoint {
        let cs = cos(angle)
        let sn = sin(angle)
        let dx = p.x - c.x
        let dy = p.y - c.y
        return PipBendPoint(c.x + cs * dx - sn * dy, c.y + sn * dx + cs * dy)
    }

    /// The head's weight: 0 below the seam, 1 above it, across a band that widens away from the neck.
    static func headWeight(_ p: PipBendPoint) -> Double {
        let n = PipBendGeometry.neck
        let band = max(PipBendGeometry.headBandMin, PipBendGeometry.headBandPerDistance * hypot(p.x - n.x, p.y - n.y))
        return smoother(-PipBendGeometry.headBandBelow * band, (1 - PipBendGeometry.headBandBelow) * band, seamDistance(p))
    }

    /// How far `p` is from the seam: positive above it (inside the seam closed by two points far above), negative
    /// below.
    static func seamDistance(_ p: PipBendPoint) -> Double {
        let seam = PipBendGeometry.seam
        var nearest = Double.infinity
        for (a, b) in zip(seam, seam.dropFirst()) {
            let dx = b.x - a.x
            let dy = b.y - a.y
            let t = min(1, max(0, ((p.x - a.x) * dx + (p.y - a.y) * dy) / (dx * dx + dy * dy)))
            nearest = min(nearest, hypot(p.x - (a.x + t * dx), p.y - (a.y + t * dy)))
        }
        let loop = seam + [PipBendPoint(seam[seam.count - 1].x, PipBendGeometry.seamTop), PipBendPoint(seam[0].x, PipBendGeometry.seamTop)]
        var inside = false
        for (a, b) in zip(loop, Array(loop.dropFirst()) + [loop[0]]) where (a.y > p.y) != (b.y > p.y) {
            if p.x < a.x + (p.y - a.y) * (b.x - a.x) / (b.y - a.y) {
                inside.toggle()
            }
        }
        return inside ? nearest : -nearest
    }
}
