import Foundation
import Testing
@testable import MapleCore

@Suite("The GPU check's limit poses and DEBUG's faces: the plan's table in order, and the faces by name")
struct PipLimitPosesTests {
    private let degree = Double.pi / 180

    /// A body at rest with `set` applied.
    private func posed(_ set: (inout PipBody) -> Void) -> PipBody {
        var body = PipBody.rest
        set(&body)
        return body
    }

    /// Every angle within a billionth of a radian, and the same gaze and face.
    private func same(_ a: PipBody?, _ b: PipBody) -> Bool {
        guard let a else { return false }
        let angles = [a.head - b.head, a.chest - b.chest, a.nearEar - b.nearEar, a.farEar - b.farEar, a.nearArm - b.nearArm,
                      a.farArm - b.farArm, a.tail - b.tail]
        return angles.allSatisfy { abs($0) < 1e-9 } && a.gaze == b.gaze && a.face == b.face
    }

    @Test("Nine poses, named as the art script names its renders")
    func names() {
        #expect(PipLimitPoses.all.map(\.name) == [
            "rest", "head-9", "head+9", "chest-4-head-9", "chest+4-head+9", "ears-14", "ears+14", "limbs-", "limbs+",
        ])
    }

    @Test("Each pose bends only its own parts, each to his limit, in degrees as the table says")
    func bodies() {
        #expect(PipLimitPoses.body(0) == .rest)
        #expect(same(PipLimitPoses.body(1), posed { $0.head = -9 * degree }))
        #expect(same(PipLimitPoses.body(2), posed { $0.head = 9 * degree }))
        #expect(same(PipLimitPoses.body(3), posed { $0.chest = -4 * degree; $0.head = -9 * degree }))
        #expect(same(PipLimitPoses.body(4), posed { $0.chest = 4 * degree; $0.head = 9 * degree }))
        #expect(same(PipLimitPoses.body(5), posed { $0.nearEar = -14 * degree; $0.farEar = -14 * degree }))
        #expect(same(PipLimitPoses.body(6), posed { $0.nearEar = 14 * degree; $0.farEar = 14 * degree }))
        #expect(same(PipLimitPoses.body(7), posed { $0.nearArm = -25 * degree; $0.farArm = -25 * degree; $0.tail = -10 * degree }))
        #expect(same(PipLimitPoses.body(8), posed { $0.nearArm = 25 * degree; $0.farArm = 25 * degree; $0.tail = 10 * degree }))
    }

    @Test("Every pose is inside his limits, so the app draws it unclamped")
    func withinLimits() {
        for (name, body) in PipLimitPoses.all {
            #expect(body.isWithinLimits, "\(name)")
        }
    }

    @Test("There is no pose outside the table")
    func outside() {
        #expect(PipLimitPoses.body(-1) == nil)
        #expect(PipLimitPoses.body(9) == nil)
        #expect(PipLimitPoses.body(.max) == nil)
    }

    @Test("Faces by the names -MapleDemoPipFace takes, and nothing for any other")
    func faces() {
        let faces: [String: PipFace] = [
            "asDrawn": .asDrawn, "happy": .happy, "surprised": .surprised, "sleepy": .sleepy, "content": .content,
            "cheeky": .cheeky, "focused": .focused, "oops": .oops, "yawn": .yawn,
        ]
        #expect(PipFace.byName == faces)
        #expect(PipFace.byName["Happy"] == nil)
        #expect(PipFace.byName[""] == nil)
    }
}
