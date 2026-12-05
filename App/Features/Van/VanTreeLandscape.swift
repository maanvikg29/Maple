import MapleCore
import SwiftUI

/// The land round the maple while a session runs, and after it (`Scripts/art/concept/session_scene.py`): the drawn
/// backdrop (sky, hills, a row of autumn trees, a meadow running off every edge), clouds drifting slowly across the sky,
/// and the concept's maple in front of them.
struct VanTreeLandscape: View {
    let canvas: VanCanvas
    let size: CGSize
    /// Seconds since the scene appeared: the clouds drift with it.
    let time: Double

    /// The clouds: where each starts across the canvas, its height, how fast it drifts, and its picture's size.
    private static let clouds: [(x: Double, y: Double, speed: Double, width: Double, height: Double)] = [
        (640, 420, 9, 340, 170), (980, 880, 6.5, 260, 140), (420, 1130, 5, 210, 120),
    ]

    var body: some View {
        let scale = canvas.scale(width: size.width, height: size.height)
        ZStack {
            picture("VanTreeBackdrop", scale: scale)
            Canvas { context, size in
                let span = canvas.width + 800
                for (index, cloud) in Self.clouds.enumerated() {
                    // Rightward, slowly, coming back in on the left once past the right edge.
                    let travelled = (cloud.x + 400 + cloud.speed * time).truncatingRemainder(dividingBy: span) - 400
                    let corner = canvas.point(x: travelled - cloud.width / 2, y: cloud.y - cloud.height / 2, width: size.width, height: size.height)
                    context.draw(
                        Image("VanTreeCloud\(index)"),
                        in: CGRect(x: corner.x, y: corner.y, width: cloud.width * scale, height: cloud.height * scale)
                    )
                }
            }
            picture("VanTreeMaple", scale: scale)
        }
        .frame(width: size.width, height: size.height)
    }

    private func picture(_ name: String, scale: Double) -> some View {
        Image(name)
            .resizable()
            .frame(width: canvas.width * scale, height: canvas.height * scale)
            .position(x: size.width / 2, y: size.height / 2)
    }
}

/// Pip up in the maple with his wicker basket, collecting leaves (`PipBasket`): the basket fills as the session goes
/// on, a leaf comes down into it every few seconds, he leans to meet it, and the basket dips as it lands. Drawn in his
/// square, at his place on the tree's canvas, with his idle life (`idle`: his breathing, blinks, tail and ears).
struct VanTreePipCollecting: View {
    /// How far through the session, 0 to 1.
    let fraction: Double
    let time: Double
    /// Reduce Motion, or the screen dimmed: no catching, just Pip and his basket.
    let still: Bool
    let idle: PipHomePose
    let scale: Double

    var body: some View {
        // His square's units to points.
        let unit = VanTreePip.width * scale / PipSquare.width
        let now = still ? PipBasket.Catch.still : PipBasket.catching(at: time)
        VanTreePipFigure(
            feet: .still, heap: PipBasket.heap(fraction: fraction), body: idle.body, unit: unit, dip: now.dip,
            falling: now.leaf.map { ($0, Int(time / PipBasket.period) % 3) }
        )
        .scaleEffect(x: idle.stretchX, y: idle.stretchY, anchor: VanTreePip.feet)
        .rotationEffect(.radians(now.lean), anchor: VanTreePip.feet)
    }
}

/// Pip's picture on the tree's canvas: his feet in the fork of the trunk (`PIP_FEET`, `PIP_SCALE` and `PIP_BOX` in
/// `Scripts/art/concept/build_concept_art.py`).
enum VanTreePip {
    static let width = 610 * 0.61
    static let height = 580 * 0.61
    static let centreX = 440 + (305 - 310) * 0.61
    static let centreY = 668 + (290 - 555) * 0.61
    /// The basket's middle in his square (`PAIL_MIDDLE`), which it turns about once it flies.
    static let pailMiddle = UnitPoint(x: 494.0 / 610, y: 476.0 / 580)
    /// His feet in his square, which he breathes up from.
    static let feet = UnitPoint(x: 310.0 / 610, y: 555.0 / 580)
}
