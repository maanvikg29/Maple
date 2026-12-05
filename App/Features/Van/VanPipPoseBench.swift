#if DEBUG
import MapleCore
import SwiftUI

/// DEBUG `-MapleDemoPipPose <n>` (or `limits`): home Pip's layers alone on white, bent through the shader to one of the
/// limit poses (`PipLimitPoses`), for the GPU check (`Scripts/art/concept/gpu_check.py`). His close-up's 880-pixel square
/// is drawn at 0.4 points a pixel, its top-left 25 points in and 200 down: 1.2 screen pixels a close-up pixel on the
/// iPhone 17, the art script's own renders' scale (`pose-<n>-<name>.png`), so the two can be laid over each other. His
/// feet are planted, his far paw is out as the picture has it, he carries nothing and his face is as drawn.
struct VanPipPoseBench: View {
    /// The pose shown; nil steps through them all, two seconds each.
    let index: Int?

    @State private var began = Date()

    /// Points to one of the close-up's pixels.
    static let unit = 0.4
    /// The square's top-left on the screen, in points.
    static let origin = CGPoint(x: 25, y: 200)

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
        VanHomePipFigure(feet: .still, basket: nil, body: PipLimitPoses.body(index) ?? .rest, unit: Self.unit, handOut: 1)
            .offset(x: Self.origin.x, y: Self.origin.y)
    }
}
#endif
