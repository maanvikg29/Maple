import Foundation

/// A place on home's picture, in its own pixels (`VanCanvas.home`).
public struct HomePoint: Sendable, Equatable, CustomStringConvertible {
    public var x: Double
    public var y: Double

    public init(_ x: Double, _ y: Double) {
        self.x = x
        self.y = y
    }

    public var description: String { "(\(Int(x.rounded())), \(Int(y.rounded())))" }
}

/// What is where on home's picture, for Pip once he has been picked up and let go: the grass he can stand on, the maple
/// he can cling to and climb down, the van's floor inside, and the way back to his spot. Measured from the concept
/// picture (`syrup-van.jpg`, the olive grass's edges per column, the canopy's leaves, the trunk's bark). Pure.
public enum HomeGround {
    /// What is under a place.
    public enum Region: Sendable, Equatable {
        /// The canopy or the trunk: he clings, and climbs down.
        case maple
        /// Inside the van, over its floor: he drops onto it.
        case vanFloor
        /// Sky, the van's outside, or the grass: he falls to the grass, or is already on it.
        case open
    }

    /// How far a held Pip can go: his tail and nose stay on the picture, and his feet below the counters and the
    /// status bar's shade, which cover the picture's top 510 px or so.
    public static let leftmost = 140.0
    public static let rightmost = 1760.0
    public static let highest = 560.0

    /// The doormat in front of the bench: where every way home over the grass ends.
    public static let doormat = HomePoint(1260, 1900)
    /// Down the maple's trunk from the fork, just right of its middle, to above the van's back door.
    public static let trunkLine = [HomePoint(440, 668), HomePoint(390, 800), HomePoint(355, 1000), HomePoint(320, 1105)]
    /// Where he leaps down to from the bottom of the trunk: the grass left of the leaf basket.
    public static let leapTo = HomePoint(185, 1790)

    // MARK: The grass

    /// The grass's front edge: the lowest olive pixel in each column, every 50 px.
    private static let front: [(x: Double, y: Double)] = [
        (50, 1774), (100, 1829), (150, 1866), (200, 1893), (250, 1929), (300, 1961), (350, 1987), (400, 2012),
        (450, 2040), (500, 2068), (550, 2095), (600, 2118), (650, 2136), (700, 2150), (750, 2167), (800, 2177),
        (850, 2181), (900, 2181), (950, 2176), (1000, 2166), (1050, 2150), (1100, 2134), (1150, 2116), (1200, 2093),
        (1250, 2067), (1300, 2038), (1350, 2004), (1400, 1971), (1450, 1940), (1500, 1907), (1550, 1873),
        (1600, 1842), (1650, 1806), (1700, 1766), (1750, 1720), (1800, 1656),
    ]

    /// The back of the grass that shows, in front of whatever stands on it (the van's back door, the leaf basket, the
    /// crates, the logs): above it he would be behind them.
    private static let back: [(x: Double, y: Double)] = [
        (50, 1600), (100, 1715), (200, 1715), (230, 1880), (440, 1880), (500, 1900), (540, 2040), (720, 2040),
        (750, 1930), (820, 1930), (850, 2060), (1080, 2060), (1100, 2030), (1210, 2030), (1240, 1900), (1460, 1880),
        (1500, 1620), (1800, 1600),
    ]

    /// The lowest his feet can be at `x`: the grass's front edge.
    public static func grassFront(x: Double) -> Double {
        lookup(front, x)
    }

    /// The highest his feet can be on the grass at `x` and still be in front of everything there.
    public static func grassBack(x: Double) -> Double {
        lookup(back, x)
    }

    /// Where he comes down on the grass, falling at `x`: a little in from its front edge, in front of everything.
    public static func landing(x: Double) -> Double {
        grassFront(x: x) - 30
    }

    /// A held Pip's feet kept over the picture: inside its sides, below its top, never below the grass's front edge.
    public static func clamp(x: Double, y: Double) -> HomePoint {
        guard x.isFinite, y.isFinite else { return clamp(x: PipHome.standX, y: PipHome.standY) }
        let cx = min(rightmost, max(leftmost, x))
        return HomePoint(cx, min(grassFront(x: cx), max(highest, y)))
    }

    // MARK: The maple and the van

    /// The canopy's leaves, round their ragged bottom edge: under them on the right are only branches and bunting, which
    /// are open air.
    private static let canopy = [
        HomePoint(0, 0), HomePoint(1210, 0), HomePoint(1200, 300), HomePoint(1100, 400), HomePoint(900, 440),
        HomePoint(800, 520), HomePoint(600, 520), HomePoint(450, 560), HomePoint(300, 640), HomePoint(200, 760),
        HomePoint(100, 840), HomePoint(0, 840),
    ]
    /// The trunk, from the fork's branches to the top of the van's back door, with the low branch on its left that the leaves
    /// there hang from.
    private static let trunk = [
        HomePoint(330, 560), HomePoint(520, 560), HomePoint(470, 800), HomePoint(420, 950), HomePoint(400, 1130),
        HomePoint(240, 1130), HomePoint(250, 950), HomePoint(150, 800), HomePoint(150, 700),
    ]
    /// The open side of the van, down to its floor.
    private static let inside = [
        HomePoint(700, 880), HomePoint(1330, 880), HomePoint(1330, 1660), HomePoint(1100, 1660), HomePoint(980, 1710),
        HomePoint(700, 1710),
    ]
    /// The back of the van's floor that he lands on: dropped above it, he comes down to here.
    public static let floorBack = 1600.0

    public static func region(x: Double, y: Double) -> Region {
        let point = HomePoint(x, y)
        if contains(canopy, point) || contains(trunk, point) { return .maple }
        if contains(inside, point) { return .vanFloor }
        return .open
    }

    /// The front of the van's floor at `x`: the doorway's sill on the left, the step by his spot on the right.
    public static func floor(x: Double) -> Double {
        lookup([(980, 1700), (1100, 1650)], x)
    }

    // MARK: The way home

    /// The way along the front of the grass, left to right: in front of the leaf basket, the crates and the logs, and
    /// out past the doormat to the grass right of the van.
    static let frontPath = [
        HomePoint(60, 1770), leapTo, HomePoint(300, 1890), HomePoint(440, 1930), HomePoint(480, 2050),
        HomePoint(640, 2125), HomePoint(800, 2125), HomePoint(960, 2150), HomePoint(1120, 2120), doormat,
        HomePoint(1560, 1800), HomePoint(1780, 1780),
    ]

    /// The way from where he stands to the doormat, along the front of the grass; inside the van, straight to his spot.
    public static func routeHome(from start: HomePoint) -> [HomePoint] {
        if region(x: start.x, y: start.y) == .vanFloor {
            return [start, HomePoint(PipHome.standX, PipHome.standY)]
        }
        let between = start.x < doormat.x
            ? frontPath.filter { $0.x > start.x && $0.x < doormat.x }
            : frontPath.filter { $0.x < start.x && $0.x > doormat.x }.reversed()
        return [start] + between + [doormat]
    }

    // MARK: Helpers

    /// Straight between the measured columns, level past the ends.
    private static func lookup(_ table: [(x: Double, y: Double)], _ x: Double) -> Double {
        guard let first = table.first, let last = table.last else { return 0 }
        let cx = x.isFinite ? x : first.x
        if cx <= first.x { return first.y }
        if cx >= last.x { return last.y }
        for (a, b) in zip(table, table.dropFirst()) where cx <= b.x {
            return a.y + (b.y - a.y) * (cx - a.x) / (b.x - a.x)
        }
        return last.y
    }

    private static func contains(_ polygon: [HomePoint], _ point: HomePoint) -> Bool {
        var inside = false
        var j = polygon.count - 1
        for i in polygon.indices {
            let a = polygon[i]
            let b = polygon[j]
            if (a.y > point.y) != (b.y > point.y), point.x < (b.x - a.x) * (point.y - a.y) / (b.y - a.y) + a.x {
                inside.toggle()
            }
            j = i
        }
        return inside
    }
}
