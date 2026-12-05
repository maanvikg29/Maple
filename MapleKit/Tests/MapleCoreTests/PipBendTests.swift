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
