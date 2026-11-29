import MapleCore
import SwiftUI

/// The van look's hand-drawn line (`HandDrawn`): an outline that wanders a little and ink that thickens and thins, so a
/// button looks drawn rather than ruled (the owner, 28 Nov 2026: "the lines they are not perfect they feel like they
/// have been drawn"). Everything sits inside its frame, as `strokeBorder` did.
nonisolated public struct HandDrawnShape: Shape {
    public enum Outline: Sendable {
        case roundedRect(radius: CGFloat)
        case ellipse
    }

    public enum Part: Sendable {
        /// The area inside the line, for the fill.
        case fill
        /// The ink itself: fill it with the outline colour, even-odd.
        case ink
    }

    public var outline: Outline
    public var part: Part
    /// The ink's width, on average.
    public var lineWidth: CGFloat
    /// How far the line wanders either side of the true edge, at most.
    public var wobble: CGFloat

    public init(outline: Outline, part: Part, lineWidth: CGFloat = 2.6, wobble: CGFloat = 1.1) {
        self.outline = outline
        self.part = part
        self.lineWidth = lineWidth
        self.wobble = wobble
    }

    public func path(in rect: CGRect) -> Path {
        let inset = lineWidth * 0.65 + wobble
        let box = rect.insetBy(dx: inset, dy: inset)
        guard box.width > 1, box.height > 1 else { return Path() }
        // The same box always draws the same line; boxes of other sizes are drawn a little differently.
        let seed = Int((box.width * 7 + box.height * 13).rounded())
        let base: [HandDrawn.Point] = switch outline {
        case .roundedRect(let radius):
            HandDrawn.roundedRect(width: box.width, height: box.height, radius: max(0, radius - inset), step: 3)
        case .ellipse:
            HandDrawn.ellipse(width: box.width, height: box.height, step: 3)
        }
        let line = HandDrawn.wobbled(base, seed: seed, wobble: wobble).map {
            HandDrawn.Point(x: $0.x + box.minX, y: $0.y + box.minY)
        }
        switch part {
        case .fill:
            return Self.closed(line)
        case .ink:
            let ink = HandDrawn.ink(line, seed: seed, width: lineWidth, variation: 0.35)
            var path = Self.closed(ink.outer)
            path.addPath(Self.closed(ink.inner))
            return path
        }
    }

    /// A smooth closed curve through the points: through the middle of each pair, bending at each point.
    private static func closed(_ points: [HandDrawn.Point]) -> Path {
        var path = Path()
        guard points.count >= 3 else { return path }
        func cg(_ point: HandDrawn.Point) -> CGPoint { CGPoint(x: point.x, y: point.y) }
        func middle(_ a: HandDrawn.Point, _ b: HandDrawn.Point) -> CGPoint { CGPoint(x: (a.x + b.x) / 2, y: (a.y + b.y) / 2) }
        path.move(to: middle(points[points.count - 1], points[0]))
        for index in points.indices {
            path.addQuadCurve(to: middle(points[index], points[(index + 1) % points.count]), control: cg(points[index]))
        }
        path.closeSubpath()
        return path
    }
}

extension View {
    /// The van look's drawn plate: `fill` inside a hand-drawn outline, inked in `ink`. The app's `vanInked` draws the
    /// same, in the van's own palette.
    func handDrawn(
        _ outline: HandDrawnShape.Outline, fill: some ShapeStyle, ink: some ShapeStyle,
        lineWidth: CGFloat = 2.6, wobble: CGFloat = 1.1
    ) -> some View {
        background(HandDrawnShape(outline: outline, part: .fill, lineWidth: lineWidth, wobble: wobble).fill(fill))
            .overlay(
                HandDrawnShape(outline: outline, part: .ink, lineWidth: lineWidth, wobble: wobble)
                    .fill(ink, style: FillStyle(eoFill: true))
                    .allowsHitTesting(false)
            )
    }
}

/// Van look colours the theme has no token for.
enum VanLook {
    /// A plate that can't be pressed yet: the cream, in shade (the machines' "Not enough leaves" plate).
    static let creamShade = Color(hex: 0xECD09F)
    /// A capsule's radius: any radius bigger than half the box draws a capsule.
    static let capsule: CGFloat = 1000
}
