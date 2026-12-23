import Foundation

/// Pip's face at home under Reduce Motion, when nothing else of him moves (spec `2026-11-30-pip-alive-design.md` §2.9):
/// he smiles for 1.5 s when he is tapped, is sleepy in the evening, and is otherwise as drawn. Each change is a soft fade.
/// A change waits for the one before it to finish, or, going back to the face that one came from, turns it round where
/// it is: his face never jumps. Pure.
struct PipStillFace: Sendable, Equatable {
    /// How long a change takes to fade in.
    static let fade = 0.25
    /// How long he smiles after a tap.
    static let smile = 1.5

    private struct Change: Sendable, Equatable {
        var at: Double
        var face: PipFace
    }

    /// The face he starts with, and the changes that can still show, oldest first: the smile's end is known ahead.
    private var changes: [Change]
    private var evening: Bool
    /// When his smile ends, once he has been tapped.
    private var smileEnds = -Double.infinity
    /// When he was last tapped, or the evening last came or went. Asked about a moment well before it (`PipStage.memory`),
    /// the clock has gone back, and he is as the time of day has him.
    private var newest = -Double.infinity

    init(evening: Bool = false) {
        self.evening = evening
        changes = [Change(at: -.infinity, face: Self.resting(evening: evening))]
    }

    private static func resting(evening: Bool) -> PipFace {
        evening ? .sleepy : .asDrawn
    }

    mutating func tapped(at now: Double) {
        begin(at: now)
        smileEnds = now + Self.smile
        turn(to: .happy, at: now)
        changes.append(Change(at: smileEnds, face: Self.resting(evening: evening)))
    }

    mutating func setEvening(_ on: Bool, at now: Double) {
        begin(at: now)
        evening = on
        let face = Self.resting(evening: on)
        // Smiling, he goes to it as the smile ends.
        if now < smileEnds {
            changes.append(Change(at: smileEnds, face: face))
        } else {
            turn(to: face, at: now)
        }
    }

    func mix(at time: Double) -> PipFaceMix {
        guard time.isFinite, !wentBack(to: time) else { return .still(Self.resting(evening: evening)) }
        let index = changes.lastIndex { $0.at <= time } ?? 0
        let change = changes[index]
        guard index > 0, time - change.at < Self.fade else { return .still(change.face) }
        return PipFaceMix(from: changes[index - 1].face, to: change.face, amount: (time - change.at) / Self.fade)
    }

    /// The fade under way at `now`, or else the next one to come; nil when his face stays as it is.
    func nextFade(after now: Double) -> Range<Double>? {
        guard now.isFinite, !wentBack(to: now) else { return nil }
        return changes.first { $0.at.isFinite && $0.at + Self.fade > now }.map { $0.at ..< $0.at + Self.fade }
    }

    /// If the clock has gone back, forgets what is now ahead of it, or he would smile when it came round again.
    mutating func keepUp(with now: Double) {
        if wentBack(to: now) { self = PipStillFace(evening: evening) }
    }

    private func wentBack(to now: Double) -> Bool {
        now < newest - PipStage.memory
    }

    /// Before a change at `now`: what was still to come is let go, for the change to put its own in its place, and so is
    /// what can't show any more.
    private mutating func begin(at now: Double) {
        keepUp(with: now)
        newest = now
        while changes.count > 1, changes[changes.count - 1].at > now { changes.removeLast() }
        while changes.count > 1, changes[1].at + Self.fade <= now { changes.removeFirst() }
    }

    private mutating func turn(to face: PipFace, at now: Double) {
        let last = changes[changes.count - 1]
        guard last.face != face else { return }
        let left = last.at + Self.fade - now
        guard left > 0, changes.count > 1 else {
            changes.append(Change(at: now, face: face))
            return
        }
        if changes[changes.count - 2].face == face {
            // Back the way it came, from as far as it got.
            changes = [Change(at: -.infinity, face: last.face), Change(at: now - left, face: face)]
        } else {
            changes.append(Change(at: last.at + Self.fade, face: face))
        }
    }
}
