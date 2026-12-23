import Foundation
import Testing
@testable import MapleCore

@Suite("Springs: his ears, tail, arms and squash trail behind, overshoot a little and settle, from the time alone")
struct PipSpringTests {
    /// 0 until 1 s, then 1.
    private func step(_ t: Double) -> [Double] { [t < 1 ? 0 : 1] }

    @Test("A spring that has nothing to follow sits on its target")
    func still() {
        let value = PipSpring.follow([.ear, .tail], at: 3, target: { _ in [0.2, -0.1] })
        #expect(abs(value[0] - 0.2) < 1e-12 && abs(value[1] + 0.1) < 1e-12)
    }

    @Test("After a jump it trails, overshoots a little, and is within 5% half a second later")
    func trailsAndSettles() {
        let late = PipSpring.follow([.ear], at: 1.03, target: step)[0]
        #expect(late < 0.5)
        let peak = stride(from: 1.0, through: 1.6, by: 0.01).map { PipSpring.follow([.ear], at: $0, target: step)[0] }.max()!
        #expect(peak > 1.02 && peak < 1.5)
        let settled = PipSpring.follow([.ear], at: 1.5, target: step)[0]
        #expect(abs(settled - 1) < 0.05)
    }

    @Test("Every spring settles within half a second of a stop")
    func allSettle() {
        for spring in [PipSpring.ear, .tail, .arm, .squash] {
            let settled = PipSpring.follow([spring], at: 1.5, target: step)[0]
            #expect(abs(settled - 1) < 0.06, "\(spring)")
        }
    }

    @Test("A spring started at `since` begins in step with its target")
    func since() {
        let value = PipSpring.follow([.ear], at: 1, since: 1, target: step)[0]
        #expect(value == 1)
        // In step with a moving target it is still close behind it 0.02 s on (about 0.003 behind, as a damped spring
        // falls back); started from rest it would still be near 0.
        let soon = PipSpring.follow([.ear], at: 1.02, since: 1, target: { t in [t - 1] })[0]
        #expect(abs(soon - 0.02) < 0.005)
    }

    @Test("The same moment always gives the same value, and nearby moments nearby values")
    func pure() {
        let ramp: (Double) -> [Double] = { t in [min(1, max(0, t - 1))] }
        let a = PipSpring.follow([.tail], at: 2.137, target: ramp)
        let b = PipSpring.follow([.tail], at: 2.137, target: ramp)
        #expect(a == b)
        let next = PipSpring.follow([.tail], at: 2.137 + 1.0 / 120, target: ramp)
        #expect(abs(next[0] - a[0]) < 0.02)
    }

    @Test("An odd time gives the target, never a number that isn't one")
    func oddTimes() {
        #expect(PipSpring.follow([.ear], at: .nan, target: { _ in [0.3] }) == [0.3])
        #expect(PipSpring.follow([.ear], at: .infinity, target: { _ in [0.3] }) == [0.3])
        #expect(PipSpring.follow([.ear], at: 1, target: { _ in [.nan] }) == [0])
    }

    @Test("Run over targets sampled beforehand, springs land where following the same targets does")
    func runMatchesFollow() {
        // Sampled just as `follow` samples it, so the two see the same targets.
        let wave: (Double) -> [Double] = { t in [sin(7 * t)] }
        let begin = 1.4 - PipSpring.window
        let count = max(1, Int(((1.4 - begin) / PipSpring.step).rounded(.up)))
        let h = (1.4 - begin) / Double(count)
        let samples = (0 ... count).map { k in wave(begin + Double(k) * h) }
        let run = PipSpring.run([.ear], targets: samples, step: h)
        let follow = PipSpring.follow([.ear], at: 1.4, target: wave)
        #expect(abs(run[0] - follow[0]) < 1e-9)
        #expect(PipSpring.run([.ear], targets: [], step: h).isEmpty)
        #expect(PipSpring.run([.ear], targets: [[0.25]], step: h) == [0.25])
    }

    @Test("A target that jumps right where it starts isn't read as racing: the spring starts at its steady speed")
    func jumpAtTheStart() {
        let h = PipSpring.step
        // Jumps 1 between its first two samples, then holds still.
        // Read as racing at 1/step a second, it would be past the target already; it is only just pulled towards it.
        let jumped = PipSpring.run([.ear], targets: [[0]] + Array(repeating: [1], count: 6), step: h)[0]
        #expect(jumped > 0 && jumped < 0.2)
        // Moving steadily, it starts at that speed and keeps up near enough.
        let steady = PipSpring.run([.ear], targets: (0 ... 6).map { [Double($0) * h] }, step: h)[0]
        #expect(abs(steady - 6 * h) < 0.01)
    }

    @Test("Given a start, a spring begins there and is pulled to its target from it")
    func startsWhereTold() {
        let h = PipSpring.step
        let targets = Array(repeating: [1.0], count: 3)
        let moved = PipSpring.run([.ear], targets: targets, step: h, start: [0])[0]
        #expect(moved > 0 && moved < 0.1)
        #expect(PipSpring.run([.ear], targets: targets, step: h, start: nil) == [1])
    }

    @Test("His eyes settle on a new spot in about a tenth of a second, without overshooting")
    func eyes() {
        let soon = PipSpring.follow([.eyes], at: 1.12, target: step)[0]
        #expect(soon > 0.9 && soon <= 1)
        let all = stride(from: 1.0, through: 1.5, by: 0.005).map { PipSpring.follow([.eyes], at: $0, target: step)[0] }
        #expect(all.allSatisfy { $0 <= 1 + 1e-6 })
    }
}
