import MapleCore
import SwiftUI

/// One of Pip's layers drawn through his bend (`pipBend` in `PipBend.metal`; `PipBend` is a plain copy of its maths):
/// every layer gets the same bones of his body, his chest about his waist and his head about his neck, and a limb's
/// layer also turns about the limb's own root, fading in along it so the root stays put. So his body and head can never
/// come apart. Whatever `layer` draws bends with it: his face, drawn into the head layer, tilts and nods with his head.
///
/// The layer is a square of his close-up (`pip-from-van.jpg`) whose top-left is `corner` in the close-up's pixels,
/// drawn at `unit` points to a pixel, and it takes exactly that square's space in a layout, bent or at rest. At rest
/// the shader is off, and the layer is drawn exactly as it is.
///
/// Bent, the shader runs only over `box`, the part of the close-up the layer can ever cover within his limits
/// (`PipLayerBoxes`), which may reach past the square's edge (the tail, in the maple's square): the layer is drawn
/// offscreen over that box alone, the shader samples that drawing, and the result is laid back where the box lies. So
/// that a bent layer stays as crisp as one at rest, which is drawn straight from its picture, the offscreen drawing
/// holds a little more than the picture's own detail: it is made larger by `supersampling`, bent, and shrunk back.
/// `detail` is the layer's picture's pixels to one of the close-up's: 1 for the maple's layers, ½ for home's.
struct VanPipBent<Layer: View>: View {
    private let bend: PipBend
    private let unit: Double
    private let corner: CGPoint
    private let box: PipLayerBox
    private let detail: Double
    private let layer: Layer
    @Environment(\.displayScale) private var displayScale

    init(
        _ limb: PipLimb, body: PipBody, unit: Double, corner: CGPoint, box: PipLayerBox, detail: Double = 1,
        @ViewBuilder layer: () -> Layer
    ) {
        bend = PipBend(body: body, limb: limb)
        self.unit = unit
        self.corner = corner
        self.box = box
        self.detail = detail
        self.layer = layer()
    }

    /// The offscreen drawing's pixels to the picture's. The shader samples it between pixels, which softens it a
    /// little; at the picture's own detail a bent tail kept 94% of its edges' contrast, at 1.5 times it 96%, at 2
    /// times 99% (home, iPhone 17).
    static var oversampling: Double { 1.5 }

    /// The most a layer's offscreen drawing is made larger, so a tiny layout can't ask for a huge one.
    static var mostSupersampling: Double { 3 }

    /// How much larger the offscreen drawing is than the layer on the screen: `oversampling` times the picture's
    /// pixels to the screen's pixels it covers, never below 1 and at most `mostSupersampling`.
    static func supersampling(unit: Double, detail: Double, displayScale: Double) -> Double {
        let onScreen = unit * displayScale
        guard onScreen > 0, detail > 0, onScreen.isFinite, detail.isFinite else { return 1 }
        return min(mostSupersampling, max(1, oversampling * detail / onScreen))
    }

    var body: some View {
        // At rest the effect is left out rather than disabled: a disabled distortion effect still draws the layer
        // offscreen first, which softens it whenever he is squashed or stretched. Neither copy cross-fades into the
        // other when a bend leaves or comes back to rest.
        if bend.chest != 0 || bend.head != 0 || bend.limbAngle != 0 {
            bent.transition(.identity)
        } else {
            layer.transition(.identity)
        }
    }

    private var bent: some View {
        let k = Self.supersampling(unit: unit, detail: detail, displayScale: displayScale)
        // The offscreen drawing's points to a close-up pixel, and its pixels to one. The box is grown onto the grid
        // the whole square's drawing had, so every offscreen pixel lies where it did then.
        let scale = unit * k
        let crop = box.snapped(from: PipBendPoint(corner.x, corner.y), grid: scale * displayScale)
        // The farthest any point is drawn from where it comes from, in close-up pixels: the tail's tip, with his chest
        // leant 4° and the tail swung 10°, moves 104 (measured over his tail).
        let farthest = 110 * scale
        let shader = ShaderLibrary.pipBend(
            .float(scale), .float2(crop.x0, crop.y0),
            .float(bend.chest), .float(bend.head), .float(Double(bend.limb.rawValue)), .float(bend.limbAngle)
        )
        // The layer itself, hidden, takes its space; the bent box is drawn over it from where the box lies.
        return layer.hidden().overlay(alignment: .topLeading) {
            VanPipResized(by: 1 / k) {
                Color.clear
                    .frame(width: crop.width * scale, height: crop.height * scale)
                    .overlay(alignment: .topLeading) {
                        VanPipResized(by: k) {
                            layer.scaleEffect(k, anchor: .topLeading)
                        }
                        .offset(x: (corner.x - crop.x0) * scale, y: (corner.y - crop.y0) * scale)
                    }
                    .clipped()
                    .distortionEffect(shader, maxSampleOffset: CGSize(width: farthest, height: farthest))
                    // Moved to where the box lies while still larger, by a whole number of its pixels: moved after
                    // it is shrunk back, by a fraction of a screen pixel, it lands on the screen's pixels differently.
                    .offset(x: (crop.x0 - corner.x) * scale, y: (crop.y0 - corner.y) * scale)
                    .scaleEffect(1 / k, anchor: .topLeading)
            }
        }
    }
}

/// Lays its one view out at its own size, from the top-left, and takes `factor` times that space: with a
/// `scaleEffect` of the same factor from the top-left, the view is drawn larger or smaller and fills it exactly.
private struct VanPipResized: Layout {
    let factor: Double

    init(by factor: Double) {
        self.factor = factor
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard let view = subviews.first else { return .zero }
        let inner = ProposedViewSize(width: proposal.width.map { $0 / factor }, height: proposal.height.map { $0 / factor })
        let size = view.sizeThatFits(inner)
        return CGSize(width: size.width * factor, height: size.height * factor)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        subviews.first?.place(
            at: bounds.origin, anchor: .topLeading,
            proposal: ProposedViewSize(width: bounds.width / factor, height: bounds.height / factor)
        )
    }
}

/// What he holds in his reaching paw (his basket, the ladle) goes where the paw goes as he bends.
enum VanPipPaw {
    /// Where his paw grips the basket's handle, in his close-up (`GRIP` in `session_scene.py`).
    static let grip = PipBendPoint(636, 430)

    /// How far `point`, in his reaching paw, has moved from where the picture has it, in close-up pixels.
    static func shift(of point: PipBendPoint, _ body: PipBody) -> CGSize {
        let moved = PipBend(body: body, limb: .farArm).forward(point)
        return CGSize(width: moved.x - point.x, height: moved.y - point.y)
    }
}
