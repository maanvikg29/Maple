import Testing
@testable import MapleCore

/// Whether anything on Pip jumps or steps from one frame to the next: the one measure for his acts, his way home, being
/// held and idling.
enum PipNoSnaps {
    /// His bending parts in degrees, where he looks, his stretch, and his far paw: how far it grips, how far he has let
    /// go of the ladle, and how far out it is (the cross-fade of its two drawings).
    static let names = [
        "head", "chest", "tail", "near arm", "far arm", "near ear", "far ear", "gaze x", "gaze y", "stretch x", "stretch y",
        "grip", "let go", "hand out",
    ]

    static func parts(_ scene: PipScene) -> [Double] {
        let body = scene.pose.body
        let degree = Double.pi / 180
        return [
            body.head / degree, body.chest / degree, body.tail / degree, body.nearArm / degree, body.farArm / degree,
            body.nearEar / degree, body.farEar / degree, body.gaze.x, body.gaze.y, scene.pose.stretchX, scene.pose.stretchY,
            scene.grip, scene.letGo, scene.handOut,
        ]
    }

    /// How far a part of the middle of three frames 1/120 s apart may be from halfway between the other two. 1.5° for
    /// the bending parts; 0.15 for where he looks, which is a tenth of the way across his eye; 0.02 for his stretch.
    /// His far paw's grip, letting go and cross-fade are dissolves: 0.042, so none is quicker than a face's (a 0.1 s
    /// fade, whose corners kink by 0.042), where going with his feet alone his paw came off the ladle in 3 frames.
    static func kinkLimit(_ name: String) -> Double {
        name.hasPrefix("gaze") ? 0.15 : name.hasPrefix("stretch") ? 0.02 : ["grip", "let go", "hand out"].contains(name) ? 0.042 : 1.5
    }

    /// No change of his head, chest, tail, arms or ears from one frame to the next may be more than this many degrees off
    /// the changes either side of it.
    static let stepLimit = 0.5

    /// The largest of each measured, by part, and when.
    struct Worst {
        var kinks: [String: (size: Double, time: Double)] = [:]
        var steps: [String: (size: Double, time: Double)] = [:]
    }

    /// Records an issue for each kink and step over its limit in `scene`, 120 frames a second from `start` to `end`, and
    /// again half a frame later: nothing may pass only by where the frames fall.
    @discardableResult
    static func check(
        _ what: String, from start: Double, through end: Double, sourceLocation: SourceLocation = #_sourceLocation,
        _ scene: (Double) -> PipScene
    ) -> Worst {
        var worst = Worst()
        let limits = names.map(kinkLimit)
        for shift in [0, 0.5 / 120] {
            let shown = stride(from: start + shift, through: end, by: 1.0 / 120).map { (time: $0, parts: parts(scene($0))) }
            guard shown.count > 3 else {
                Issue.record("\(what): too few frames to measure", sourceLocation: sourceLocation)
                return worst
            }
            for k in 1 ..< shown.count - 1 {
                for index in names.indices {
                    let kink = abs(shown[k].parts[index] - (shown[k - 1].parts[index] + shown[k + 1].parts[index]) / 2)
                    if kink > worst.kinks[names[index]]?.size ?? -1 { worst.kinks[names[index]] = (kink, shown[k].time) }
                    // Written so that a kink that isn't a number fails too.
                    if !(kink <= limits[index]) {
                        Issue.record("\(what) at \(shown[k].time): \(names[index]) kinks by \(kink)", sourceLocation: sourceLocation)
                    }
                }
            }
            for k in 2 ..< shown.count - 1 {
                for index in 0 ... 6 {
                    let change = { (j: Int) in shown[j].parts[index] - shown[j - 1].parts[index] }
                    let step = abs(change(k) - (change(k - 1) + change(k + 1)) / 2)
                    if step > worst.steps[names[index]]?.size ?? -1 { worst.steps[names[index]] = (step, shown[k].time) }
                    if !(step <= stepLimit) {
                        Issue.record("\(what) at \(shown[k].time): \(names[index]) steps by \(step)°", sourceLocation: sourceLocation)
                    }
                }
            }
        }
        return worst
    }
}
