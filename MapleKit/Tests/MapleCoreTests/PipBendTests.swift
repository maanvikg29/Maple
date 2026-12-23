import Foundation
import Testing
@testable import MapleCore

@Suite("The bend: rest moves nothing, the head turns rigidly up top, and nothing folds or tears at the limits")
struct PipBendTests {
    private static let degree = Double.pi / 180

    /// The limit poses each layer is checked at: chest and head both ways, with its own limb both ways.
    private static func poses(for limb: PipLimb) -> [PipBend] {
        let most: Double = switch limb {
        case .none: 0
        case .tail: PipLimits.tail
        case .farEar, .nearEar: PipLimits.ear
        case .nearArm, .farArm, .farArmRest: PipLimits.arm
        }
        var out: [PipBend] = []
        for chest in [-PipLimits.chest, 0, PipLimits.chest] {
            for head in [-PipLimits.head, 0, PipLimits.head] {
                for angle in Set([-most, 0, most]) {
                    out.append(PipBend(chest: chest, head: head, limb: limb, limbAngle: angle))
                }
            }
        }
        return out
    }

    @Test("At rest every point stays where it is, both ways")
    func rest() {
        for limb in PipLimb.allCases {
            let bend = PipBend(chest: 0, head: 0, limb: limb, limbAngle: 0)
            for p in PipBendSamples.points[limb] ?? [] {
                #expect(bend.forward(p) == p)
                #expect(bend.source(of: p) == p)
            }
        }
    }

    @Test("High on his head, a head turn is a plain turn about the neck")
    func headIsRigidUpTop() {
        let bend = PipBend(chest: 0, head: 9 * Self.degree, limb: .none, limbAngle: 0)
        let crown = PipBendPoint(500, 250)
        let moved = bend.forward(crown)
        let n = PipBendGeometry.neck
        let c = cos(9 * Self.degree)
        let s = sin(9 * Self.degree)
        let expected = PipBendPoint(n.x + c * (crown.x - n.x) - s * (crown.y - n.y), n.y + s * (crown.x - n.x) + c * (crown.y - n.y))
        #expect(abs(moved.x - expected.x) < 1e-9 && abs(moved.y - expected.y) < 1e-9)
    }

    @Test("Below his waist nothing moves with the chest or the head")
    func feetStay() {
        let bend = PipBend(chest: 4 * Self.degree, head: 9 * Self.degree, limb: .none, limbAngle: 0)
        let foot = PipBendPoint(460, 680)
        #expect(bend.forward(foot) == foot)
    }

    @Test("The tail follows the chest, never the head")
    func tailIgnoresHead() {
        let tip = PipBendPoint(380, 230)
        let nodding = PipBend(chest: 0, head: 9 * Self.degree, limb: .tail, limbAngle: 0)
        #expect(nodding.forward(tip) == tip)
        let leaning = PipBend(chest: 4 * Self.degree, head: 0, limb: .tail, limbAngle: 0)
        #expect(leaning.forward(tip) != tip)
        // The chest weight is 1 here, so the tip is turned 4 degrees clockwise about the waist (y down).
        let w = PipBendGeometry.waist
        let c = cos(4 * Self.degree)
        let s = sin(4 * Self.degree)
        let dx = tip.x - w.x
        let dy = tip.y - w.y
        let moved = leaning.forward(tip)
        #expect(abs(moved.x - (w.x + c * dx - s * dy)) < 1e-9)
        #expect(abs(moved.y - (w.y + s * dx + c * dy)) < 1e-9)
    }

    private static let limbsWithGeometry: [PipLimb] = [.tail, .farEar, .nearEar, .nearArm, .farArm, .farArmRest]
    private static let quarter = Double.pi / 2

    @Test("Past its band, each limb turns whole a quarter turn clockwise: straight out goes round to the right")
    func limbTurnsWhole() throws {
        for limb in Self.limbsWithGeometry {
            let g = try #require(limb.geometry)
            let bend = PipBend(chest: 0, head: 0, limb: limb, limbAngle: Self.quarter)
            let d = g.end + 10
            let p = PipBendPoint(g.root.x + d * g.axis.x, g.root.y + d * g.axis.y)
            let moved = bend.forward(p)
            // A quarter turn clockwise with y down takes (x, y) to (-y, x).
            let expected = PipBendPoint(g.root.x + d * -g.axis.y, g.root.y + d * g.axis.x)
            #expect(abs(moved.x - expected.x) < 1e-6 && abs(moved.y - expected.y) < 1e-6, "\(limb): \(moved) vs \(expected)")
        }
    }

    @Test("Each limb's root end stays put")
    func limbRootStays() throws {
        for limb in Self.limbsWithGeometry {
            let g = try #require(limb.geometry)
            let bend = PipBend(chest: 0, head: 0, limb: limb, limbAngle: Self.quarter)
            // The art's axes are rounded, not exactly unit length: scale so the point's distance along the axis is as asked.
            let n2 = g.axis.x * g.axis.x + g.axis.y * g.axis.y
            for along in [g.start, g.start - 10] {
                let p = PipBendPoint(g.root.x + along / n2 * g.axis.x, g.root.y + along / n2 * g.axis.y)
                #expect(bend.forward(p) == p, "\(limb) at \(along)")
            }
        }
    }

    @Test("Half way up its band the tail is part turned: half the whole turn's displacement")
    func limbHalfWay() throws {
        let g = try #require(PipLimb.tail.geometry)
        let bend = PipBend(chest: 0, head: 0, limb: .tail, limbAngle: Self.quarter)
        // The art's axis is rounded, not exactly unit length: scale so the point's distance along it is exactly mid.
        let mid = (g.start + g.end) / 2
        let d = mid / (g.axis.x * g.axis.x + g.axis.y * g.axis.y)
        let p = PipBendPoint(g.root.x + d * g.axis.x, g.root.y + d * g.axis.y)
        let whole = PipBendPoint(g.root.x + d * -g.axis.y, g.root.y + d * g.axis.x)
        let expected = PipBendPoint(p.x + 0.5 * (whole.x - p.x), p.y + 0.5 * (whole.y - p.y))
        let moved = bend.forward(p)
        #expect(abs(moved.x - expected.x) < 1e-6 && abs(moved.y - expected.y) < 1e-6, "\(moved) vs \(expected)")
    }

    @Test("The head turns clockwise: a point to the right of the neck goes down, one to the left goes up")
    func headTurnsClockwise() {
        let bend = PipBend(chest: 0, head: 9 * Self.degree, limb: .none, limbAngle: 0)
        let n = PipBendGeometry.neck
        let right = PipBendPoint(n.x + 100, n.y - 300)
        let left = PipBendPoint(n.x - 100, n.y - 300)
        #expect(PipBend.headWeight(right) == 1)
        #expect(PipBend.headWeight(left) == 1)
        #expect(bend.forward(right).y > right.y)
        #expect(bend.forward(left).y < left.y)
    }

    @Test("Every limb's angle is clamped to its limit, whichever way it is past it")
    func clampedAngles() {
        for value in [10.0, -10.0] {
            var body = PipBody()
            body.chest = value
            body.head = value
            body.tail = value
            body.farEar = value
            body.nearEar = value
            body.nearArm = value
            body.farArm = value
            let held = body.clamped()
            #expect(PipBend(body: body, limb: .tail).limbAngle == held.tail)
            #expect(PipBend(body: body, limb: .farEar).limbAngle == held.farEar)
            #expect(PipBend(body: body, limb: .nearEar).limbAngle == held.nearEar)
            #expect(PipBend(body: body, limb: .nearArm).limbAngle == held.nearArm)
            #expect(PipBend(body: body, limb: .farArm).limbAngle == held.farArm)
            #expect(PipBend(body: body, limb: .farArmRest).limbAngle == held.farArm)
            for limb in PipLimb.allCases where limb != .none {
                #expect(abs(PipBend(body: body, limb: limb).limbAngle) < 10, "\(limb)")
            }
        }
    }

    @Test("At every limit, the source found for a bent point is within 0.1 px of where it came from")
    func inverse() {
        for limb in PipLimb.allCases {
            let points = PipBendSamples.points[limb] ?? []
            #expect(points.count >= 100, "\(limb)")
            for bend in Self.poses(for: limb) {
                var worst = 0.0
                for p in points {
                    let found = bend.source(of: bend.forward(p))
                    worst = max(worst, hypot(found.x - p.x, found.y - p.y))
                }
                #expect(worst <= 0.1, "\(limb) chest \(bend.chest) head \(bend.head) limb \(bend.limbAngle): \(worst)")
            }
        }
    }

    @Test("At every limit, nothing folds: the local stretch stays above 0.4")
    func noFolds() {
        for limb in PipLimb.allCases {
            for bend in Self.poses(for: limb) {
                let least = (PipBendSamples.points[limb] ?? []).map { bend.stretch(at: $0) }.min() ?? 1
                #expect(least >= 0.4, "\(limb) chest \(bend.chest) head \(bend.head) limb \(bend.limbAngle): \(least)")
            }
        }
    }

    @Test("From a body, each layer takes its own limb's angle, clamped")
    func fromBody() {
        var body = PipBody()
        body.head = 1
        body.chest = 0.02
        body.tail = 0.05
        body.farEar = -0.1
        body.nearEar = 0.12
        body.nearArm = 0.3
        body.farArm = -0.2
        #expect(PipBend(body: body, limb: .none) == PipBend(chest: 0.02, head: PipLimits.head, limb: .none, limbAngle: 0))
        #expect(PipBend(body: body, limb: .tail).limbAngle == 0.05)
        #expect(PipBend(body: body, limb: .farEar).limbAngle == -0.1)
        #expect(PipBend(body: body, limb: .nearEar).limbAngle == 0.12)
        #expect(PipBend(body: body, limb: .nearArm).limbAngle == 0.3)
        #expect(PipBend(body: body, limb: .farArm).limbAngle == -0.2)
        #expect(PipBend(body: body, limb: .farArmRest).limbAngle == -0.2)
    }
}
