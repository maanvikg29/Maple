import Foundation
import Testing
@testable import MapleCore

@Suite("Pip's layer boxes: a box snapped to the offscreen grid, and every layer stays inside its box at his limits")
struct PipLayerCropTests {
    private let box = PipLayerBox(x0: 101, y0: 47.5, x1: 523.25, y1: 618)
    private let corner = PipBendPoint(190, 135)

    @Test("A box holds its top-left edge and not its bottom-right one")
    func contains() {
        #expect(box.contains(PipBendPoint(101, 47.5)))
        #expect(box.contains(PipBendPoint(523.2, 617.9)))
        #expect(!box.contains(PipBendPoint(523.25, 300)))
        #expect(!box.contains(PipBendPoint(300, 618)))
        #expect(!box.contains(PipBendPoint(100.9, 300)))
        #expect(!box.contains(PipBendPoint(300, 47.4)))
        #expect(box.width == 422.25)
        #expect(box.height == 570.5)
    }

    @Test("Snapped, a box only grows, by less than a step, to whole steps from the corner", arguments: [1.2, 2.772, 3, 9])
    func snapped(grid: Double) {
        let step = 1 / grid
        for box in [box, PipLayerBox(x0: 190, y0: 135, x1: 800, y1: 715), PipLayerBox(x0: -92, y0: 3.3, x1: 880, y1: 900.7)] {
            let crop = box.snapped(from: corner, grid: grid)
            let edges = [(crop.x0, box.x0, corner.x), (crop.y0, box.y0, corner.y)]
            for (snapped, was, from) in edges {
                #expect(snapped <= was)
                #expect(was - snapped < step)
                let steps = (snapped - from) * grid
                #expect(abs(steps - steps.rounded()) < 1e-9)
            }
            for (snapped, was, from) in [(crop.x1, box.x1, corner.x), (crop.y1, box.y1, corner.y)] {
                #expect(snapped >= was)
                #expect(snapped - was < step)
                let steps = (snapped - from) * grid
                #expect(abs(steps - steps.rounded()) < 1e-9)
            }
        }
    }

    @Test("A grid that isn't a positive number gives the box back", arguments: [0, -1, Double.nan, Double.infinity])
    func badGrid(grid: Double) {
        #expect(box.snapped(from: corner, grid: grid) == box)
    }

    @Test("Every sample point of every layer stays inside its layer's box at the limit poses and every corner of his limits")
    func boxesHoldTheLayers() {
        for limb in PipLimb.allCases {
            let points = PipBendSamples.points[limb] ?? []
            #expect(!points.isEmpty)
            let boxes = Self.boxes(limb)
            var bends = PipLimitPoses.all.map { PipBend(body: $0.body, limb: limb) }
            let reach = Self.reach(limb)
            for chest in [-PipLimits.chest, PipLimits.chest] {
                for head in [-PipLimits.head, PipLimits.head] {
                    for turn in [-reach, reach] {
                        bends.append(PipBend(chest: chest, head: head, limb: limb, limbAngle: turn))
                    }
                }
            }
            for bend in bends {
                for point in points {
                    let moved = bend.forward(point)
                    #expect(boxes.contains { $0.contains(moved) }, "\(limb) \(point) -> \(moved) at \(bend)")
                }
            }
        }
    }

    /// The boxes a limb's layers have: `.none` is his body and his head.
    private static func boxes(_ limb: PipLimb) -> [PipLayerBox] {
        switch limb {
        case .none: [PipLayerBoxes.body, PipLayerBoxes.head]
        case .tail: [PipLayerBoxes.tail]
        case .farEar: [PipLayerBoxes.farEar]
        case .nearEar: [PipLayerBoxes.nearEar]
        case .nearArm: [PipLayerBoxes.nearArm]
        case .farArm: [PipLayerBoxes.farArm]
        case .farArmRest: [PipLayerBoxes.farArmRest]
        }
    }

    /// How far a limb's own turn goes either way.
    private static func reach(_ limb: PipLimb) -> Double {
        switch limb {
        case .none: 0
        case .tail: PipLimits.tail
        case .farEar, .nearEar: PipLimits.ear
        case .nearArm, .farArm, .farArmRest: PipLimits.arm
        }
    }
}
