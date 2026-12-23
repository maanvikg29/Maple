import Foundation

/// Pip's faces over an act's time (spec `2026-11-30-pip-alive-design.md` §2.3): each key changes his face from its
/// time on. Mouths and extras dissolve over 0.1 s; a change between open kinds of eyes happens inside a blink (closed
/// for 0.12 s, then the new eyes); into or out of closed eyes it dissolves. Keys must be at least 0.15 s apart, so each
/// change finishes before the next. Pure.
public struct PipFaceTrack: Sendable, Equatable {
    /// How long a face takes to dissolve into the next.
    public static let dissolve = 0.1

    public struct Key: Sendable, Equatable {
        public let time: Double
        public let face: PipFace
    }

    public let keys: [Key]

    /// The first key's face also shows before its time.
    public init(_ keys: [(time: Double, face: PipFace)]) {
        self.keys = keys.filter { $0.time.isFinite }.sorted { $0.time < $1.time }.map { Key(time: $0.time, face: $0.face) }
    }

    /// The times his face changes.
    public var changes: [Double] {
        zip(keys, keys.dropFirst()).filter { $0.face != $1.face }.map(\.1.time)
    }

    public func mix(at time: Double) -> PipFaceMix {
        guard let first = keys.first else { return .still(.asDrawn) }
        guard time.isFinite, let index = keys.lastIndex(where: { $0.time <= time }) else { return .still(first.face) }
        let key = keys[index]
        guard index > 0, keys[index - 1].face != key.face else { return .still(key.face) }
        let before = keys[index - 1].face
        let since = time - key.time
        let eyesChange = before.near != key.face.near || before.far != key.face.far
        if before.eyesOpen, key.face.eyesOpen, eyesChange {
            guard since < PipBlink.length else { return .still(key.face) }
            return PipFaceMix(from: before.blinking, to: key.face.blinking, amount: since / Self.dissolve)
        }
        guard since < Self.dissolve else { return .still(key.face) }
        return PipFaceMix(from: before, to: key.face, amount: since / Self.dissolve)
    }
}

/// Pip's regular blinks (spec §2.3): one in each 4.5 s stretch, 1.5 to 3 s into it, so they come 3 to 6 s apart, each
/// set by the time alone. A blink lasts 0.12 s, closes only open eyes, and never lands within 0.3 s of a face change.
/// Pure.
public enum PipBlink {
    public static let length = 0.12
    private static let stretch = 4.5
    private static let clear = 0.3

    /// Whether a regular blink has his eyes shut at `time`, unless a time in `changes` is too close to it.
    public static func isClosed(at time: Double, avoiding changes: [Double] = []) -> Bool {
        guard time.isFinite else { return false }
        let t = clock(time)
        let at = start(in: (t / stretch).rounded(.down))
        guard t >= at, t < at + length else { return false }
        return isClear(from: time - (t - at), of: changes)
    }

    /// When the blinks near `time` start: the one in its own stretch, and in the ones either side. For something that has
    /// to know of a blink before it comes; `time` is on a clock that hasn't wrapped.
    static func starts(around time: Double) -> [Double] {
        let index = (time / stretch).rounded(.down)
        return [index - 1, index, index + 1].map(start)
    }

    /// Whether the blink that starts at `start` is far enough from every face change in `changes` to happen.
    static func isClear(from start: Double, of changes: [Double]) -> Bool {
        !changes.contains { $0 > start - clear && $0 < start + length + clear }
    }

    private static func start(in index: Double) -> Double {
        index * stretch + 1.5 + 1.5 * (0.5 + 0.5 * sin(index * 12.9898))
    }

    /// `mix` with its eyes closed when a regular blink lands, if they're open and it isn't dissolving.
    public static func applied(to mix: PipFaceMix, at time: Double, avoiding changes: [Double] = []) -> PipFaceMix {
        guard mix.from == mix.to || mix.amount >= 1, mix.main.eyesOpen, isClosed(at: time, avoiding: changes) else { return mix }
        return .still(mix.main.blinking)
    }

    /// The time, wrapped every billion seconds (about 31 years) rather than held there, so he never stops blinking.
    private static func clock(_ time: Double) -> Double {
        abs(time).truncatingRemainder(dividingBy: 1e9)
    }
}
