import MapleCore
import SwiftUI

/// One of Pip's layers drawn through his bend (`pipBend` in `PipBend.metal`; `PipBend` is a plain copy of its maths):
/// every layer gets the same bones of his body, his chest about his waist and his head about his neck, and a limb's
/// layer also turns about the limb's own root, fading in along it so the root stays put. So his body and head can never
/// come apart. Whatever `layer` draws bends with it: his face, drawn into the head layer, tilts and nods with his head.
///
/// The layer is a square of his close-up (`pip-from-van.jpg`) whose top-left is `corner` in the close-up's pixels,
/// drawn at `unit` points to a pixel. A layer that can bend out past its square's edge (the tail, in the maple's
/// square) is given `reach` pixels of room on every side, so it is never cut off; the room takes no space in a layout.
/// At rest the shader is off, and the layer is drawn exactly as it is.
struct VanPipBent<Layer: View>: View {
    private let bend: PipBend
    private let unit: Double
    private let corner: CGPoint
    private let reach: Double
    private let layer: Layer

    init(_ limb: PipLimb, body: PipBody, unit: Double, corner: CGPoint, reach: Double = 0, @ViewBuilder layer: () -> Layer) {
        bend = PipBend(body: body, limb: limb)
        self.unit = unit
        self.corner = corner
        self.reach = reach
        self.layer = layer()
    }

    var body: some View {
        let room = reach * unit
        // The farthest any point is drawn from where it comes from, in close-up pixels: the tail's tip, with his chest
        // leant 4° and the tail swung 10°, moves 104 (measured over his tail).
        let farthest = 110 * unit
        let shader = ShaderLibrary.pipBend(
            .float(unit), .float2(Double(corner.x) - reach, Double(corner.y) - reach),
            .float(bend.chest), .float(bend.head), .float(Double(bend.limb.rawValue)), .float(bend.limbAngle)
        )
        // At rest the effect is left out rather than disabled: a disabled distortion effect still draws the layer
        // offscreen first, which softens it whenever he is squashed or stretched.
        if bend.chest != 0 || bend.head != 0 || bend.limbAngle != 0 {
            layer
                .padding(room)
                .distortionEffect(shader, maxSampleOffset: CGSize(width: farthest, height: farthest))
                .padding(-room)
        } else {
            layer
        }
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
