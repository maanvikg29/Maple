#if DEBUG
import MapleCore
import SwiftUI

/// DEBUG `-MapleDemoPipPose <n>` (or `limits`): home Pip's layers alone on white, bent through the shader to one of the
/// limit poses (`PipLimitPoses`), for the GPU check (`Scripts/art/concept/gpu_check.py`). His close-up's 880-pixel square
/// is drawn at 0.4 points a pixel, its top-left 25 points in and 200 down: 1.2 screen pixels a close-up pixel on the
/// iPhone 17, the art script's own renders' scale (`pose-<n>-<name>.png`), so the two can be laid over each other. His
/// feet are planted, his far paw is out as the picture has it, he carries nothing and his face is as drawn. Under him,
/// wholly below 560 points (outside what the GPU check looks at), the maple's figure stands in the same pose at the same
/// scale, its close-up's own (0, 0) at (25, 560) points, so a look can check its layers too.
struct VanPipPoseBench: View {
    /// The pose shown; nil steps through them all, two seconds each.
    let index: Int?

    @State private var began = Date()

    /// Points to one of the close-up's pixels.
    static let unit = 0.4
    /// The square's top-left on the screen, in points.
    static let origin = CGPoint(x: 25, y: 200)
    /// Where the maple's figure puts the close-up's own (0, 0) on the screen, in points.
    static let mapleOrigin = CGPoint(x: 25, y: 560)

    var body: some View {
        ZStack(alignment: .topLeading) {
            Color.white
            if let index {
                figure(index)
            } else {
                TimelineView(.periodic(from: began, by: 2)) { timeline in
                    figure(Int(max(0, timeline.date.timeIntervalSince(began)) / 2) % PipLimitPoses.all.count)
                }
            }
        }
        .ignoresSafeArea()
    }

    private func figure(_ index: Int) -> some View {
        let body = PipLimitPoses.body(index) ?? .rest
        return ZStack(alignment: .topLeading) {
            VanHomePipFigure(feet: .still, basket: nil, body: body, unit: Self.unit, handOut: 1)
                .offset(x: Self.origin.x, y: Self.origin.y)
            VanTreePipFigure(feet: .still, heap: nil, body: body, unit: Self.unit, handOut: 1)
                .offset(
                    x: Self.mapleOrigin.x + PipSquare.corner.x * Self.unit,
                    y: Self.mapleOrigin.y + PipSquare.corner.y * Self.unit
                )
        }
    }
}
#endif
