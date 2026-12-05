import Foundation
import Testing
@testable import MapleCore

@Suite("Pip's feet step in turn: the near one tips its toes up, the far one lifts behind his belly")
struct PipFeetTests {
    private let phases = stride(from: -1.0, through: 3, by: 0.01).map { $0 }

    @Test("Standing, both feet are planted where the picture has them")
    func still() {
        #expect(PipFeet.Pair.still.near == .planted)
        #expect(PipFeet.Pair.still.far == .planted)
        #expect(PipHomePose.rest.feet == .still)
        #expect(PipFeet.Foot.planted.lift == 0 && PipFeet.Foot.planted.tilt == 0)
    }

    @Test("A stride: the near foot steps, then the far one; both are down between steps")
    func stepping() {
        #expect(PipFeet.stepping(phase: 0) == .still)
        #expect(PipFeet.stepping(phase: 0.5) == .still)
        let near = PipFeet.stepping(phase: 0.25)
        #expect(abs(near.near.tilt - PipFeet.maxTilt) < 1e-9)
        #expect(near.far == .planted)
        let far = PipFeet.stepping(phase: 0.75)
        #expect(abs(far.far.lift - PipFeet.maxLift) < 1e-9)
        #expect(far.near == .planted)
    }

    @Test("Never both off the ground, never past the most a foot does, and the near foot never lifts or tips down")
    func bounded() {
        for phase in phases {
            let feet = PipFeet.stepping(phase: phase)
            #expect(feet.near == .planted || feet.far == .planted)
            #expect(feet.near.tilt >= 0 && feet.near.tilt <= PipFeet.maxTilt + 1e-9)
            #expect(feet.far.lift >= 0 && feet.far.lift <= PipFeet.maxLift + 1e-9)
            #expect(feet.near.lift == 0)
            #expect(feet.far.tilt == 0)
        }
    }

    @Test("A stride repeats, and any phase is safe")
    func repeats() {
        #expect(PipFeet.stepping(phase: 1.25) == PipFeet.stepping(phase: 0.25))
        #expect(PipFeet.stepping(phase: -0.75) == PipFeet.stepping(phase: 0.25))
        #expect(PipFeet.stepping(phase: .nan) == .still)
        #expect(PipFeet.stepping(phase: .infinity) == .still)
    }

    @Test("Held up, they kick in turn: both move, quickly, and stay within a step's reach")
    func kicking() {
        let times = stride(from: 0.0, through: 2, by: 1.0 / 60).map { $0 }
        let frames = times.map { PipFeet.kicking(at: $0) }
        #expect(frames.contains { $0.near.tilt > 0.6 * PipFeet.maxTilt })
        #expect(frames.contains { $0.far.lift > 0.6 * PipFeet.maxLift })
        for feet in frames {
            #expect(feet.near.tilt >= 0 && feet.near.tilt <= PipFeet.maxTilt + 1e-9)
            #expect(feet.far.lift >= 0 && feet.far.lift <= PipFeet.maxLift + 1e-9)
        }
        // Quicker than a walk's stride: a kick of each foot every third of a second or so.
        let kicks = zip(frames, frames.dropFirst()).filter { $0.near.tilt < 0.05 && $1.near.tilt >= 0.05 }.count
        #expect(kicks >= 5)
        #expect(PipFeet.kicking(at: .nan) == .still)
    }

    @Test("Easing into and out of a step scales the feet from planted to the full step")
    func scaled() {
        let full = PipFeet.stepping(phase: 0.25)
        #expect(PipFeet.scaled(full, by: 0) == .still)
        #expect(PipFeet.scaled(full, by: 1) == full)
        #expect(PipFeet.scaled(full, by: 2) == full)
        #expect(PipFeet.scaled(full, by: -1) == .still)
        #expect(PipFeet.scaled(full, by: .nan) == .still)
    }

    @Test("Walking at home, his feet step; standing at the end, they're planted")
    func walking() {
        let act = PipAct.stroll
        let times = stride(from: 0.0, through: act.seconds, by: 1.0 / 30).map { $0 }
        let stepped = times.map { act.scene(at: $0).pose.feet }
        #expect(stepped.contains { $0.near.tilt > 0.5 * PipFeet.maxTilt })
        #expect(stepped.contains { $0.far.lift > 0.5 * PipFeet.maxLift })
        #expect(act.scene(at: act.seconds).pose.feet == .still)
        #expect(act.scene(at: 0).pose.feet == .still)
    }

    @Test("Mid-hop his feet tuck up; on the ground they're planted")
    func hopping() {
        let act = PipAct.hop
        let air = act.scene(at: 0.41).pose
        #expect(air.lift > 0)
        #expect(air.feet.near.tilt > 0 && air.feet.far.lift > 0)
        #expect(act.scene(at: 0.05).pose.feet == .still)
        #expect(act.scene(at: 1.2).pose.feet == .still)
    }
}
