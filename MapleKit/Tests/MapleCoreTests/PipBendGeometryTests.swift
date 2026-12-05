import Foundation
import Testing
@testable import MapleCore

@Suite("The bend's geometry, measured on Pip's close-up")
struct PipBendGeometryTests {
    @Test("Seven layers, the shader's numbers 0 to 6; only body and head have no limb of their own")
    func limbs() {
        #expect(PipLimb.allCases.map(\.rawValue) == [0, 1, 2, 3, 4, 5, 6])
        #expect(PipLimb.none.geometry == nil)
        #expect(PipLimb.allCases.filter { $0 != .none }.allSatisfy { $0.geometry != nil })
        #expect(PipLimb.farArm.geometry == PipBendGeometry.farArm && PipLimb.farArmRest.geometry == PipBendGeometry.farArmRest)
    }

    @Test("Each limb's axis is a unit direction, and its weight rises from start to end")
    func limbBands() {
        for limb in PipLimb.allCases {
            guard let g = limb.geometry else { continue }
            #expect(abs(hypot(g.axis.x, g.axis.y) - 1) < 0.002, "\(limb)")
            #expect(g.start < g.end, "\(limb)")
        }
    }

    @Test("The seam runs left to right under his chin, past both sides of him, and the neck sits on it")
    func seam() {
        let seam = PipBendGeometry.seam
        #expect(seam.count == 15)
        #expect(zip(seam, seam.dropFirst()).allSatisfy { $0.x < $1.x })
        #expect(seam.first!.x <= 250 && seam.last!.x >= 660)
        let neck = PipBendGeometry.neck
        let nearest = seam.map { hypot($0.x - neck.x, $0.y - neck.y) }.min()!
        #expect(nearest < 12)
        #expect(PipBendGeometry.seamTop < seam.map(\.y).min()!)
    }

    @Test("The chest rises toward his head, and the head's band is as measured")
    func bands() {
        #expect(PipBendGeometry.chestLow > PipBendGeometry.chestHigh)
        #expect(PipBendGeometry.headBandMin == 56 && PipBendGeometry.headBandPerDistance == 0.6)
        #expect(PipBendGeometry.headBandBelow == 0.32)
        #expect(PipBendGeometry.sourceSteps == 12)
    }
}
