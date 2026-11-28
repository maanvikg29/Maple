import Foundation
import Testing
@testable import MapleCore

@Suite("The receipt's gauge with the van: the session's length as a pale wedge, syrup poured in for what counted")
struct VanGaugeTests {
    @Test("The wedge is the length over an hour, as on the clock, and the whole face from an hour up")
    func wedge() {
        #expect(VanGauge.wedge(plannedMinutes: 50) == 50.0 / 60)
        #expect(VanGauge.wedge(plannedMinutes: 15) == 15.0 / 60)
        #expect(VanGauge.wedge(plannedMinutes: 60) == 1)
        #expect(VanGauge.wedge(plannedMinutes: 150) == 1)
        #expect(VanGauge.wedge(plannedMinutes: 0) == 0)
        #expect(VanGauge.wedge(plannedMinutes: -5) == 0)
    }

    @Test("Syrup fills the counted marks, side by side runs joined; the marks that didn't count stay pale")
    func runs() {
        let marks: [MarkState] = [.lit, .lit, .gap, .lit]
        let runs = VanGauge.syrup(marks: marks, wedge: 0.5)
        #expect(runs == [VanGauge.Run(start: 0, end: 0.25), VanGauge.Run(start: 0.375, end: 0.5)])
        #expect(VanGauge.syrup(marks: [], wedge: 0.5).isEmpty)
        #expect(VanGauge.syrup(marks: [.gap, .gap], wedge: 1).isEmpty)
        #expect(VanGauge.syrup(marks: Array(repeating: .lit, count: 50), wedge: 50.0 / 60) == [VanGauge.Run(start: 0, end: 50.0 / 60)])
    }

    @Test("An early end fills only up to where it ended")
    func earlyEnd() {
        let marks = Array(repeating: MarkState.lit, count: 18) + Array(repeating: MarkState.gap, count: 32)
        let runs = VanGauge.syrup(marks: marks, wedge: 50.0 / 60)
        #expect(runs.count == 1)
        #expect(abs(runs[0].end - 18.0 / 60) < 1e-9)
    }

    @Test("The syrup pours in as the finish plays: none at first, all of it by the end, and only ever more")
    func pours() {
        #expect(VanGauge.poured(at: -1, reduceMotion: false) == 0)
        #expect(VanGauge.poured(at: 0, reduceMotion: false) == 0)
        #expect(VanGauge.poured(at: VanGauge.pourEnd, reduceMotion: false) == 1)
        #expect(VanGauge.poured(at: 100, reduceMotion: false) == 1)
        // A still frame with no time is the settled one.
        #expect(VanGauge.poured(at: .nan, reduceMotion: false) == 1)
        let levels = stride(from: -0.5, through: 3, by: 1.0 / 30).map { VanGauge.poured(at: $0, reduceMotion: false) }
        for (a, b) in zip(levels, levels.dropFirst()) { #expect(b >= a) }
        #expect(levels.contains { $0 > 0.2 && $0 < 0.8 })
        // It is over before the receipt's finish comes to rest, so the timeline never stops mid-pour.
        #expect(VanGauge.pourEnd < 1.7)
    }

    @Test("With Reduce Motion the syrup is simply there")
    func reduceMotion() {
        #expect(VanGauge.poured(at: 0, reduceMotion: true) == 1)
        #expect(VanGauge.poured(at: 0.3, reduceMotion: true) == 1)
    }

    @Test("Part-way through the pour, the syrup reaches only as far round as the pour has come")
    func clipped() {
        let runs = [VanGauge.Run(start: 0, end: 0.25), VanGauge.Run(start: 0.375, end: 0.5)]
        #expect(VanGauge.clip(runs, wedge: 0.5, level: 0).isEmpty)
        #expect(VanGauge.clip(runs, wedge: 0.5, level: 0.25) == [VanGauge.Run(start: 0, end: 0.125)])
        #expect(VanGauge.clip(runs, wedge: 0.5, level: 0.8) == [VanGauge.Run(start: 0, end: 0.25), VanGauge.Run(start: 0.375, end: 0.4)])
        #expect(VanGauge.clip(runs, wedge: 0.5, level: 1) == runs)
    }

    @Test("The long hand follows the syrup and stops where the counted time ends")
    func hand() {
        let runs = [VanGauge.Run(start: 0, end: 0.3)]
        #expect(VanGauge.hand(runs, wedge: 50.0 / 60, level: 0) == 0)
        #expect(abs(VanGauge.hand(runs, wedge: 50.0 / 60, level: 0.2) - 50.0 / 60 * 0.2) < 1e-9)
        #expect(VanGauge.hand(runs, wedge: 50.0 / 60, level: 1) == 0.3)
        // Nothing counted: the hand stays at 12.
        #expect(VanGauge.hand([], wedge: 50.0 / 60, level: 1) == 0)
    }
}
