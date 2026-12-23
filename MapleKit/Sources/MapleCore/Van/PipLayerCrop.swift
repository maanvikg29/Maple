import Foundation

/// A box in Pip's close-up, in its pixels: `x1` and `y1` are just past it. Pure.
public struct PipLayerBox: Sendable, Equatable {
    public let x0, y0, x1, y1: Double

    public init(x0: Double, y0: Double, x1: Double, y1: Double) {
        self.x0 = x0
        self.y0 = y0
        self.x1 = x1
        self.y1 = y1
    }

    public var width: Double { x1 - x0 }
    public var height: Double { y1 - y0 }

    /// Whether `point` is in it: `x0` ≤ x < `x1` and `y0` ≤ y < `y1`.
    public func contains(_ point: PipBendPoint) -> Bool {
        x0 <= point.x && point.x < x1 && y0 <= point.y && point.y < y1
    }

    /// The box grown outwards so each edge, measured from `corner`, is a whole number of steps of 1 / `grid`
    /// (`grid` = offscreen pixels to one close-up pixel). `grid` not above 0 or not finite: the box as it is.
    public func snapped(from corner: PipBendPoint, grid: Double) -> PipLayerBox {
        guard grid > 0, grid.isFinite else { return self }
        return PipLayerBox(
            x0: corner.x + Self.steps(x0 - corner.x, grid, .down) / grid,
            y0: corner.y + Self.steps(y0 - corner.y, grid, .down) / grid,
            x1: corner.x + Self.steps(x1 - corner.x, grid, .up) / grid,
            y1: corner.y + Self.steps(y1 - corner.y, grid, .up) / grid
        )
    }

    /// The whole steps of 1 / `grid` in `distance`, rounded outwards; within a billionth of a step of a whole number it
    /// is that number, so an edge already on the grid stays where it is.
    private static func steps(_ distance: Double, _ grid: Double, _ rounding: FloatingPointRoundingRule) -> Double {
        let steps = distance * grid
        let nearest = steps.rounded()
        return abs(steps - nearest) < 1e-9 ? nearest : steps.rounded(rounding)
    }
}
