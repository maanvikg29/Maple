import Foundation
@testable import MapleCore

/// What the motion tests look for in single frames: every number a number, no part kinking from one frame to the next
/// (the measure and limits are `PipNoSnaps`'s, which checks a whole stretch at once), and his face changing only by
/// dissolving or inside a blink.
enum PipMotionChecks {
    /// His bending parts in degrees, where he looks, and his stretch, by name: `PipNoSnaps`'s parts, but for his far
    /// paw's, which take more than his pose.
    static func parts(_ pose: PipHomePose) -> [(name: String, value: Double)] {
        zip(PipNoSnaps.names, PipNoSnaps.parts(PipScene(pose: pose)))
            .filter { !["grip", "let go", "hand out"].contains($0.0) }
            .map { (name: $0.0, value: $0.1) }
    }

    /// How far a part of the middle of three frames 1/120 s apart may be from halfway between the other two.
    static func kinkLimit(_ name: String) -> Double {
        PipNoSnaps.kinkLimit(name)
    }

    /// The parts of `b` that kink between `a` and `c`, three frames 1/120 s apart, and by how much.
    static func kinks(_ a: PipHomePose, _ b: PipHomePose, _ c: PipHomePose) -> [String] {
        let (pa, pb, pc) = (parts(a), parts(b), parts(c))
        return pb.indices.compactMap { index in
            let kink = abs(pb[index].value - (pa[index].value + pc[index].value) / 2)
            // Written so that a kink that isn't a number counts too.
            return kink <= kinkLimit(pb[index].name) ? nil : "\(pb[index].name) by \(kink)"
        }
    }

    /// Every number about him is a number.
    static func isFinite(_ pose: PipHomePose) -> Bool {
        parts(pose).allSatisfy { $0.value.isFinite } && [pose.x, pose.y, pose.lift, pose.size, pose.shadow].allSatisfy(\.isFinite)
    }

    /// The faces a mix draws, and how much of each shows.
    static func drawn(_ mix: PipFaceMix) -> [PipFace: Double] {
        if mix.from == mix.to || mix.amount >= 1 { return [mix.to: 1] }
        if mix.amount <= 0 { return [mix.from: 1] }
        return [mix.from: 1 - mix.amount, mix.to: mix.amount]
    }

    /// How much of the drawing changes from one mix to the next: 0 none, 2 all of it. A 0.1 s dissolve moves about 0.08
    /// between frames 1/240 s apart.
    static func faceStep(_ a: PipFaceMix, _ b: PipFaceMix) -> Double {
        let (x, y) = (drawn(a), drawn(b))
        return Set(x.keys).union(y.keys).reduce(0) { $0 + abs((x[$1] ?? 0) - (y[$1] ?? 0)) }
    }

    /// From `a` to `b` his open eyes shut: a blink starts, or the blink a change of open eyes happens inside, which may
    /// already be dissolving into the next face with its eyes shut too.
    static func closes(_ a: PipFaceMix, _ b: PipFaceMix) -> Bool {
        let (x, y) = (drawn(a), drawn(b))
        guard x.count == 1, let from = x.keys.first, from.eyesOpen, y[from.blinking] != nil else { return false }
        return y.keys.allSatisfy { $0.near == .soft && $0.far == .soft }
    }

    /// From `a` to `b` his shut eyes open on the face they were shut over: a blink ends.
    static func opens(_ a: PipFaceMix, _ b: PipFaceMix) -> Bool {
        let (x, y) = (drawn(a), drawn(b))
        guard y.count == 1, let to = y.keys.first, to.eyesOpen, x[to.blinking] != nil else { return false }
        return x.keys.allSatisfy { $0.near == .soft && $0.far == .soft }
    }
}
