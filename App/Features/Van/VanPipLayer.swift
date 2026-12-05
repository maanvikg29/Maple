import MapleCore
import SwiftUI

/// Pip on home's picture, one frame of him (`PipScene`).
///
/// The picture has him painted in. So that he can move, a patch of the van that was behind him lies over his place,
/// and he is drawn on that in his own pixels: his body, and his tail, one ear and his two feet cut apart from it so they
/// can swing and step. Standing as `PipScene.rest` has him, the pieces lie exactly where the picture had them. The
/// ladle hangs on its knob unless he has it. His small wicker basket waits on the bench, or hangs from his paw. Hearts,
/// notes, z's and the rake are drawn; the leaves are the picture's own.
struct VanPipLayer: View {
    let scene: PipScene
    let canvas: VanCanvas
    let size: CGSize
    /// How far through a running session; while one runs he is up in the maple's fork with his basket, filling it, and
    /// only his breathing and blinks come from `scene`.
    var inMaple: Double?
    /// Away from home in a film (`VanFilm`): his spot is empty, and his basket waits on the bench or is with him.
    var away = false
    var basketOnBench = true

    /// The square all of his pieces were cut to, in the picture's pixels (`HOME_BOX` in the art script).
    private static let box = (x: 940.0, y: 1310.0, side: 440.0)
    /// His close-up's square (`PipSquare`) in that box: at home it is half the close-up's size.
    private static let square = (x: 95.0, y: 67.5, unit: 0.5)
    /// The near foot's heel, in the picture's pixels.
    private static let nearHeel = (x: 1154.0, y: 1656.5)
    private static let leaves = ["VanLeafOrange", "VanLeafYellow", "VanLeafRed"]
    private static let leafWidths = [132.0, 112.0, 90.0]

    var body: some View {
        if let inMaple {
            up(inMaple)
        } else if away {
            empty
        } else {
            home
        }
    }

    /// He's off with the film: the van behind his spot, the ladle on its knob, and the basket if he left it.
    private var empty: some View {
        ZStack {
            sprite("VanHomeBehindPip", width: 320, height: 330, x: 1180, y: 1535)
            piece("VanHomeLadle").position(at(boxMiddle.x, boxMiddle.y))
            if basketOnBench { benchBasket }
        }
        .frame(width: size.width, height: size.height)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    /// In the fork of the maple, where the session's picture has him, at his size at home.
    private func up(_ fraction: Double) -> some View {
        let unit = Self.square.unit
        // His feet on the fork, as `VanTreePip` places them in the session's picture (whose pixels are home's).
        let feet = (x: HomeGround.trunkLine[0].x, y: HomeGround.trunkLine[0].y)
        let middle = (
            x: feet.x + (PipSquare.width / 2 - VanTreePip.feet.x * PipSquare.width) * unit,
            y: feet.y + (PipSquare.height / 2 - VanTreePip.feet.y * PipSquare.height) * unit
        )
        return ZStack {
            sprite("VanHomeBehindPip", width: 320, height: 330, x: 1180, y: 1535)
            piece("VanHomeLadle").position(at(boxMiddle.x, boxMiddle.y))
            VanTreePipFigure(
                feet: .still, heap: PipBasket.heap(fraction: fraction), blinking: scene.pose.body.face.main.eyesClosed, unit: length(unit)
            )
            .scaleEffect(x: scene.pose.stretchX, y: scene.pose.stretchY, anchor: VanTreePip.feet)
            .position(at(middle.x, middle.y))
        }
        .frame(width: size.width, height: size.height)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private var home: some View {
        let pose = scene.pose
        // The basket on the bench is in front of him unless he is out on the grass before it.
        let benchBasketInFront = scene.basket == .bench && pose.y - pose.lift < PipHome.benchBasketY
        return ZStack {
            // What was behind him.
            sprite("VanHomeBehindPip", width: 320, height: 330, x: 1180, y: 1535)
            props(inFront: false)
            if scene.basket == .bench, !benchBasketInFront { benchBasket }
            // His shadow stays on the ground, smaller the higher he is.
            let spread = pose.size * max(0.4, 1 - pose.lift / 500)
            Ellipse()
                .fill(VanPalette.outline.opacity(0.15 * pose.shadow))
                .frame(width: length(140 * spread), height: length(50 * spread))
                .position(at(pose.x + 5 * pose.size, pose.y - 8 * pose.size))
            if scene.ladleTurn == nil {
                piece("VanHomeLadle").position(at(boxMiddle.x, boxMiddle.y))
            }
            pip(pose)
            if benchBasketInFront { benchBasket }
            if let turn = scene.ladleTurn {
                // In his paw: it turns about where he holds the handle.
                piece("VanHomeLadle")
                    .rotationEffect(.radians(turn), anchor: unit(PipHome.standX + PipHome.pawX, PipHome.standY + PipHome.pawY))
                    .position(at(boxMiddle.x + pose.x - PipHome.standX, boxMiddle.y + pose.y - PipHome.standY - pose.lift))
            }
            if scene.inBasket {
                sprite("VanHomeBasketFront", width: 210, height: 208, x: 317, y: 1772)
            }
            props(inFront: true)
        }
        .frame(width: size.width, height: size.height)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func pip(_ pose: PipHomePose) -> some View {
        let facing = pose.facesLeft ? -1.0 : 1.0
        // What he turns about: his middle, wherever his size and facing have put it.
        let middle = unit(
            PipHome.standX + PipHome.middleX * pose.size * facing, PipHome.standY + PipHome.middleY * pose.size * pose.stretchY
        )
        return ZStack {
            piece("VanHomePipTail").rotationEffect(.radians(pose.body.tail), anchor: unit(1097, 1604))
            piece("VanHomePipEar").rotationEffect(.radians(pose.body.farEar), anchor: unit(1205.4, 1419))
            if case let .carried(heap, tip) = scene.basket {
                // From his paw, as he holds it in the maple: it hangs, and tips forward from where he grips it.
                VanPipBasket(heap: heap, unit: length(Self.square.unit))
                    .rotationEffect(.radians(tip), anchor: PipSquare.grip)
                    .offset(
                        x: length(Self.square.x + PipSquare.width * Self.square.unit / 2 - Self.box.side / 2),
                        y: length(Self.square.y + PipSquare.height * Self.square.unit / 2 - Self.box.side / 2)
                    )
            }
            // The far foot lifts up behind his belly (its lift is in his close-up's pixels, twice home's).
            piece("VanHomePipFootFar").offset(y: -length(pose.feet.far.lift * Self.square.unit))
            // His far paw: out gripping the ladle or the basket, or hanging at his side (`PipScene.handOut`). The
            // reaching piece fades in over the resting one, so the paw comes out as he gets back to his spot.
            let out = scene.handOut
            if out < 1 { piece("VanHomePipRest") }
            if out > 0 { piece("VanHomePip").opacity(out) }
            // The near foot tips its toes up about its heel.
            piece("VanHomePipFootNear")
                .rotationEffect(.radians(-pose.feet.near.tilt), anchor: unit(Self.nearHeel.x, Self.nearHeel.y))
            if pose.body.face.main.eyesClosed { piece("VanHomePipLids") }
        }
        .scaleEffect(
            x: pose.size * pose.stretchX * facing, y: pose.size * pose.stretchY, anchor: unit(PipHome.standX, PipHome.standY)
        )
        .rotationEffect(.radians(pose.turn), anchor: middle)
        .position(at(boxMiddle.x + pose.x - PipHome.standX, boxMiddle.y + pose.y - PipHome.standY - pose.lift))
    }

    private func props(inFront: Bool) -> some View {
        ForEach(Array(scene.props.enumerated()), id: \.offset) { _, prop in
            if prop.inFront == inFront { view(of: prop) }
        }
    }

    @ViewBuilder
    private func view(of prop: PipProp) -> some View {
        switch prop.kind {
        case .heart: held("VanPipHeart", width: 48, height: 44, prop)
        case .note: held("VanPipNote", width: 40, height: 52, prop)
        case .zed: held("VanPipZed", width: 36, height: 36, prop)
        case let .leaf(colour):
            let index = min(2, max(0, colour))
            Image(Self.leaves[index])
                .resizable()
                .scaledToFit()
                .frame(width: length(Self.leafWidths[index] * prop.size))
                .rotationEffect(.radians(prop.turn))
                .opacity(prop.opacity)
                .position(at(prop.x, prop.y))
        case .rake:
            // Held near the top of its handle: it swings about his paw.
            let grip = 45.0 / 300
            Image("VanPipRake")
                .resizable()
                .frame(width: length(120 * prop.size), height: length(300 * prop.size))
                .rotationEffect(.radians(prop.turn), anchor: UnitPoint(x: 0.5, y: grip))
                .opacity(prop.opacity)
                .position(at(prop.x, prop.y + 300 * prop.size * (0.5 - grip)))
        }
    }

    private func held(_ name: String, width: Double, height: Double, _ prop: PipProp) -> some View {
        Image(name)
            .resizable()
            .frame(width: length(width * prop.size), height: length(height * prop.size))
            .rotationEffect(.radians(prop.turn))
            .opacity(prop.opacity)
            .position(at(prop.x, prop.y))
    }

    /// His basket waiting on the bench: empty, the middle of its bottom on `PipHome.benchBasket…`.
    private var benchBasket: some View {
        let unit = Self.square.unit
        let middle = (
            x: PipHome.benchBasketX + (PipSquare.width / 2 - PipSquare.basketFoot.x) * unit,
            y: PipHome.benchBasketY + (PipSquare.height / 2 - PipSquare.basketFoot.y) * unit
        )
        return VanPipBasket(heap: 0, unit: length(unit))
            .position(at(middle.x, middle.y))
    }

    // MARK: The picture's pixels

    private var boxMiddle: (x: Double, y: Double) {
        (Self.box.x + Self.box.side / 2, Self.box.y + Self.box.side / 2)
    }

    private func length(_ pixels: Double) -> CGFloat {
        pixels * canvas.scale(width: size.width, height: size.height)
    }

    private func at(_ x: Double, _ y: Double) -> CGPoint {
        canvas.point(x, y, in: size)
    }

    /// A place in the picture as a place in his pieces' square.
    private func unit(_ x: Double, _ y: Double) -> UnitPoint {
        UnitPoint(x: (x - Self.box.x) / Self.box.side, y: (y - Self.box.y) / Self.box.side)
    }

    /// One of his pieces, the size of their square.
    private func piece(_ name: String) -> some View {
        Image(name)
            .resizable()
            .frame(width: length(Self.box.side), height: length(Self.box.side))
    }

    private func sprite(_ name: String, width: Double, height: Double, x: Double, y: Double) -> some View {
        Image(name)
            .resizable()
            .frame(width: length(width), height: length(height))
            .position(at(x, y))
    }
}
