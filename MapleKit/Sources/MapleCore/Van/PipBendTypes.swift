import Foundation

/// A point in Pip's close-up (`pip-from-van.jpg`), in its pixels: where his bend is measured (spec
/// `2026-11-30-pip-alive-design.md` §3.5). Pure.
public struct PipBendPoint: Sendable, Equatable {
    public var x: Double
    public var y: Double

    public init(_ x: Double, _ y: Double) {
        self.x = x
        self.y = y
    }
}

/// One limb's own bend (spec §3.1): it turns about `root`, its weight rising from 0 at `start` to 1 at `end` along
/// `axis`, the unit direction from the root into the limb, so its root never moves. Pure.
public struct PipLimbGeometry: Sendable, Equatable {
    public let root: PipBendPoint
    public let axis: PipBendPoint
    public let start: Double
    public let end: Double

    public init(root: PipBendPoint, axis: PipBendPoint, start: Double, end: Double) {
        self.root = root
        self.axis = axis
        self.start = start
        self.end = end
    }
}

/// Pip's layers, by the limb each one bends with (spec §3.2); `none` is his body and his head. The raw value is the
/// shader's `limb` argument.
public enum PipLimb: Int, Sendable, CaseIterable {
    case none = 0
    case tail
    case farEar
    case nearEar
    case nearArm
    /// His far arm reaching out, as the picture draws it gripping the ladle.
    case farArm
    /// His far arm hanging at his side, paw on his belly.
    case farArmRest

    /// This limb's own bend; nil for his body and head.
    public var geometry: PipLimbGeometry? {
        switch self {
        case .none: nil
        case .tail: PipBendGeometry.tail
        case .farEar: PipBendGeometry.farEar
        case .nearEar: PipBendGeometry.nearEar
        case .nearArm: PipBendGeometry.nearArm
        case .farArm: PipBendGeometry.farArm
        case .farArmRest: PipBendGeometry.farArmRest
        }
    }
}
