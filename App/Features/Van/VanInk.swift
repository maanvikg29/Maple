import MapleDesign
import SwiftUI

/// The van's hand-drawn line, which lives in MapleDesign so the van look's surfaces can use it too.
typealias VanInked = HandDrawnShape

extension View {
    /// This view on a drawn shape: `fill` inside a hand-drawn outline in the picture's dark line.
    func vanInked(_ outline: VanInked.Outline, fill: some ShapeStyle, lineWidth: CGFloat = 2.6) -> some View {
        background(VanInked(outline: outline, part: .fill, lineWidth: lineWidth).fill(fill))
            .overlay(
                VanInked(outline: outline, part: .ink, lineWidth: lineWidth)
                    .fill(VanPalette.outline, style: FillStyle(eoFill: true))
                    .allowsHitTesting(false)
            )
    }
}
