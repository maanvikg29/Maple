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

    /// Running, `phase` strides along (a stride is two steps), `ramp` easing it in and out (0 to 1). He leans into it
    /// from the waist (3°) with his head up to look ahead, and bobs with each step. His ears stream back and flutter
    /// twice a stride, his near arm pumps 20° each way, and his tail streams out behind. His far arm rests, or holds
    /// the basket.
    static func run(_ pose: inout PipHomePose, phase: Double, ramp: Double) {
        guard phase.isFinite, ramp.isFinite else { return }
        let degree = PipCurve.degree
        let beat = 2 * Double.pi * phase
        pose.lift = 6 * abs(sin(beat))
        pose.stretchY = 1 + 0.02 * abs(sin(beat))
        pose.body.chest += 3 * degree * ramp
        pose.body.head -= 3 * degree * ramp
        pose.body.nearEar -= ramp * (10 * degree - 2 * degree * sin(2 * beat))
        pose.body.farEar -= ramp * (10 * degree - 2 * degree * sin(2 * beat + 1.3))
        pose.body.nearArm += 20 * degree * ramp * sin(beat)
        pose.body.tail -= ramp * (7 * degree - 2 * degree * sin(2 * beat))
        pose.body.gaze = PipGaze(x: 0.8 * ramp, y: 0)
    }

    /// Climbing, `phase` strides along, `down` how much of the way is downward (-1 straight up, 1 straight down),
    /// `ramp` easing it in and out. Both his paws stay up on the bark and reach up in turn with his steps, and his head
    /// and eyes look the way he goes (his head up to 6°).
    static func climb(_ pose: inout PipHomePose, phase: Double, down: Double, ramp: Double) {
        guard phase.isFinite, down.isFinite, ramp.isFinite else { return }
        let degree = PipCurve.degree
        let beat = 2 * Double.pi * phase
        // Both paws stay up on the bark (4° at the least), and reach right up in turn (24°).
        pose.body.nearArm -= ramp * (14 * degree + 10 * degree * sin(beat))
        pose.body.farArm -= ramp * (14 * degree - 10 * degree * sin(beat))
        pose.body.head += 6 * degree * ramp * down
        pose.body.gaze = PipGaze(x: 0.2 * ramp, y: 0.8 * ramp * down)
    }
}
