import Foundation

/// The receipt's gauge with the van (the owner, 29 Nov 2026, of the old receipt: "even this part is of the old maple
/// see how to make it like the new version"): the clock's face, the session's length as a pale wedge from 12 as the
/// clock showed it, and syrup poured into the wedge for the minutes that counted, with the long hand following the
/// syrup round. Pure: the same inputs always give the same frame.
public enum VanGauge {
    /// A stretch of the face, as fractions of the whole face clockwise from 12.
    public struct Run: Sendable, Equatable {
        public let start: Double
        public let end: Double

        public init(start: Double, end: Double) {
            self.start = start
            self.end = end
        }
    }

    /// When the pour starts and when it has all gone in, in seconds into the receipt's finish (`FinishTimeline`): over
    /// before the finish comes to rest, so its timeline never stops mid-pour.
    public static let pourStart = 0.1
    public static let pourEnd = 1.3

    /// How much of the face the session's length takes: its minutes over an hour, as the clock showed it, and the whole
    /// face from an hour up.
    public static func wedge(plannedMinutes: Int) -> Double {
        guard plannedMinutes > 0 else { return 0 }
        return min(1, Double(plannedMinutes) / 60)
    }

    /// The marks that counted (`MarkState.lit`) as runs of the wedge, the marks spread evenly across it, clockwise from
    /// 12; counted marks side by side make one run.
    public static func syrup(marks: [MarkState], wedge: Double) -> [Run] {
        guard !marks.isEmpty, wedge > 0 else { return [] }
        let step = wedge / Double(marks.count)
        var runs: [Run] = []
        var start: Int?
        for (index, mark) in marks.enumerated() {
            if mark == .lit {
                if start == nil { start = index }
            } else if let first = start {
                runs.append(Run(start: Double(first) * step, end: Double(index) * step))
                start = nil
            }
        }
        if let first = start {
            runs.append(Run(start: Double(first) * step, end: wedge))
        }
        return runs
    }

    /// How far the syrup has poured `t` seconds into the finish: 0 before it starts, 1 once it has all gone in, easing
    /// in and out between. A still frame with no time (NaN) is the settled one; with Reduce Motion the syrup is simply
    /// there.
    public static func poured(at t: Double, reduceMotion: Bool) -> Double {
        if reduceMotion || t.isNaN { return 1 }
        guard t > pourStart else { return 0 }
        guard t < pourEnd else { return 1 }
        let u = (t - pourStart) / (pourEnd - pourStart)
        return u * u * (3 - 2 * u)
    }

    /// The runs as far round as the pour has come: its front sweeps the wedge clockwise as `level` goes from 0 to 1.
    public static func clip(_ runs: [Run], wedge: Double, level: Double) -> [Run] {
        let front = Self.front(wedge: wedge, level: level)
        return runs.compactMap { run in
            guard run.start < front else { return nil }
            return Run(start: run.start, end: min(run.end, front))
        }
    }

    /// The long hand, as a fraction of the face from 12: with the pour's front, stopping where the counted time ends.
    /// When nothing counted it stays at 12.
    public static func hand(_ runs: [Run], wedge: Double, level: Double) -> Double {
        guard let last = runs.last else { return 0 }
        return min(front(wedge: wedge, level: level), last.end)
    }

    private static func front(wedge: Double, level: Double) -> Double {
        wedge * (level.isNaN ? 1 : min(1, max(0, level)))
    }
}
