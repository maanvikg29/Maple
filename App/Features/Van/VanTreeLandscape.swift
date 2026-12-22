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

/// Pip up in the maple with his wicker basket, collecting leaves (`PipBasket`). The basket fills as the session goes
/// on, and a leaf comes down into it every few seconds. His eyes and head follow the leaf down, he smiles as it lands,
/// and the basket dips. Between catches he looks about, breathes and blinks (`PipBasket.body`). Dimmed or with Reduce
/// Motion he is still, as drawn: changing `still` inside an animation eases him there and back. Drawn in his square, at
/// his place on the tree's canvas.
struct VanTreePipCollecting: View, Animatable {
    /// How far through the session, 0 to 1.
    let fraction: Double
    /// Seconds on the catches' clock.
    let time: Double
    let scale: Double
    /// 1 when he is still, 0 when he moves: no catching, just Pip and his basket.
    private var stillness: Double

    init(fraction: Double, time: Double, still: Bool, scale: Double) {
        self.fraction = fraction
        self.time = time
        self.scale = scale
        stillness = still ? 1 : 0
    }

    nonisolated var animatableData: Double {
        get { stillness }
        set { stillness = newValue }
    }

    var body: some View {
        // His square's units to points.
        let unit = VanTreePip.width * scale / PipSquare.width
        let now = stillness >= 1 ? PipBasket.Catch.still : PipBasket.catching(at: time)
        let breath = PipBasket.breath(at: time, stillness: stillness)
        VanTreePipFigure(
            feet: .still, heap: PipBasket.heap(fraction: fraction), body: PipBasket.body(at: time, stillness: stillness), unit: unit,
            dip: now.dip * (1 - stillness), falling: now.leaf.map { ($0, Int(time / PipBasket.period) % 3) }
        )
        .scaleEffect(x: 1 - (breath - 1) / 2, y: breath, anchor: VanTreePip.feet)
    }
}

/// Pip's picture on the tree's canvas: his feet in the fork of the trunk (`PIP_FEET`, `PIP_SCALE` and `PIP_BOX` in
/// `Scripts/art/concept/build_concept_art.py`), by the numbers his moves are worked out with (`PipMapleFigure`).
enum VanTreePip {
    static let width = PipSquare.width * PipMapleFigure.scale
    static let height = PipSquare.height * PipMapleFigure.scale
    static let centreX = TreePipPose.atFork.x + (PipMapleFigure.middle.x - PipMapleFigure.feet.x) * PipMapleFigure.scale
    static let centreY = TreePipPose.atFork.y + (PipMapleFigure.middle.y - PipMapleFigure.feet.y) * PipMapleFigure.scale
    /// The basket's middle in his square (`PAIL_MIDDLE`), which it turns about once it flies.
    static let pailMiddle = UnitPoint(x: 494.0 / 610, y: 476.0 / 580)
    /// His feet in his square, which he breathes up from.
    static let feet = PipSquare.place(PipMapleFigure.feet)
}
