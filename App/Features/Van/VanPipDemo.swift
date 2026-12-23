#if DEBUG
import Foundation
import MapleCore

/// DEBUG launch arguments for drawing Pip (`docs/debug-launch-arguments.md`).
enum VanPipDemo {
    /// `-MapleDemoPipFace <face>`: the face he wears wherever he is drawn, at home, in the maple, in the films and in the
    /// evening; nil without it, or for a name `PipFace.byName` doesn't have.
    static let face: PipFace? = UserDefaults.standard.string(forKey: "MapleDemoPipFace").flatMap { PipFace.byName[$0] }

    /// `body` wearing `-MapleDemoPipFace`'s face, held still; `body` as it is without one.
    static func holding(_ body: PipBody) -> PipBody {
        guard let face else { return body }
        var held = body
        held.face = .still(face)
        return held
    }

    /// `-MapleDemoPipPose <n>`: the limit pose the bench shows; nil for `limits`, which steps through them all.
    static var pose: Int? {
        UserDefaults.standard.string(forKey: "MapleDemoPipPose").flatMap { Int($0) }
    }
}
#endif
