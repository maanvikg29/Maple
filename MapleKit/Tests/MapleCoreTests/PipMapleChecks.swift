import Foundation
@testable import MapleCore

/// Checks the fall's, the maple's and the films' tests share (spec `2026-11-30-pip-alive-design.md` §2.6, §2.8).
enum PipMapleChecks {
    static let degree = Double.pi / 180

    /// The faces a run of frames shows, in order, from mixes sampled at 120 a second: each face that shows for longer
    /// than a blink or a dissolve (0.13 s), a face that shows twice running (as either side of a blink) counted once.
    static func faces(_ mixes: [PipFaceMix]) -> [PipFace] {
        var runs: [(face: PipFace, count: Int)] = []
        for mix in mixes {
            if let last = runs.last, last.face == mix.main {
                runs[runs.count - 1].count += 1
            } else {
                runs.append((mix.main, 1))
            }
        }
        var shown: [PipFace] = []
        for run in runs where Double(run.count) / 120 > 0.13 && shown.last != run.face {
            shown.append(run.face)
        }
        return shown
    }

    /// Pip in the maple as the stage's checks take a pose (`PipMotionChecks`, Task 22): his body, and his squash about
    /// his feet with the stretch across that goes with it.
    static func pose(_ body: PipBody, squash: Double) -> PipHomePose {
        var pose = PipHomePose.rest
        pose.body = body
        pose.stretchY = squash
        pose.stretchX = 1 + (1 - squash) * 0.5
        return pose
    }

    /// Where any part of him kinks in frames 1/120 s apart (`PipMotionChecks.kinks`), with the middle frame's time. A
    /// jump shows as a kink either side of it, however quick his smooth swings are (his arms pump 750°/s as he runs).
    static func kinks(_ frames: [(time: Double, pose: PipHomePose)]) -> [String] {
        guard frames.count > 2 else { return [] }
        return (1 ..< frames.count - 1).flatMap { index in
            PipMotionChecks.kinks(frames[index - 1].pose, frames[index].pose, frames[index + 1].pose)
                .map { "at \(frames[index].time): \($0)" }
        }
    }

    /// The parts of him that differ between two bodies 1/120 s apart by more than a hand-over from one to the other
    /// should leave: his head 1.5° (2.5° while he shakes it), his chest 1.5°, his ears, arms and tail 6°, his eyes 0.6
    /// of their reach.
    static func jumps(_ a: PipBody, _ b: PipBody, shaking: Bool = false) -> [String] {
        var parts: [String] = []
        if abs(b.head - a.head) > (shaking ? 2.5 : 1.5) * degree { parts.append("head") }
        if abs(b.chest - a.chest) > 1.5 * degree { parts.append("chest") }
        let limbs = [
            ("near ear", a.nearEar, b.nearEar), ("far ear", a.farEar, b.farEar), ("near arm", a.nearArm, b.nearArm),
            ("far arm", a.farArm, b.farArm), ("tail", a.tail, b.tail),
        ]
        for (name, from, to) in limbs where abs(to - from) > 6 * degree {
            parts.append(name)
        }
        if hypot(b.gaze.x - a.gaze.x, b.gaze.y - a.gaze.y) > 0.6 { parts.append("eyes") }
        return parts
    }
}
