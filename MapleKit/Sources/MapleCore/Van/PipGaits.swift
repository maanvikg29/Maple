import Foundation

/// How his body goes with his steps (spec `2026-11-30-pip-alive-design.md` §2.4), for home's walks, his way home and
/// the films. Each adds to a pose's body; the caller places him and steps his feet. Pure.
enum PipGaits {
    /// Walking, `steps` steps along (a stride is two: the near foot's, then the far one's), each `stepSeconds` long.
    /// `steady` eases the walk in and out (0 to 1), and `bob` is how high he rises between steps. His body dips with a
    /// small squash as each foot lands, and his head bobs 0.06 s after it and tilts toward each stepping foot. His ears
    /// bounce, his near arm swings 12° each way, and his tail sways 5°, a little behind his steps. His far arm rests.
    static func walk(_ pose: inout PipHomePose, steps: Double, stepSeconds: Double, steady: Double, bob: Double) {
        guard steps.isFinite, steady.isFinite else { return }
        let degree = PipCurve.degree
        let up = PipCurve.bump(PipCurve.frac(steps))
        let lag = min(0.25, 0.06 / max(stepSeconds, 0.01))
        let late = PipCurve.bump(PipCurve.frac(steps - lag))
        let side = Int(steps.rounded(.down)).isMultiple(of: 2) ? 1.0 : -1.0
        pose.lift = bob * steady * up
        pose.stretchY = 1 + 0.012 * steady * (2 * up - 1)
        pose.stretchX = 1 - 0.6 * (pose.stretchY - 1)
        pose.body.head += steady * (1.5 * degree * (1 - 2 * late) + 2 * degree * side * up)
        pose.body.nearEar -= 2.5 * degree * steady * (1 - up)
        pose.body.farEar += 2.5 * degree * steady * (1 - up)
        pose.body.nearArm += 12 * degree * steady * sin(.pi * steps)
        pose.body.tail += 5 * degree * steady * sin(.pi * (steps - 0.25))
    }
}
