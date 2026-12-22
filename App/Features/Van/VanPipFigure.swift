import MapleCore
import SwiftUI

/// Pip's square: the close-up of him cut to `PIP_BOX` in `Scripts/art/concept/build_concept_art.py`, 610 by 580 of the
/// close-up's pixels. His maple pieces and his basket are drawn in it; at home it is half the close-up's size.
enum PipSquare {
    static let width = PipMapleFigure.square.width
    static let height = PipMapleFigure.square.height
    /// Its top-left in the close-up (`PIP_BOX`'s corner).
    static let corner = CGPoint(x: 190, y: 135)
    /// The near foot's heel, which its toes tip up about (the close-up's (428, 693)).
    static let nearHeel = UnitPoint(x: 238.0 / 610, y: 558.0 / 580)
    /// Where his paw holds the basket's handle (`GRIP` in `session_scene.py`): it hangs and tips from here.
    static let grip = place(PipBasketHold.grip)
    /// The middle of the basket's bottom (`CX`, `BOTTOM`), in the square's units.
    static let basketFoot = (x: 494.0, y: 555.0)

    /// A point of his close-up in the square.
    static func place(_ point: PipBendPoint) -> UnitPoint {
        UnitPoint(x: (point.x - corner.x) / width, y: (point.y - corner.y) / height)
    }
}

/// His small wicker basket in his square, with leaves heaped in it: its back, the heap, a leaf on its way in (behind the
/// front rim), and its front (`VanTreeBasketBack`, `VanTreeBasketFront`, `HEAP` in the art script).
struct VanPipBasket: View {
    /// How many of the heap's leaves are in it.
    let heap: Int
    /// Points to one unit of his square.
    let unit: Double
    /// How far it dips as a leaf lands, in the square's units.
    var dip = 0.0
    /// A leaf on its way down into it, and which of the three leaves it is.
    var falling: (leaf: PipBasket.Leaf, which: Int)?

    private static let leaves = ["VanLeafOrange", "VanLeafYellow", "VanLeafRed"]
    /// The concept's three leaves' widths, in its pixels.
    private static let leafWidths = [132.0, 112.0, 90.0]
    /// The leaves heaped in the basket, in his square, in the order they come (`HEAP` in the art script, less
    /// `PIP_BOX`'s corner): x, y, turn in degrees, size, which leaf.
    private static let spots: [(x: Double, y: Double, turn: Double, size: Double, leaf: Int)] = [
        (460, 387, -24, 0.55, 0), (526, 385, 28, 0.55, 1), (494, 379, 6, 0.6, 2), (440, 371, -46, 0.58, 1),
        (548, 371, 50, 0.55, 0), (474, 359, -12, 0.64, 2), (516, 357, 22, 0.64, 0), (494, 343, 0, 0.7, 1),
    ]

    var body: some View {
        ZStack {
            Group {
                Image("VanTreeBasketBack").resizable()
                Canvas { context, _ in
                    for spot in Self.spots.prefix(max(0, heap)) {
                        draw(context, leaf: spot.leaf, x: spot.x, y: spot.y, turn: .degrees(spot.turn), size: spot.size)
                    }
                }
            }
            .offset(y: dip * unit)
            if let falling {
                Canvas { context, _ in
                    var drawing = context
                    drawing.opacity = falling.leaf.opacity
                    draw(drawing, leaf: falling.which, x: falling.leaf.x, y: falling.leaf.y, turn: .radians(falling.leaf.turn), size: 0.62)
                }
            }
            Image("VanTreeBasketFront").resizable().offset(y: dip * unit)
        }
        .frame(width: PipSquare.width * unit, height: PipSquare.height * unit)
    }

    private func draw(_ context: GraphicsContext, leaf: Int, x: Double, y: Double, turn: Angle, size: Double) {
        var drawing = context
        let image = drawing.resolve(Image(Self.leaves[leaf % Self.leaves.count]))
        let width = Self.leafWidths[leaf % Self.leafWidths.count] * size * unit
        let height = width * image.size.height / max(1, image.size.width)
        drawing.translateBy(x: x * unit, y: y * unit)
        drawing.rotate(by: turn)
        drawing.draw(image, in: CGRect(x: -width / 2, y: -height / 2, width: width, height: height))
    }
}

/// Pip at home, in his home layers (`VanHomePip…`): his close-up's square at half its size (`HOME_BOX` in the art
/// script), drawn at `unit` points to one of the close-up's pixels, and bent by his body (`VanPipBent`). Back to front:
/// his tail, his far ear, his basket if he carries it, his far foot, his body, his far arm (hanging at his side, or out
/// gripping by `handOut`), his near foot, his near arm, his head with his face drawn into it, and his near ear. His feet
/// step as they did (`PipFeet`), unbent. Pouring from his basket (`basketInFront`), it and the paw that holds it are in
/// front of all of him. Standing at rest, the layers lie exactly where the picture has him. Facing right, as drawn;
/// whoever places him mirrors, squashes and moves him.
struct VanHomePipFigure: View {
    let feet: PipFeet.Pair
    /// His small wicker basket in his paw: the leaves heaped in it, and how far it tips (radians) about his grip.
    let basket: (heap: Int, tip: Double)?
    /// The basket is in front of him, not behind his body: `PipScene.basketInFront`.
    let basketInFront: Bool
    /// How he bends, his face and where he looks.
    let pose: PipBody
    /// Points to one of the close-up's pixels (half a pixel of home's picture).
    let unit: Double
    /// How far his far paw is out gripping (1) rather than hanging at his side (0): `PipScene.handOut`.
    let handOut: Double

    init(feet: PipFeet.Pair, basket: (heap: Int, tip: Double)?, basketInFront: Bool = false, body: PipBody, unit: Double, handOut: Double) {
        self.feet = feet
        self.basket = basket
        self.basketInFront = basketInFront
        pose = body
        self.unit = unit
        self.handOut = handOut
    }

    /// The square his home layers were cut to: the whole close-up.
    static let side = 880.0
    /// His home layers' pixels to one of the close-up's: they were cut at half its size (440 × 440).
    private static let detail = 0.5
    /// The near foot's heel, which its toes tip up about.
    private static let nearHeel = UnitPoint(x: 428.0 / 880, y: 693.0 / 880)

    var body: some View {
        let bent = shown
        ZStack {
            layer("VanHomePipTail", .tail, PipLayerBoxes.tail, bent)
            layer("VanHomePipEarFar", .farEar, PipLayerBoxes.farEar, bent)
            if !basketInFront { carried(bent) }
            // The far foot lifts up behind his belly.
            picture("VanHomePipFootFar").offset(y: -feet.far.lift * unit)
            layer("VanHomePipBody", .none, PipLayerBoxes.body, bent)
            // His far paw: out gripping the ladle or the basket, or hanging at his side. The two arms cross-fade, the
            // hanging one going as the reaching one comes, so the paw comes out as he gets back to his spot.
            let arms = PipScene.farArms(handOut: handOut)
            if arms.resting > 0 { layer("VanHomePipArmFar", .farArmRest, PipLayerBoxes.farArmRest, bent).opacity(arms.resting) }
            if arms.reaching > 0, !basketInFront { farArmOut(bent).opacity(arms.reaching) }
            // The near foot tips its toes up about its heel.
            picture("VanHomePipFootNear").rotationEffect(.radians(-feet.near.tilt), anchor: Self.nearHeel)
            layer("VanHomePipArmNear", .nearArm, PipLayerBoxes.nearArm, bent)
            VanPipBent(.none, body: bent, unit: unit, corner: .zero, box: PipLayerBoxes.head, detail: Self.detail) {
                ZStack(alignment: .topLeading) {
                    picture("VanHomePipHead")
                    VanPipFace(prefix: "VanHomePipFace", mix: bent.face, gaze: bent.gaze, unit: unit, corner: .zero)
                }
            }
            layer("VanHomePipEarNear", .nearEar, PipLayerBoxes.nearEar, bent)
            if basketInFront {
                carried(bent)
                if arms.reaching > 0 { farArmOut(bent).opacity(arms.reaching) }
            }
        }
        .frame(width: Self.side * unit, height: Self.side * unit)
    }

    /// His basket from his paw, as he holds it in the maple: it hangs, tips forward from where he grips it, and goes where
    /// his paw goes.
    @ViewBuilder
    private func carried(_ bent: PipBody) -> some View {
        if let basket {
            let paw = VanPipPaw.shift(of: PipBasketHold.grip, bent)
            VanPipBasket(heap: basket.heap, unit: unit)
                .rotationEffect(.radians(basket.tip), anchor: PipSquare.grip)
                .offset(
                    x: (PipSquare.corner.x + PipSquare.width / 2 - Self.side / 2 + paw.width) * unit,
                    y: (PipSquare.corner.y + PipSquare.height / 2 - Self.side / 2 + paw.height) * unit
                )
        }
    }

    private func farArmOut(_ bent: PipBody) -> some View {
        layer("VanHomePipArmFarOut", .farArm, PipLayerBoxes.farArm, bent)
    }

    /// His body as it is drawn: inside his limits, and in DEBUG wearing `-MapleDemoPipFace`'s face.
    private var shown: PipBody {
        var bent = pose.clamped()
        #if DEBUG
        bent = VanPipDemo.holding(bent)
        #endif
        return bent
    }

    private func picture(_ name: String) -> some View {
        Image(name)
            .resizable()
            .frame(width: Self.side * unit, height: Self.side * unit)
    }

    private func layer(_ name: String, _ limb: PipLimb, _ box: PipLayerBox, _ bent: PipBody) -> some View {
        VanPipBent(limb, body: bent, unit: unit, corner: .zero, box: box, detail: Self.detail) {
            picture(name)
        }
    }
}

/// Pip in his square, in his maple layers (`VanTreePip…`, `PIP_BOX` in the art script), bent by his body
/// (`VanPipBent`), back to front as at home (`VanHomePipFigure`): his tail, his far ear, his basket if he has it, his
/// far foot, his body, his far arm, his near foot, his near arm, his head with his face drawn into it, and his near
/// ear. His feet step (`PipFeet`) and his basket fills, dips and takes a falling leaf, unbent. Facing right, as drawn;
/// whoever places him mirrors him.
struct VanTreePipFigure: View {
    let feet: PipFeet.Pair
    /// Leaves heaped in the basket in his paw; nil when his paw is empty.
    let heap: Int?
    /// How he bends, his face and where he looks.
    let pose: PipBody
    /// Points to one unit of his square (one of the close-up's pixels).
    let unit: Double
    let dip: Double
    let falling: (leaf: PipBasket.Leaf, which: Int)?
    /// How far his far paw is out gripping (1) rather than hanging at his side (0).
    let handOut: Double

    /// `handOut` left out: his paw is out while it holds the basket, and hangs at his side when it is empty.
    init(
        feet: PipFeet.Pair, heap: Int?, body: PipBody, unit: Double, dip: Double = 0,
        falling: (leaf: PipBasket.Leaf, which: Int)? = nil, handOut: Double? = nil
    ) {
        self.feet = feet
        self.heap = heap
        pose = body
        self.unit = unit
        self.dip = dip
        self.falling = falling
        self.handOut = handOut ?? (heap == nil ? 0 : 1)
    }

    var body: some View {
        let bent = shown
        ZStack {
            // His tail can swing out past the square's left edge: its box reaches past it.
            layer("VanTreePipTail", .tail, PipLayerBoxes.tail, bent)
            layer("VanTreePipEarFar", .farEar, PipLayerBoxes.farEar, bent)
            if let heap {
                // In his paw: it goes where his paw goes.
                let paw = VanPipPaw.shift(of: PipBasketHold.grip, bent)
                VanPipBasket(heap: heap, unit: unit, dip: dip, falling: falling)
                    .offset(x: paw.width * unit, y: paw.height * unit)
            }
            // The far foot is mostly under his belly: it lifts up behind him.
            picture("VanTreePipFootFar").offset(y: -feet.far.lift * unit)
            layer("VanTreePipBody", .none, PipLayerBoxes.body, bent)
            let arms = PipScene.farArms(handOut: handOut)
            if arms.resting > 0 { layer("VanTreePipArmFar", .farArmRest, PipLayerBoxes.farArmRest, bent).opacity(arms.resting) }
            if arms.reaching > 0 { layer("VanTreePipArmFarOut", .farArm, PipLayerBoxes.farArm, bent).opacity(arms.reaching) }
            // The near foot tips its toes up about its heel.
            picture("VanTreePipFootNear").rotationEffect(.radians(-feet.near.tilt), anchor: PipSquare.nearHeel)
            layer("VanTreePipArmNear", .nearArm, PipLayerBoxes.nearArm, bent)
            VanPipBent(.none, body: bent, unit: unit, corner: PipSquare.corner, box: PipLayerBoxes.head) {
                ZStack(alignment: .topLeading) {
                    picture("VanTreePipHead")
                    VanPipFace(
                        prefix: "VanTreePipFace", mix: bent.face, gaze: bent.gaze, unit: unit, corner: PipSquare.corner
                    )
                }
            }
            layer("VanTreePipEarNear", .nearEar, PipLayerBoxes.nearEar, bent)
        }
        .frame(width: PipSquare.width * unit, height: PipSquare.height * unit)
    }

    /// His body as it is drawn: inside his limits, and in DEBUG wearing `-MapleDemoPipFace`'s face.
    private var shown: PipBody {
        var bent = pose.clamped()
        #if DEBUG
        bent = VanPipDemo.holding(bent)
        #endif
        return bent
    }

    private func picture(_ name: String) -> some View {
        Image(name)
            .resizable()
            .frame(width: PipSquare.width * unit, height: PipSquare.height * unit)
    }

    private func layer(_ name: String, _ limb: PipLimb, _ box: PipLayerBox, _ bent: PipBody) -> some View {
        VanPipBent(limb, body: bent, unit: unit, corner: PipSquare.corner, box: box) {
            picture(name)
        }
    }
}
