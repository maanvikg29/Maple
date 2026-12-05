import Foundation
import Testing
@testable import MapleCore

@Suite("The small curves Pip's moves are made of")
struct PipCurveTests {
    @Test("frac is the part after the point, from 0 up to but not including 1, and 0 for what isn't a number")
    func frac() {
        #expect(PipCurve.frac(2.5) == 0.5)
        #expect(PipCurve.frac(-0.25) == 0.75)
        #expect(PipCurve.frac(-1) == 0)
        #expect(PipCurve.frac(-1e-20) == 0)
        #expect(PipCurve.frac(.nan) == 0)
        #expect(PipCurve.frac(.infinity) == 0)
        #expect(PipCurve.frac(-.infinity) == 0)
    }

    @Test("bump rises to 1 in the middle and is 0 outside 0...1 and for what isn't a number")
    func bump() {
        #expect(PipCurve.bump(0) == 0)
        #expect(abs(PipCurve.bump(0.5) - 1) < 1e-12)
        #expect(PipCurve.bump(1) == 0)
        #expect(PipCurve.bump(-1) == 0)
        #expect(PipCurve.bump(.nan) == 0)
    }

    @Test("window rises over `edge`, falls over `edge`, and stays within 0...1 whatever the edge")
    func window() {
        #expect(PipCurve.window(1, 1, 2, edge: 0) == 1)
        #expect(PipCurve.window(1.5, 1, 2, edge: 0) == 1)
        #expect(PipCurve.window(2, 1, 2, edge: 0) == 0)
        #expect(PipCurve.window(0.5, 1, 2, edge: 0) == 0)
        for t in stride(from: 0.0, through: 2, by: 0.05) {
            #expect(PipCurve.window(t, 1, 1, edge: 0.1) == 0, "zero width at \(t)")
            #expect(PipCurve.window(t, 1, 1, edge: 0) == 0, "zero width, no edge at \(t)")
        }
        var last = PipCurve.window(0, 0, 1, edge: 0.8)
        for t in stride(from: 0.01, through: 1, by: 0.01) {
            let now = PipCurve.window(t, 0, 1, edge: 0.8)
            #expect(now >= 0 && now <= 1, "at \(t)")
            #expect(abs(now - last) < 0.1, "no jump at \(t)")
            last = now
        }
    }

    @Test("part on a zero-width span is 0 before it and 1 at and after it")
    func part() {
        #expect(PipCurve.part(0.9, 1, 1) == 0)
        #expect(PipCurve.part(1, 1, 1) == 1)
        #expect(PipCurve.part(2, 1, 1) == 1)
        #expect(PipCurve.part(1.5, 1, 2) == 0.5)
        #expect(PipCurve.part(0, 1, 2) == 0 && PipCurve.part(3, 1, 2) == 1)
    }

    @Test("unit is fixed for the same arguments and from 0 up to 1 for any index")
    func unit() {
        for index in [0, 1, -1, -37, 1_000_003, Int.max, Int.min] {
            for salt in [0, 7, -3, Int.max] {
                let value = PipCurve.unit(index, salt)
                #expect(value == PipCurve.unit(index, salt))
                #expect(value >= 0 && value < 1, "\(index), \(salt)")
            }
        }
    }
}
