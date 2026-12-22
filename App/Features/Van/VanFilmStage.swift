import MapleCore
import MapleDesign
import MapleServices
import SwiftUI

/// Home's picture, its moving parts and Pip, drawn at its fit: home itself (`VanHomeView`) and Pip's films
/// (`VanFilmStage`) both draw it.
struct VanHomeScene: View {
    let size: CGSize
    /// Seconds into the picture's movement (smoke, flags, fire, lights, cat, falling leaves); nil holds it still.
    let ambience: Double?
    let pip: PipScene
    /// A session is running: Pip is up in the maple (`VanPipLayer.inMaple`).
    var inMaple: Double?
    /// Pip is away in a film, and whether his basket waits on the bench.
    var away = false
    var basketOnBench = true
    /// A film: his basket waits on the bench turned as he takes it and sets it down (`VanPipLayer.benchFacesLeft`).
    var benchFacesLeft = false

    var body: some View {
        let canvas = VanCanvas.home
        let scale = canvas.scale(width: size.width, height: size.height)
        ZStack {
            VanPalette.sky
            Image("VanHomePicture")
                .resizable()
                .frame(width: canvas.width * scale, height: VanCanvas.homePictureHeight * scale)
                .position(canvas.point(canvas.width / 2, VanCanvas.homePictureHeight / 2, in: size))
                .accessibilityHidden(true)
            if let ambience {
                VanAmbientLayer(part: .behind, time: ambience, canvas: canvas, size: size)
            }
            VanPipLayer(scene: pip, canvas: canvas, size: size, inMaple: inMaple, away: away, basketOnBench: basketOnBench, benchFacesLeft: benchFacesLeft)
            if let ambience {
                VanAmbientLayer(part: .front, time: ambience, canvas: canvas, size: size)
            }
        }
        .frame(width: size.width, height: size.height)
    }
}

/// One frame of one of Pip's films (`VanFilmFrame`), through its camera: the maple's scene underneath, home's picture
/// over it fading out as the scenes melt into each other (their canopies are the same pixels), and the leaf counter.
struct VanFilmStage: View {
    let film: VanFilm
    /// Seconds into the film: the clouds, the lights and the falling leaves.
    let time: Double
    /// How far through the session: the leaves in his basket once he is settled in the fork.
    var settledFraction = 0.0
    /// What showed before the film, for it to take Pip from.
    var join = VanFilmJoin(maple: nil)
    /// The leaf counter in the end film: the leaves before the session, and with its leaves tipped in.
    var leaves: (before: Int, after: Int)?
    /// Calm (`VanTreeSessionView`): no falling leaves in the maple, and its clouds stand still.
    var calm = false

    private static let spilt = ["VanLeafOrange", "VanLeafYellow", "VanLeafRed"]

    var body: some View {
        ZStack {
            GeometryReader { proxy in
                picture(film.frame(at: time, k: Self.k(proxy.size), joining: join), size: proxy.size)
            }
            .ignoresSafeArea()
            // Every frame comes from the film's own clock. An animation from outside, such as the session's words fading
            // in as he turns round in the fork, would otherwise ease his turn too, and he'd pass through edge-on.
            .transaction { $0.animation = nil }
            // The counter where home has it, under the status bar.
            if let leaves {
                GeometryReader { proxy in
                    let frame = film.frame(at: time, k: Self.k(proxy.size), joining: join)
                    let count = leaves.before + Int((frame.counter * Double(leaves.after - leaves.before)).rounded())
                    VanCounter(value: "\(count)", icon: "VanIconBasket", label: "leaves", compact: false, spoken: count == 1 ? "1 leaf" : nil)
                        .contentTransition(.numericText(value: Double(count)))
                        .animation(.snappy, value: count)
                        .opacity(1 - frame.dissolve)
                        .padding(.leading, 16)
                        .padding(.top, 8)
                }
            }
        }
    }

    private func picture(_ frame: VanFilmFrame, size: CGSize) -> some View {
        let homeScale = VanCanvas.home.scale(width: size.width, height: size.height)
        let camera = frame.camera
        return ZStack {
            VanPalette.sky
            if frame.dissolve > 0 {
                maple(frame, size: size)
                    .scaleEffect(camera.zoom / Self.k(size))
                    .offset(x: (600 - camera.x) * homeScale * camera.zoom, y: (1300 - camera.y) * homeScale * camera.zoom)
            }
            if frame.dissolve < 1 {
                VanHomeScene(
                    size: size, ambience: VanFilm.homeMovesFrom + time, pip: frame.home ?? .rest, away: frame.home == nil,
                    basketOnBench: frame.basketOnBench, benchFacesLeft: true
                )
                .scaleEffect(camera.zoom)
                .offset(x: (928 - camera.x) * homeScale * camera.zoom, y: (2018 - camera.y) * homeScale * camera.zoom)
                .opacity(1 - frame.dissolve)
            }
        }
        .frame(width: size.width, height: size.height)
        .clipped()
    }

    /// The maple scene's fit beside home's.
    static func k(_ size: CGSize) -> Double {
        let home = VanCanvas.home.scale(width: size.width, height: size.height)
        return home > 0 ? VanCanvas.tree.scale(width: size.width, height: size.height) / home : 1
    }

    /// The session's maple scene at its own fit, with Pip in it as the frame has him.
    private func maple(_ frame: VanFilmFrame, size: CGSize) -> some View {
        let canvas = VanCanvas.tree
        let scale = canvas.scale(width: size.width, height: size.height)
        let place = { (x: Double, y: Double) in canvas.point(VanTreePip.centreX + x, VanTreePip.centreY + y, in: size) }
        return ZStack {
            VanTreeLandscape(canvas: canvas, size: size, time: calm ? 0 : time)
            VanTreeLights(time: time, canvas: canvas, twinkles: !calm)
            if !calm {
                VanFallingLeaves(canvas: canvas, time: time, count: 13)
            }
            if let tumble = frame.tumble {
                // Dust where he and the basket landed, and the basket out of his paw, until he picks it up.
                ForEach(Array(PipFall.dust(at: tumble).enumerated()), id: \.offset) { _, puff in
                    Circle()
                        .fill(VanPalette.dust)
                        .frame(width: 2 * puff.radius * scale, height: 2 * puff.radius * scale)
                        .opacity(puff.opacity)
                        .position(place(puff.x, puff.y))
                }
                if let pail = frame.pail {
                    // As the session drew it, holding what hasn't spilt yet.
                    let left = PipFall.heapLeft(at: tumble, from: PipBasket.heap(fraction: settledFraction))
                    VanPipBasket(heap: left, unit: VanTreePip.width / PipSquare.width * scale)
                        .scaleEffect(x: 1 + (1 - pail.squash) * 0.5, y: pail.squash, anchor: VanTreePip.pailMiddle)
                        .rotationEffect(.radians(pail.turn), anchor: VanTreePip.pailMiddle)
                        .position(place(pail.x, pail.y))
                }
                if let pose = frame.fall {
                    // His paw holds the basket until it flies, then is empty, up in the air (`PipFall.pawOut`). He falls feet first and
                    // never turns over (`PipFall`), and squashes about his feet, as the films' maple Pip does.
                    VanTreePipFigure(
                        feet: pose.feet, heap: nil, body: pose.body, unit: VanTreePip.width / PipSquare.width * scale,
                        handOut: frame.treeHandOut
                    )
                    .scaleEffect(x: 1 + (1 - pose.squash) * 0.5, y: pose.squash, anchor: VanTreePip.feet)
                    .position(place(pose.x, pose.y))
                }
            }
            if let pip = frame.tree {
                treePip(pip, heap: frame.treeHeap, handOut: frame.treeHandOut, canvas: canvas, scale: scale, size: size)
            }
            if let tumble = frame.tumble {
                // The basket's leaves, out of its mouth, fluttering down and lying on the grass.
                ForEach(Array(PipFall.spill(at: tumble).enumerated()), id: \.offset) { _, leaf in
                    Image(Self.spilt[leaf.colour])
                        .resizable()
                        .scaledToFit()
                        .frame(width: 92 * leaf.size * scale)
                        .rotationEffect(.radians(leaf.turn))
                        .opacity(leaf.opacity)
                        .position(place(leaf.x, leaf.y))
                }
            }
        }
        .frame(width: size.width, height: size.height)
    }

    @ViewBuilder
    private func treePip(
        _ pose: TreePipPose, heap: Int?, handOut: Double?, canvas: VanCanvas, scale: Double, size: CGSize
    ) -> some View {
        if pose.settled {
            // The session's Pip, where its catches are: the start film hands him over there, and the end films take him.
            VanTreePipCollecting(fraction: settledFraction, time: pose.catchClock ?? 0, still: pose.catchClock == nil, scale: scale)
                .position(canvas.point(VanTreePip.centreX, VanTreePip.centreY, in: size))
        } else {
            let square = VanTreePip.width / PipSquare.width
            VanTreePipFigure(feet: pose.feet, heap: heap, body: pose.body, unit: square * scale, handOut: handOut)
                .scaleEffect(x: (pose.facesLeft ? -1 : 1) * (1 + (1 - pose.squash) * 0.5), y: pose.squash, anchor: VanTreePip.feet)
                .position(canvas.point(
                    pose.x + (0.5 - VanTreePip.feet.x) * VanTreePip.width, pose.y + (0.5 - VanTreePip.feet.y) * VanTreePip.height, in: size
                ))
        }
    }
}

/// Plays one of Pip's films once, full screen, and calls `onDone` at its end. A tap skips to its end.
struct VanFilmPlayer: View {
    let film: VanFilm
    var leaves: (before: Int, after: Int)?
    /// How far through the session the maple's Pip is; nil for none yet in the start film, and all of it in an end film.
    var settledFraction: Double?
    /// When the clock of the session's catches read 0, for an end film to take Pip from them; nil from a still Pip.
    var catchesFrom: Date?
    let onDone: () -> Void
    /// DEBUG `-MapleDemoFilm <film>:<seconds>`: one frame, held.
    var heldAt: Double?

    @Environment(CollectionStore.self) private var collection
    @Environment(\.mapleClock) private var clock
    @State private var began = Date()
    @State private var finished = false

    var body: some View {
        let isEvening = collection.phase(at: clock.now()).isEvening
        ZStack {
            TimelineView(.animation(minimumInterval: 1.0 / 60, paused: finished || heldAt != nil)) { timeline in
                let time = heldAt ?? (finished ? film.seconds : timeline.date.timeIntervalSince(began))
                VanFilmStage(
                    film: film, time: time, settledFraction: settledFraction ?? (film == .start ? 0 : 1),
                    join: VanFilmJoin(
                        maple: catchesFrom.map { began.timeIntervalSince($0) }, home: heldAt == nil ? began.timeIntervalSinceReferenceDate : nil,
                        evening: isEvening
                    ),
                    leaves: leaves
                )
            }
            VanStatusShade()
        }
        .contentShape(Rectangle())
        .onTapGesture(perform: finish)
        .accessibilityElement()
        .accessibilityLabel(Self.spoken(film))
        .accessibilityHint("Skips to the end")
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { finish() }
        .task {
            began = Date()
            guard heldAt == nil else { return }
            try? await Task.sleep(for: .seconds(film.seconds))
            finish()
        }
    }

    static func spoken(_ film: VanFilm) -> String {
        switch film {
        case .start: "Pip takes his basket from the bench and climbs the maple"
        case .end: "Pip climbs down with his full basket, tips the leaves into the big basket and goes home"
        case .endEarly: "Pip tumbles out of the maple, picks up his empty basket and walks home"
        }
    }

    private func finish() {
        guard !finished, heldAt == nil else { return }
        finished = true
        onDone()
    }
}
