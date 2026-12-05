import Foundation

/// How the van's picture is being looked at: how far in, and moved how far from the middle (in points). Pure.
///
/// The picture fills the screen when `zoom` is 1. Pinching zooms about the fingers, dragging moves it, and letting go
/// brings it back inside its limits: never smaller than the screen, never more than `maxZoom`, never showing past
/// its own edge.
public struct VanView: Sendable, Equatable {
    public var zoom: Double
    public var x: Double
    public var y: Double

    public init(zoom: Double, x: Double, y: Double) {
        self.zoom = zoom
        self.x = x
        self.y = y
    }

    public static let fit = VanView(zoom: 1, x: 0, y: 0)
    public static let maxZoom = 3.0
    /// Below this the picture counts as not zoomed, and settles back to fit.
    private static let barely = 1.05
    /// How much of a pinch past the closest zoom shows while the fingers are down.
    private static let give = 0.3

    public var isFit: Bool { zoom < Self.barely }

    /// Zoomed by `factor` so the place under (aroundX, y) on a screen of that size stays under it.
    public func zoomed(by factor: Double, aroundX ax: Double, y ay: Double, width: Double, height: Double) -> VanView {
        guard factor.isFinite, factor > 0, zoom > 0, ax.isFinite, ay.isFinite else { return self }
        let next = min(10, max(0.2, zoom * factor))
        let ratio = next / zoom
        let fromX = ax - width / 2
        let fromY = ay - height / 2
        return VanView(zoom: next, x: fromX - (fromX - x) * ratio, y: fromY - (fromY - y) * ratio)
    }

    public func moved(byX dx: Double, y dy: Double) -> VanView {
        guard dx.isFinite, dy.isFinite else { return self }
        return VanView(zoom: zoom, x: x + dx, y: y + dy)
    }

    /// Where the fingers have taken the picture: from the gesture's `base`, zoomed by the pinch so far about where it
    /// began, then moved by the drag so far, so the place under the fingers stays under them. Past an edge, or smaller
    /// than the screen, the base itself gives way, so nothing builds up out of sight: the moment the fingers turn back
    /// the picture follows them. Past the closest zoom it gives a little, as `shown` draws it.
    /// - Returns: The view, and the base to carry to the gesture's next change.
    public static func following(
        _ base: VanView, magnification: Double, aroundX ax: Double, y ay: Double, movedX tx: Double, y ty: Double,
        width: Double, height: Double
    ) -> (view: VanView, base: VanView) {
        var base = base
        func place(_ from: VanView) -> VanView {
            from.zoomed(by: magnification, aroundX: ax, y: ay, width: width, height: height).moved(byX: tx, y: ty)
        }
        var next = place(base)
        // Smaller than the screen: the base zooms in so the pinch so far lands on the screen's size.
        if next.zoom < 1, magnification.isFinite, magnification > 0 {
            base.zoom = 1 / magnification
            next = place(base)
        }
        // Past an edge: the base moves back by the overshoot, scaled to the zoom the pinch has added.
        let inside = min(maxZoom, max(1, next.zoom))
        let limitX = (inside - 1) * max(0, width) / 2
        let limitY = (inside - 1) * max(0, height) / 2
        let ratio = base.zoom > 0 ? next.zoom / base.zoom : 1
        if ratio > 0 {
            base.x += (min(limitX, max(-limitX, next.x)) - next.x) / ratio
            base.y += (min(limitY, max(-limitY, next.y)) - next.y) / ratio
            next = place(base)
        }
        return (next, base)
    }

    /// Where it comes to rest when the fingers lift.
    public func settled(width: Double, height: Double) -> VanView {
        let inside = min(Self.maxZoom, max(1, zoom))
        guard inside >= Self.barely, width > 0, height > 0 else { return .fit }
        let limitX = (inside - 1) * width / 2
        let limitY = (inside - 1) * height / 2
        return VanView(zoom: inside, x: min(limitX, max(-limitX, x)), y: min(limitY, max(-limitY, y)))
    }

    /// What is drawn while the fingers are down. The picture's edge never shows (the owner, 28 Nov 2026: "why is this
    /// tree ending it should be smooth and continued"): it is never smaller than the screen and stops where its edge
    /// meets the screen's. Only past the closest zoom, where no edge can show, does it give a little.
    public func shown(width: Double, height: Double) -> VanView {
        let inside = min(Self.maxZoom, max(1, zoom))
        let limitX = (inside - 1) * max(0, width) / 2
        let limitY = (inside - 1) * max(0, height) / 2
        let shownZoom = zoom > Self.maxZoom ? Self.maxZoom + (zoom - Self.maxZoom) * Self.give : inside
        return VanView(zoom: shownZoom, x: min(limitX, max(-limitX, x)), y: min(limitY, max(-limitY, y)))
    }
}

/// What a tap on home's picture does, by where it lands in the picture's own pixels. Only the pot and the boiler are
/// buttons: a tap anywhere else in the van or the maple is only a touch on the picture (the owner, 28 Nov 2026: "if i
/// tap anywhere randomly it accidentally opens the timer remove that"). The timer has its own button.
public enum VanHomeTarget: Sendable, Equatable {
    /// The pot on the stove: cooks a leaf.
    case pot
    /// The boiler: the machines.
    case machines

    public static func at(x: Double, y: Double) -> VanHomeTarget? {
        guard x.isFinite, y.isFinite else { return nil }
        func within(_ x0: Double, _ y0: Double, _ x1: Double, _ y1: Double) -> Bool { x >= x0 && x <= x1 && y >= y0 && y <= y1 }
        if within(659, 1130, 869, 1310) { return .pot }
        if within(895, 980, 1085, 1280) { return .machines }
        return nil
    }
}
