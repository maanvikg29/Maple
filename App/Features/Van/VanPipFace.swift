import MapleCore
import SwiftUI

/// Pip's face (spec §2.3 and §3.4): the face overlays the art script built for one `PipFaceMix`, over his own eyes and
/// mouth, with his eyes moved to where he looks. It is drawn into his head layer before the bend, so it tilts, nods and
/// turns with his head and never slides off.
///
/// Every overlay is cropped to the face window, x 430–630 and y 236–390 of his close-up (`pip-from-van.jpg`); this view
/// is that window, `unit` points to a close-up pixel, offset from the top-left of a layer whose own top-left is `corner`
/// in the close-up. Put it in a `ZStack(alignment: .topLeading)` over the head layer's picture.
///
/// One face's overlays, back to front: each eye's cover, then each eye (his own eye moved, a lid, or a drawn shape),
/// the mouth's cover and shape, a tongue, brows, blush and a sweat drop. An open eye looking straight ahead needs
/// nothing; everything that moves with his gaze is masked to its eye's pale patch. Mid-change, the covers both faces
/// need lie under both, whole, and the rest of each face dissolves into the other's.
struct VanPipFace: View {
    /// "VanHomePipFace" at home, "VanTreePipFace" in the maple and the films.
    let prefix: String
    let mix: PipFaceMix
    let gaze: PipGaze
    let unit: Double
    let corner: CGPoint

    /// The face window in his close-up: every overlay is this crop.
    static let window = CGRect(x: 430, y: 236, width: 200, height: 154)

    /// One overlay: its name after the prefix (such as "CoverNear"), how far it moves with his gaze in close-up pixels,
    /// and the patch it is masked to when it moves.
    private struct Overlay: Hashable {
        let name: String
        var dx = 0.0
        var dy = 0.0
        var patch: String?

        var isCover: Bool { name.hasPrefix("Cover") }
    }

    var body: some View {
        let amount = mix.amount.isFinite ? min(1, max(0, mix.amount)) : 1
        let from = overlays(mix.from)
        let to = overlays(mix.to)
        ZStack {
            if mix.from == mix.to || amount >= 1 {
                stack(to)
            } else if amount <= 0 {
                stack(from)
            } else {
                let shared = from.filter { $0.isCover && to.contains($0) }
                stack(shared)
                stack(from.filter { !shared.contains($0) })
                    .compositingGroup()
                    .opacity(1 - amount)
                stack(to.filter { !shared.contains($0) })
                    .compositingGroup()
                    .opacity(amount)
            }
        }
        .frame(width: Self.window.width * unit, height: Self.window.height * unit)
        .offset(x: (Self.window.minX - corner.x) * unit, y: (Self.window.minY - corner.y) * unit)
    }

    private func stack(_ overlays: [Overlay]) -> some View {
        ZStack {
            ForEach(overlays, id: \.name) { overlay in
                picture(overlay)
            }
        }
    }

    @ViewBuilder
    private func picture(_ overlay: Overlay) -> some View {
        let image = Image(prefix + overlay.name).resizable()
        if let patch = overlay.patch {
            image
                .offset(x: overlay.dx * unit, y: overlay.dy * unit)
                .mask { Image(prefix + patch).resizable() }
        } else {
            image
        }
    }

    /// `face`'s overlays, back to front (plan "How a face overlay stack is drawn").
    private func overlays(_ face: PipFace) -> [Overlay] {
        let near = Self.eye(face.near, side: "Near", offset: gaze.nearOffset)
        let far = Self.eye(face.far, side: "Far", offset: gaze.farOffset)
        var all = [near.cover, far.cover].compactMap { $0 } + near.over + far.over
        switch face.mouth {
        case .own: break
        case .smile: all += [Overlay(name: "CoverMouth"), Overlay(name: "Smile")]
        case .oh: all += [Overlay(name: "CoverMouth"), Overlay(name: "Oh")]
        case .wobble: all += [Overlay(name: "CoverMouth"), Overlay(name: "Wobble")]
        case .tongueOut: all.append(Overlay(name: "TongueOut"))
        case .tongueSide: all.append(Overlay(name: "TongueSide"))
        }
        switch face.brows {
        case .focused: all.append(Overlay(name: "BrowsFocused"))
        case .worried: all.append(Overlay(name: "BrowsWorried"))
        case nil: break
        }
        if face.blush { all.append(Overlay(name: "Blush")) }
        if face.sweat { all.append(Overlay(name: "Sweat")) }
        return all
    }

    /// One eye's cover, if it needs one, and what goes over it, moved by where he looks and masked to its patch.
    private static func eye(_ eye: PipFace.Eye, side: String, offset: (x: Double, y: Double)) -> (cover: Overlay?, over: [Overlay]) {
        let cover = Overlay(name: "Cover" + side)
        func moved(_ name: String) -> Overlay {
            Overlay(name: name + side, dx: offset.x, dy: offset.y, patch: "Patch" + side)
        }
        switch eye {
        case .open:
            // Looking straight ahead, his own eye is already there.
            return abs(offset.x) < 0.01 && abs(offset.y) < 0.01 ? (nil, []) : (cover, [moved("Eye")])
        case .half: return (cover, [moved("Eye"), moved("Lid")])
        case .wide: return (cover, [moved("Wide")])
        case .happy: return (cover, [moved("Happy")])
        case .soft: return (cover, [moved("Soft")])
        }
    }
}
