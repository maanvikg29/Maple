import Foundation
import Testing
@testable import MapleCore

@Suite("Pip's body: his bending parts stay inside the limits the art was checked at")
struct PipBodyTests {
    private let degree = Double.pi / 180

    @Test("The limits are the spec's: head 9°, chest 4°, ears 14°, arms 25°, tail 10°")
    func limits() {
        #expect(abs(PipLimits.head - 9 * degree) < 1e-12)
        #expect(abs(PipLimits.chest - 4 * degree) < 1e-12)
        #expect(abs(PipLimits.ear - 14 * degree) < 1e-12)
        #expect(abs(PipLimits.arm - 25 * degree) < 1e-12)
        #expect(abs(PipLimits.tail - 10 * degree) < 1e-12)
        #expect(PipLimits.nearEyeReach == 7 && PipLimits.farEyeReachAcross == 2.5 && PipLimits.farEyeReachUpDown == 7)
    }

    @Test("At rest nothing is bent, his eyes look ahead and his face is the picture's")
    func rest() {
        let body = PipBody.rest
        #expect([body.head, body.chest, body.nearEar, body.farEar, body.nearArm, body.farArm, body.tail].allSatisfy { $0 == 0 })
        #expect(body.gaze == .ahead && body.face == .still(.asDrawn))
        #expect(body.isWithinLimits)
    }

    @Test("Clamping holds every part at its limit, keeps what's inside, and turns odd angles to rest")
    func clamped() {
        var body = PipBody()
        body.head = 1
        body.chest = -1
        body.nearEar = 0.1
        body.farEar = -2
        body.nearArm = .infinity
        body.farArm = .nan
        body.tail = 0.5
        let held = body.clamped()
        #expect(held.head == PipLimits.head && held.chest == -PipLimits.chest)
        #expect(held.nearEar == 0.1 && held.farEar == -PipLimits.ear)
        #expect(held.nearArm == 0 && held.farArm == 0)
        #expect(held.tail == PipLimits.tail)
        #expect(!body.isWithinLimits && held.isWithinLimits)
    }

    @Test("Exactly at a limit is within it; a hair past is not")
    func edges() {
        var body = PipBody()
        body.nearArm = PipLimits.arm
        #expect(body.isWithinLimits)
        body.nearArm = PipLimits.arm + 1e-6
        #expect(!body.isWithinLimits)
    }

    @Test("His gaze stays inside the circle, and odd values look ahead")
    func gaze() {
        #expect(PipGaze(x: 0.3, y: -0.4).clamped() == PipGaze(x: 0.3, y: -0.4))
        let far = PipGaze(x: 3, y: 4).clamped()
        #expect(abs(far.x - 0.6) < 1e-12 && abs(far.y - 0.8) < 1e-12)
        #expect(PipGaze(x: .nan, y: 0).clamped() == .ahead)
        #expect(PipGaze(x: 0, y: .infinity).clamped() == .ahead)
        var body = PipBody()
        body.gaze = PipGaze(x: 2, y: 0)
        #expect(!body.isWithinLimits)
        #expect(body.clamped().gaze == PipGaze(x: 1, y: 0))
    }

    @Test("The near eye slides 7 px each way; the far one 2.5 across and 7 up and down")
    func eyeOffsets() {
        let right = PipGaze(x: 1, y: 0)
        #expect(right.nearOffset.x == 7 && right.nearOffset.y == 0)
        #expect(right.farOffset.x == 2.5 && right.farOffset.y == 0)
        let up = PipGaze(x: 0, y: -1)
        #expect(up.nearOffset.y == -7 && up.farOffset.y == -7)
        // Past the circle, the offsets are the clamped gaze's.
        #expect(PipGaze(x: 10, y: 0).nearOffset.x == 7)
    }
}
