import Foundation
import Testing
@testable import MapleCore

@Suite("Picking Pip up at home: he hangs from your finger, and once let go he finds his way back to his spot")
struct PipCarryTests {
    private let xs = stride(from: 0.0, through: 1856, by: 8).map { $0 }
    /// Places he can be let go, across the whole picture, kept on it as a drag keeps him.
    private var drops: [HomePoint] {
        stride(from: 60.0, through: 1800, by: 115).flatMap { x in
            stride(from: 280.0, through: 2200, by: 140).map { y in HomeGround.clamp(x: x, y: y) }
        }
    }

    // MARK: The ground

    @Test("The ground he lands on is on the grass everywhere, inside its front edge")
    func landingOnGrass() {
        for x in xs {
            #expect(HomeGround.landing(x: x) <= HomeGround.grassFront(x: x))
            #expect(HomeGround.landing(x: x) > 1600)
        }
    }

    @Test("A held Pip stays over the picture: never past its sides, never below the grass's front edge")
    func clamped() {
        for point in [HomeGround.clamp(x: -500, y: 5000), HomeGround.clamp(x: 4000, y: -100), HomeGround.clamp(x: 900, y: 9000)] {
            #expect(point.x >= HomeGround.leftmost && point.x <= HomeGround.rightmost)
            #expect(point.y >= HomeGround.highest && point.y <= HomeGround.grassFront(x: point.x))
        }
        #expect(HomeGround.clamp(x: .nan, y: .nan) == HomeGround.clamp(x: PipHome.standX, y: PipHome.standY))
    }

    @Test("He stands on the lawn's top, never on the dark side-face under its lip")
    func lawnTop() {
        for x in stride(from: 140.0, through: 1760, by: 5) {
            let y = HomeGround.landing(x: x)
            #expect(HomeGround.onLawn(x: x, y: y), "landing at \(x)")
            #expect(y <= HomeGround.grassFront(x: x) - HomeGround.rim - 4 + 1e-9, "landing at \(x)")
            // A held Pip dragged below the lawn stops at its lip, not at the foot of the side-face.
            #expect(HomeGround.clamp(x: x, y: 5000).y <= HomeGround.lawnFront(x: x) - 4 + 1e-9, "clamp at \(x)")
        }
        #expect(HomeGround.onLawn(x: PipHome.grassX, y: PipHome.grassY, margin: 20))
        #expect(HomeGround.onLawn(x: HomeGround.leapTo.x, y: HomeGround.leapTo.y, margin: 20))
        // The old landing line and the old path's low points were on the side-face.
        #expect(!HomeGround.onLawn(x: 640, y: 2125) && !HomeGround.onLawn(x: 960, y: 2150))
        #expect(!HomeGround.onLawn(x: 30, y: 1700) && !HomeGround.onLawn(x: .nan, y: 1800))
    }

    @Test("The way along the lawn is on its top all the way, from every landing to the doormat")
    func routesOnLawn() {
        #expect(HomeGround.frontPath.contains(HomeGround.leapTo) && HomeGround.frontPath.contains(HomeGround.doormat))
        var starts = stride(from: 140.0, through: 1760, by: 20).map { HomePoint($0, HomeGround.landing(x: $0)) }
        starts += [HomeGround.leapTo, HomePoint(PipHome.grassX, PipHome.grassY)]
        // And from anywhere else on the lawn he can be set down.
        for x in stride(from: 140.0, through: 1760, by: 10) {
            for y in stride(from: 1400.0, through: 2200, by: 6) where HomeGround.onLawn(x: x, y: y) && y <= HomeGround.lawnFront(x: x) - 4 {
                starts.append(HomePoint(x, y))
            }
        }
        #expect(starts.count > 3000)
        for start in starts {
            let route = HomeGround.routeHome(from: start)
            for (a, b) in zip(route, route.dropFirst()) {
                let steps = max(1, Int(hypot(b.x - a.x, b.y - a.y) / 4))
                for step in 0 ... steps {
                    let u = Double(step) / Double(steps)
                    let (x, y) = (a.x + (b.x - a.x) * u, a.y + (b.y - a.y) * u)
                    #expect(HomeGround.onLawn(x: x, y: y, margin: -0.5), "from \(start): (\(x), \(y))")
                }
            }
        }
    }

    @Test("The van's floor has room for him only beside the cat: between x 1070 and 1270")
    func floorBesideTheCat() {
        #expect(HomeGround.floorLanding(x: 900, y: 1000) == HomePoint(1070, 1600))
        #expect(HomeGround.floorLanding(x: 720, y: 1690).x == 1070)
        #expect(HomeGround.floorLanding(x: 1320, y: 1500) == HomePoint(1270, 1600))
        #expect(HomeGround.floorLanding(x: 1185, y: 1650) == HomePoint(1185, 1650))
        #expect(HomeGround.floorLanding(x: 1185, y: 5000).y == HomeGround.floor(x: 1185))
        // Never nearer the viewer than his spot, even where the sill is: the run to his spot stays on the floor.
        #expect(HomeGround.floorLanding(x: 1070, y: 1700) == HomePoint(1070, PipHome.standY))
        #expect(HomeGround.floorLanding(x: .nan, y: .nan) == HomePoint(PipHome.standX, HomeGround.floorBack))
    }

    @Test("The bench, the worktop and the crates on the roof are solid: let go on one or above it, he comes down on it")
    func perches() {
        #expect(HomeGround.perch(x: 1265, y: 1740)?.perch.name == .bench)
        #expect(HomeGround.perch(x: 1265, y: 1740)?.spot == HomePoint(1265, 1748))
        // Past its end he comes down on its nearest free part: clear of his basket at the bench's left end.
        #expect(HomeGround.perch(x: 1160, y: 1700)?.spot == HomePoint(1235, 1765))
        #expect(HomeGround.perch(x: 480, y: 1450)?.perch.name == .worktop)
        #expect(HomeGround.perch(x: 480, y: 1450)?.spot == HomePoint(525, 1428))
        #expect(HomeGround.perch(x: 1100, y: 700)?.perch.name == .roofBlanket)
        #expect(HomeGround.perch(x: 1100, y: 580)?.perch.name == .roofBlanket)
        #expect(HomeGround.perch(x: 1300, y: 600)?.perch.name == .roofCushion)
        // Below a perch's reach, over the lawn, in the maple or inside the van there is none.
        #expect(HomeGround.perch(x: 1100, y: 760) == nil)
        #expect(HomeGround.perch(x: 1600, y: 400) == nil)
        #expect(HomeGround.perch(x: 300, y: 1000) == nil)
        #expect(HomeGround.perch(x: 1200, y: 1500) == nil)
        #expect(HomeGround.perch(x: .nan, y: 0) == nil)
    }

    @Test("What his feet are on: the lawn, the van's floor, a perch, or nothing")
    func surfaces() {
        #expect(HomeGround.surface(x: PipHome.standX, y: PipHome.standY) == .vanFloor)
        #expect(HomeGround.surface(x: 1092, y: 1636) == .vanFloor)
        #expect(HomeGround.surface(x: PipHome.benchX, y: PipHome.benchY) == .perch(.bench))
        #expect(HomeGround.surface(x: PipHome.grassX, y: PipHome.grassY) == .lawn)
        #expect(HomeGround.surface(x: 525, y: 1428) == .perch(.worktop))
        // The stroll's old stops, the rake's old spot's leaves, and on the cat.
        #expect(HomeGround.surface(x: 1715, y: 1780) == nil && HomeGround.surface(x: 1610, y: 1872) == nil)
        #expect(HomeGround.surface(x: 1650, y: 1810) == nil)
        #expect(HomeGround.surface(x: 900, y: 1600) == nil)
    }

    @Test("What's under a place: the maple's canopy and trunk, the van's floor inside, or open ground and sky")
    func regions() {
        #expect(HomeGround.region(x: 600, y: 300) == .maple)
        #expect(HomeGround.region(x: 120, y: 500) == .maple)
        #expect(HomeGround.region(x: 300, y: 1000) == .maple)
        #expect(HomeGround.region(x: 1200, y: 1500) == .vanFloor)
        #expect(HomeGround.region(x: 1185, y: 1650) == .vanFloor)
        #expect(HomeGround.region(x: 1600, y: 400) == .open)
        #expect(HomeGround.region(x: 900, y: 2140) == .open)
        #expect(HomeGround.region(x: 1500, y: 1820) == .open)
    }

    @Test("The way home ends at the doormat, from anywhere on the grass, and from the van's floor goes straight to his spot")
    func routes() {
        for x in stride(from: 60.0, through: 1720, by: 40) {
            let start = HomePoint(x, HomeGround.landing(x: x))
            let route = HomeGround.routeHome(from: start)
            #expect(route.first == start)
            #expect(route.last == HomeGround.doormat)
            for point in route { #expect(point.y <= HomeGround.grassFront(x: point.x) + 0.5) }
        }
        let inside = HomeGround.routeHome(from: HomePoint(1250, 1650))
        #expect(inside.last == HomePoint(PipHome.standX, PipHome.standY))
    }

    // MARK: Held

    @Test("Held, his feet are under your finger, they kick, and his shadow stays on the ground below")
    func held() {
        let up = PipCarry.held(feetX: 900, feetY: 800, facesLeft: false, time: 0.4)
        #expect(abs(up.pose.x - 900) < 1e-9)
        #expect(abs((up.pose.y - up.pose.lift) - 800) < 1e-9)
        #expect(up.pose.y >= 1600)
        #expect(up.pose.shadow < 1)
        let kicks = stride(from: 0.0, through: 1, by: 1.0 / 30).map {
            PipCarry.held(feetX: 900, feetY: 800, facesLeft: false, time: $0).pose.feet
        }
        #expect(kicks.contains { $0 != .still })
        #expect(up.basket == .bench)
    }

    @Test("Held, he never tips or swings about: he stays upright (the owner, 29 Nov 2026: \"remove pip doing rotation\")")
    func heldUpright() {
        let frames = stride(from: 0.0, through: 3, by: 1.0 / 30).map {
            PipCarry.held(feetX: 900, feetY: 800, facesLeft: false, time: $0)
        }
        #expect(frames.allSatisfy { $0.pose.turn == 0 })
    }

    @Test("Held still under a finger he doesn't freeze: he wriggles and his tail swishes, as well as kicking")
    func heldWriggles() {
        let frames = stride(from: 0.0, through: 2, by: 1.0 / 30).map {
            PipCarry.held(feetX: 900, feetY: 800, facesLeft: false, time: $0).pose
        }
        let stretches = frames.map(\.stretchY)
        #expect(stretches.max()! - stretches.min()! > 0.03)
        let tails = frames.map(\.body.tail)
        #expect(tails.max()! - tails.min()! > 0.06)
        #expect(frames.contains { $0.body.farEar > 0.05 })
    }

    // MARK: Let go

    @Test("Wherever he's let go, he starts there and ends at his spot, standing as the picture has him")
    func everyReturnEndsHome() {
        for drop in drops {
            let plan = PipCarry.Return(x: drop.x, y: drop.y, facesLeft: false)
            let start = plan.feet(at: 0)
            #expect(abs(start.x - drop.x) < 1 && abs(start.y - drop.y) < 1, "starts at \(drop)")
            let end = plan.scene(at: plan.seconds)
            #expect(end.pose == .rest, "ends at the stand from \(drop)")
            #expect(plan.scene(at: plan.seconds + 5).pose == .rest)
            #expect(plan.seconds > 0.5 && plan.seconds < 12, "\(plan.seconds) s from \(drop)")
        }
    }

    @Test("On the way he never jumps, and never steps off the grass's front edge")
    func smooth() {
        for drop in drops {
            let plan = PipCarry.Return(x: drop.x, y: drop.y, facesLeft: false)
            var last = plan.feet(at: 0)
            for t in stride(from: 1.0 / 60, through: plan.seconds, by: 1.0 / 60) {
                let now = plan.feet(at: t)
                #expect(hypot(now.x - last.x, now.y - last.y) < 60, "jump at \(t) s from \(drop)")
                #expect(now.y <= HomeGround.grassFront(x: now.x) + 1, "off the grass at \(t) s from \(drop)")
                last = now
            }
        }
    }

    @Test("Let go in the sky, he falls straight down first")
    func fallsFirst() {
        let plan = PipCarry.Return(x: 1600, y: 400, facesLeft: false)
        let early = plan.feet(at: 0.3)
        #expect(abs(early.x - 1600) < 1)
        #expect(early.y > 400 && early.y < HomeGround.landing(x: 1600))
        #expect(plan.scene(at: 0.3).pose.feet == PipFeet.tucked)
    }

    @Test("Let go on the grass, he's down at once")
    func onTheGrass() {
        let plan = PipCarry.Return(x: 900, y: 2120, facesLeft: false)
        #expect(abs(plan.feet(at: 0.1).y - 2120) < 2)
    }

    @Test("Let go in the maple, he climbs down the trunk to above the van's back door and leaps down in front of it")
    func climbsDown() {
        let plan = PipCarry.Return(x: 250, y: 600, facesLeft: false)
        let path = stride(from: 0.0, through: plan.seconds, by: 1.0 / 60).map { plan.feet(at: $0) }
        let trunkFoot = HomeGround.trunkLine.last!
        #expect(path.contains { hypot($0.x - trunkFoot.x, $0.y - trunkFoot.y) < 12 })
        #expect(path.contains { hypot($0.x - HomeGround.leapTo.x, $0.y - HomeGround.leapTo.y) < 12 })
        // Down the trunk, never back up it.
        let onTrunk = path.filter { $0.y > HomeGround.trunkLine.first!.y && $0.y < trunkFoot.y + 1 && $0.x < 600 }
        for (a, b) in zip(onTrunk, onTrunk.dropFirst()) { #expect(b.y >= a.y - 0.5) }
    }

    @Test("Let go over the van's floor inside, he drops onto it and walks to his spot, never out onto the grass")
    func insideTheVan() {
        let plan = PipCarry.Return(x: 1250, y: 1450, facesLeft: false)
        for t in stride(from: 0.0, through: plan.seconds, by: 1.0 / 60) {
            #expect(plan.feet(at: t).y <= HomeGround.floor(x: plan.feet(at: t).x) + 1)
        }
        #expect(plan.seconds < 2.5)
    }

    @Test("He rushes: his feet step quickly on the run")
    func rushes() {
        let plan = PipCarry.Return(x: 400, y: HomeGround.landing(x: 400), facesLeft: false)
        let feet = stride(from: 0.4, through: 2.0, by: 1.0 / 60).map { plan.scene(at: $0).pose.feet }
        let steps = zip(feet, feet.dropFirst()).filter { $0.near.tilt < 0.02 && $1.near.tilt >= 0.02 }.count
        #expect(steps >= 4)
    }

    @Test("The bunting under the leaves is open air: let go there, he falls")
    func buntingIsOpen() {
        #expect(HomeGround.region(x: 650, y: 620) == .open)
        #expect(HomeGround.region(x: 760, y: 700) == .open)
    }

    @Test("Climbing down, he's in the maple's leaves or on its trunk all the way, never in open air")
    func climbsThroughTheMaple() {
        for drop in drops where HomeGround.region(x: drop.x, y: drop.y) == .maple {
            let plan = PipCarry.Return(x: drop.x, y: drop.y, facesLeft: false)
            let foot = HomeGround.trunkLine.last!
            for t in stride(from: 0.0, through: plan.seconds, by: 1.0 / 60) {
                let feet = plan.feet(at: t)
                // From the trunk's foot he leaps.
                if feet.y >= foot.y - 1 { break }
                #expect(HomeGround.region(x: feet.x, y: feet.y) == .maple, "in the air at \(feet), \(t) s from \(drop)")
            }
        }
    }

    @Test("Grabbed in the middle of an act, he keeps facing the way he was, at the size he was, and grows back gently")
    func grabbedMidAct() {
        for act in PipAct.allCases {
            for t in stride(from: 0.2, to: act.seconds, by: 0.37) {
                let before = act.scene(at: t).pose
                var stage = PipStage()
                stage.play(act, at: 0, cuttingIn: true)
                stage.hold(at: t, feetX: before.x, feetY: before.y - before.lift, velocityX: 0)
                let held = stage.scene(at: t).pose
                #expect(held.facesLeft == before.facesLeft, "\(act) at \(t)")
                #expect(abs(held.size - before.size) < 0.01, "\(act) at \(t)")
                #expect(abs(stage.scene(at: t + 1).pose.size - 1) < 0.02, "\(act) at \(t)")
            }
        }
    }

    @Test("Facing left, his tail is on his right: a touch on it is on him, and one in front of his nose isn't")
    func mirroredTouch() {
        var pose = PipHomePose(x: 1000, y: 2000)
        pose.facesLeft = true
        #expect(pose.contains(x: 1130, y: 1900))
        #expect(!pose.contains(x: 870, y: 1900))
        pose.facesLeft = false
        #expect(pose.contains(x: 870, y: 1900))
        #expect(!pose.contains(x: 1130, y: 1900))
    }

    // MARK: On the stage

    @Test("Picked up, he leaves whatever he was doing; let go, he comes home; then he's himself again")
    func stage() {
        var stage = PipStage()
        stage.play(.nap, at: 10)
        stage.hold(at: 11, feetX: 700, feetY: 900, velocityX: 0)
        #expect(stage.isHeld)
        #expect(stage.isBusy(at: 11.5))
        let held = stage.scene(at: 11.5)
        #expect(abs(held.pose.y - held.pose.lift - 900) < 1e-9)
        stage.drop(at: 12, feetX: 700, feetY: 900)
        #expect(!stage.isHeld)
        #expect(stage.isBusy(at: 12.5))
        let plan = PipCarry.Return(x: 700, y: 900, facesLeft: false)
        #expect(!stage.isBusy(at: 12 + plan.seconds + 0.01))
        #expect(stage.scene(at: 12 + plan.seconds + 0.01).pose.x == PipHome.standX)
        // A tap on the way home doesn't stop him.
        var tapped = stage
        tapped.tapped(at: 12.5)
        #expect(tapped.scene(at: 12.5) == stage.scene(at: 12.5))
    }

    @Test("Grabbed again on his way home, he's back under your finger")
    func regrab() {
        var stage = PipStage()
        stage.hold(at: 0, feetX: 1600, feetY: 400, velocityX: 0)
        stage.drop(at: 0.1, feetX: 1600, feetY: 400)
        stage.hold(at: 0.8, feetX: 1000, feetY: 600, velocityX: 0)
        let scene = stage.scene(at: 0.9)
        #expect(abs(scene.pose.x - 1000) < 1e-9)
        #expect(abs(scene.pose.y - scene.pose.lift - 600) < 1e-9)
    }
}
