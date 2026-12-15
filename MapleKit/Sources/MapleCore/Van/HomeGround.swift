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

/// What is where on home's picture, for Pip: the lawn he can stand on, the maple he can cling to and climb down, the
/// van's floor inside, the things he can be put on (the bench, the worktop, the crates on the roof), and the way back
/// to his spot. Measured from the concept picture (`syrup-van.jpg`); `Scripts/art/concept/test_home_ground.py` checks
/// every table here against the picture's pixels. Pure.
public enum HomeGround {
    /// What is under a place.
    public enum Region: Sendable, Equatable {
        /// The canopy or the trunk: he clings, and climbs down.
        case maple
        /// Inside the van, over its floor: he drops onto it.
        case vanFloor
        /// Sky, the van's outside, or the grass: he falls to what is below, or is already on it.
        case open
    }

    /// How far a held Pip can go: his tail and nose stay on the picture, and his feet below the counters and the
    /// status bar's shade, which cover the picture's top 510 px or so.
    public static let leftmost = 140.0
    public static let rightmost = 1760.0
    public static let highest = 560.0

    /// The doormat in front of the bench: where every way home over the grass ends.
    public static let doormat = HomePoint(1260, 1900)
    /// Down the middle of the maple's trunk from the fork: the middle of its bark at each height (the owner, 15 Dec
    /// 2026: "centre him on trunk"), to below the string of lights, 90 px above the van's roof, where the roof and the
    /// open back door start to hide it. He leaps from there, clear of the roof's edge.
    public static let trunkLine = [
        HomePoint(440, 668), HomePoint(400, 730), HomePoint(358, 800), HomePoint(358, 970),
    ]
    /// The trunk's bark where it shows, at a few heights: its left and right edges.
    static let trunkBark: [(y: Double, left: Double, right: Double)] = [
        (800, 239, 475), (970, 247, 471), (1000, 247, 473), (1050, 246, 397), (1100, 243, 322),
    ]
    /// Where he leaps down to from the bottom of the trunk: the grass left of the leaf basket.
    public static let leapTo = HomePoint(185, 1790)

    // MARK: The lawn

    /// The grass's front edge: the lowest olive pixel in each column, every 50 px. This is the foot of the island's
    /// dark side-face, not somewhere to stand.
    private static let front: [(x: Double, y: Double)] = [
        (50, 1774), (100, 1829), (150, 1866), (200, 1893), (250, 1929), (300, 1961), (350, 1987), (400, 2012),
        (450, 2040), (500, 2068), (550, 2095), (600, 2118), (650, 2136), (700, 2150), (750, 2167), (800, 2177),
        (850, 2181), (900, 2181), (950, 2176), (1000, 2166), (1050, 2150), (1100, 2134), (1150, 2116), (1200, 2093),
        (1250, 2067), (1300, 2038), (1350, 2004), (1400, 1971), (1450, 1940), (1500, 1907), (1550, 1873),
        (1600, 1842), (1650, 1806), (1700, 1766), (1750, 1720), (1800, 1656),
    ]

    /// The back of the lawn that shows, in front of whatever stands on it (the van's back door, the leaf basket, the
    /// crates, the logs, the bench, the van's cab): above it he would be on top of them or behind them.
    private static let back: [(x: Double, y: Double)] = [
        (50, 1600), (100, 1715), (218, 1715), (226, 1834), (260, 1856), (300, 1870), (440, 1880), (500, 1900),
        (504, 2010), (540, 2030), (580, 2052), (640, 2086), (700, 2046), (735, 2030), (745, 2026), (755, 1934),
        (820, 1936), (850, 2066), (900, 2090), (950, 2116), (960, 2116), (1000, 2092), (1040, 2070), (1080, 2060),
        (1100, 2030), (1210, 2030), (1222, 1884), (1240, 1872), (1370, 1772), (1384, 1736), (1500, 1736),
        (1504, 1624), (1560, 1606), (1580, 1560), (1600, 1480), (1680, 1470), (1690, 1420), (1790, 1450),
    ]

    /// How tall the island's dark side-face is under the lawn's lip: 35 to 38 px in every column.
    public static let rim = 40.0
    /// The lawn's sides: left and right of these there is no lawn to stand on.
    public static let lawnLeft = 60.0
    public static let lawnRight = 1790.0

    /// The lowest olive pixel at `x`: the foot of the island's side-face.
    public static func grassFront(x: Double) -> Double {
        lookup(front, x)
    }

    /// The front of the lawn's top at `x`, where its lip turns down into the dark side-face: the lowest his feet can
    /// stand.
    public static func lawnFront(x: Double) -> Double {
        grassFront(x: x) - rim
    }

    /// The highest his feet can be on the lawn at `x` and still be in front of everything there.
    public static func grassBack(x: Double) -> Double {
        lookup(back, x)
    }

    /// Whether a place is on the lawn's top, at least `margin` px in from its back and its lip.
    public static func onLawn(x: Double, y: Double, margin: Double = 0) -> Bool {
        guard x.isFinite, y.isFinite, x >= lawnLeft, x <= lawnRight else { return false }
        return y >= grassBack(x: x) + margin && y <= lawnFront(x: x) - margin
    }

    /// Where he comes down on the lawn, falling at `x`: on its top, a little in from its lip; where the lawn in front
    /// of a crate is only a few px deep, in the middle of what there is.
    public static func landing(x: Double) -> Double {
        let lip = lawnFront(x: x)
        return min(lip - 4, max(grassBack(x: x) + 4, lip - 14))
    }

    /// A held Pip's feet kept over the picture: inside its sides, below its top, never below the lawn's lip.
    public static func clamp(x: Double, y: Double) -> HomePoint {
        guard x.isFinite, y.isFinite else { return clamp(x: PipHome.standX, y: PipHome.standY) }
        let cx = min(rightmost, max(leftmost, x))
        return HomePoint(cx, min(lawnFront(x: cx) - 4, max(highest, y)))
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
    /// The part of the van's floor he can come down on: right of the sleeping cat (her box ends at x 992, and he is
    /// 75 px wide each side of his feet), left of the cut edge of the van's wall (x 1290 to 1330). Left of the cat
    /// there is only the open door's edge.
    public static let floorLeft = 1070.0
    public static let floorRight = 1270.0
    /// The sleeping cat on the van's floor, all of her: the left, top, right and bottom of her box.
    public static let cat = (left: 782.0, top: 1572.0, right: 992.0, bottom: 1700.0)
    /// The front of the van's floor, 8 px or so above where the open door's cream edge begins below it: along the
    /// rug's sill up to the door frame's corner (x 1104), then level with his spot, then along the step's front edge
    /// to the van's wall.
    static let floorFront: [(x: Double, y: Double)] = [
        (1040, 1655), (1104, 1617), (1106, 1650), (1240, 1650), (1295, 1619),
    ]

    public static func region(x: Double, y: Double) -> Region {
        let point = HomePoint(x, y)
        if contains(canopy, point) || contains(trunk, point) { return .maple }
        if contains(inside, point) { return .vanFloor }
        return .open
    }

    /// The front of the van's floor at `x`: the doorway's sill on the left, the step by his spot on the right.
    public static func floor(x: Double) -> Double {
        lookup(floorFront, x)
    }

    /// Where he comes down on the van's floor, let go over it at (`x`, `y`): beside the cat, never on her, and never on
    /// the door's edge or the wall's. No nearer the viewer than his spot, and far enough back that the straight run
    /// from there to his spot stays on the floor past the door frame's corner.
    public static func floorLanding(x: Double, y: Double) -> HomePoint {
        let cx = min(floorRight, max(floorLeft, x.isFinite ? x : PipHome.standX))
        let stand = HomePoint(PipHome.standX, PipHome.standY)
        var front = min(floor(x: cx), stand.y)
        // The run and the floor's front are both straight between its corners, so it is enough that the run is on
        // the floor at each corner it passes.
        for corner in floorFront where (corner.x - cx) * (corner.x - stand.x) < 0 {
            let along = (corner.x - cx) / (stand.x - cx)
            front = min(front, (corner.y - stand.y * along) / (1 - along))
        }
        return HomePoint(cx, min(front, max(y.isFinite ? y : floorBack, floorBack)))
    }

    // MARK: Things he can be put on

    /// Something solid that is not the lawn or the van's floor (the owner, 15 Dec 2026): let go on it or above it, he
    /// comes down on it and stays a moment, then jumps down and goes home the usual way.
    public struct Perch: Sendable, Equatable {
        public enum Name: Sendable, Equatable { case bench, worktop, roofBlanket, roofCushion }

        public let name: Name
        /// Where his feet stand on it, left to right.
        public let line: [HomePoint]
        /// Let go anywhere between these, he comes down on it (on the nearest end of `line` if he is past it).
        public let from: Double
        public let to: Double
        /// Its top, when it is wide enough to stand anywhere on; empty when only `line` will do.
        public let top: [HomePoint]
        /// Where he jumps down to, and whether that is a leap down to the grass (a hard landing) or a hop.
        public let off: HomePoint
        public let leaps: Bool

        /// Where his feet go on it, let go at `x`.
        public func spot(x: Double) -> HomePoint {
            let cx = min(line[line.count - 1].x, max(line[0].x, x.isFinite ? x : line[0].x))
            return HomePoint(cx, HomeGround.lookup(line.map { (x: $0.x, y: $0.y) }, cx))
        }
    }

    /// How far below a perch's line his feet can be let go and still count as on it.
    public static let perchReach = 40.0

    /// The bench outside the van's door: its top, clear of his basket at its left end.
    public static let bench = Perch(
        name: .bench, line: [HomePoint(1235, 1765), HomePoint(1265, 1748), HomePoint(1325, 1713)], from: 1140, to: 1360,
        top: [HomePoint(1132, 1775), HomePoint(1300, 1677), HomePoint(1367, 1717), HomePoint(1200, 1812)],
        off: HomePoint(1185, 1650), leaps: false
    )
    /// The worktop inside the van's back end: the bare wood right of the bottles.
    public static let worktop = Perch(
        name: .worktop, line: [HomePoint(525, 1428), HomePoint(585, 1402)], from: 355, to: 600, top: [],
        off: HomePoint(185, 1790), leaps: true
    )
    /// The two crates on the van's roof rack: the folded blanket on the back one, the cushion in the front one.
    public static let roofBlanket = Perch(
        name: .roofBlanket, line: [HomePoint(1075, 690), HomePoint(1195, 655)], from: 1040, to: 1215, top: [],
        off: HomePoint(1560, 1800), leaps: true
    )
    public static let roofCushion = Perch(
        name: .roofCushion, line: [HomePoint(1250, 790), HomePoint(1330, 765)], from: 1215, to: 1350, top: [],
        off: HomePoint(1560, 1800), leaps: true
    )
    public static let perches = [roofBlanket, roofCushion, worktop, bench]

    /// The perch under a place in the open, and where his feet go on it: the highest one whose line is below him, or
    /// no more than `perchReach` above his feet. Nil over the lawn.
    public static func perch(x: Double, y: Double) -> (perch: Perch, spot: HomePoint)? {
        guard x.isFinite, y.isFinite, region(x: x, y: y) == .open else { return nil }
        var found: (perch: Perch, spot: HomePoint)?
        for perch in perches where x >= perch.from && x <= perch.to {
            let spot = perch.spot(x: x)
            guard y <= spot.y + perchReach else { continue }
            if found == nil || spot.y < found!.spot.y { found = (perch, spot) }
        }
        return found
    }

    /// What is under his feet at a place, to within `slack` px: for the tests that he never stands on nothing.
    public enum Surface: Sendable, Equatable { case lawn, vanFloor, perch(Perch.Name) }

    public static func surface(x: Double, y: Double, slack: Double = 3) -> Surface? {
        guard x.isFinite, y.isFinite else { return nil }
        if x >= floorLeft - slack, x <= floorRight + slack, y >= floorBack - slack, y <= floor(x: x) + slack { return .vanFloor }
        for perch in perches {
            if !perch.top.isEmpty {
                let near = [(0.0, 0.0), (slack, 0), (-slack, 0), (0, slack), (0, -slack)]
                if near.contains(where: { contains(perch.top, HomePoint(x + $0.0, y + $0.1)) }) { return .perch(perch.name) }
            } else if x >= perch.line[0].x - slack, x <= perch.line[perch.line.count - 1].x + slack,
                      abs(y - perch.spot(x: x).y) <= slack {
                return .perch(perch.name)
            }
        }
        if onLawn(x: x, y: y, margin: -slack) { return .lawn }
        return nil
    }

    // MARK: The way home

    /// The way along the lawn, left to right, on its top all the way: in front of the leaf basket, the crates and the
    /// logs, round the logs' corner to the doormat, and out to the grass right of the van. It passes through `leapTo`
    /// and `doormat`.
    static let frontPath = [
        HomePoint(60, 1731), HomePoint(185, 1790), HomePoint(250, 1870), HomePoint(300, 1890), HomePoint(440, 1930),
        HomePoint(480, 2003), HomePoint(640, 2088), HomePoint(800, 2123), HomePoint(960, 2120), HomePoint(1120, 2073),
        HomePoint(1215, 2038), HomePoint(1260, 1900), HomePoint(1560, 1800), HomePoint(1740, 1670),
    ]

    /// Whether the straight way between two places stays on the lawn's top.
    static func lawnBetween(_ a: HomePoint, _ b: HomePoint) -> Bool {
        let steps = max(1, Int(hypot(b.x - a.x, b.y - a.y) / 4))
        return (0 ... steps).allSatisfy { step in
            let u = Double(step) / Double(steps)
            return onLawn(x: a.x + (b.x - a.x) * u, y: a.y + (b.y - a.y) * u, margin: -0.5)
        }
    }

    /// The way from where he stands to the doormat, over the lawn all the way; inside the van, straight to his spot.
    /// He joins the path along the lawn at the point nearest the doormat that he can reach in a straight line without
    /// leaving the lawn, so he never cuts a corner of the van, the bench or a crate.
    public static func routeHome(from start: HomePoint) -> [HomePoint] {
        if region(x: start.x, y: start.y) == .vanFloor {
            return [start, HomePoint(PipHome.standX, PipHome.standY)]
        }
        guard let door = frontPath.firstIndex(of: doormat) else { return [start, doormat] }
        func distance(_ index: Int) -> Double {
            hypot(frontPath[index].x - start.x, frontPath[index].y - start.y)
        }
        let reachable = frontPath.indices.filter { lawnBetween(start, frontPath[$0]) }
        let join = reachable.min { (abs($0 - door), distance($0)) < (abs($1 - door), distance($1)) }
            ?? frontPath.indices.min { distance($0) < distance($1) } ?? door
        let onward = join <= door ? Array(frontPath[join ... door]) : Array(frontPath[door ... join].reversed())
        return [start] + onward
    }

    // MARK: Helpers

    /// Straight between the measured columns, level past the ends.
    static func lookup(_ table: [(x: Double, y: Double)], _ x: Double) -> Double {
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
