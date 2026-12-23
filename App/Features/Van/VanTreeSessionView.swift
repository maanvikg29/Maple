import MapleCore
import MapleDesign
import MapleServices
import SwiftUI

/// A running session with the van: Pip up in the maple collecting leaves in his wicker basket, leaves coming down,
/// and the time left over the meadow (syrup van design §6.5).
///
/// The maple, Pip and the leaves are cut from the concept picture, pixel for pixel; the land round them and the basket
/// are drawn (`Scripts/art/concept/session_scene.py`). The leaves in the air and in the basket are a picture only:
/// the screen never shows how many leaves the session has earned, or how fast.
struct VanTreeSessionView: View {
    let title: String
    let subtitle: String?
    /// "24:10".
    let time: String
    /// "left of 50m".
    let caption: String
    /// What VoiceOver reads for the time.
    let spoken: String
    /// How far through the session, 0 to 1: Pip's basket fills with it.
    let progress: Double
    let endTitle: String
    let breakTitle: String?
    /// After 30 seconds without a touch the scene goes dim.
    let dimmed: Bool
    let onMinimise: () -> Void
    let onEnd: () -> Void
    let onBreak: () -> Void
    var controlsFocused: AccessibilityFocusState<Bool>.Binding
    /// When Pip's start film began (`VanFilm.start`): he takes his basket from the bench and climbs up here. Its words
    /// wait until he settles in the fork. Nil for no film.
    var filmBegan: Date?
    /// Told when the clock of Pip's catches read 0, and nil when he goes still: the film at the session's end takes him
    /// from there.
    var onCatches: (Date?) -> Void = { _ in }

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(CollectionStore.self) private var collection
    @Environment(\.mapleClock) private var clock
    @State private var start = Date()
    /// When the clock of Pip's catches read 0 (`PipBasket`).
    @State private var catchesFrom = Date()
    /// The film has played, or been skipped with a tap.
    @State private var filmOver = false
    /// Pip has settled in the fork (or the film was skipped): the words fade in.
    @State private var wordsIn = false
    /// Calm: only Pip moves (the owner, 28 Nov 2026: "a button for making everything less distractive which disables
    /// the leafs falling and ... just keeps pip moving"). Kept for the next session too.
    @AppStorage("MapleVanCalm") private var calm = false
    /// The clouds stand still while calm is on, and carry on from where they stood when it goes off: the seconds they
    /// have stood still so far, and since when they have been standing now.
    @State private var cloudsHeld = 0.0
    @State private var cloudsHeldSince: Date?

    private var motion: VanSessionMotion { .of(calm: calm, dimmed: dimmed, reduceMotion: reduceMotion) }

    var body: some View {
        // The start film takes him from home as home has him in the evening, or by day.
        let isEvening = filming && collection.phase(at: clock.now()).isEvening
        ZStack {
            VanPalette.sky.ignoresSafeArea()
            GeometryReader { proxy in
                let canvas = VanCanvas.tree
                let scale = canvas.scale(width: proxy.size.width, height: proxy.size.height)
                // The clouds drift, Pip breathes, blinks and catches leaves for his basket, and the string lights
                // twinkle; calm, only Pip; dimmed, all of it rests.
                TimelineView(.animation(minimumInterval: filming ? 1.0 / 60 : 1.0 / 30, paused: !motion.anything && !filming)) { timeline in
                    let time = reduceMotion ? 0 : timeline.date.timeIntervalSince(start)
                    if filming, let filmBegan, timeline.date.timeIntervalSince(filmBegan) < VanFilm.start.seconds {
                        let filmTime = max(0, timeline.date.timeIntervalSince(filmBegan))
                        VanFilmStage(
                            film: .start, time: filmTime, settledFraction: progress,
                            join: VanFilmJoin(home: filmBegan.timeIntervalSinceReferenceDate, evening: isEvening), calm: calm
                        )
                    } else {
                    let cloudTime = reduceMotion ? 0 : time - cloudsHeld - (cloudsHeldSince.map { timeline.date.timeIntervalSince($0) } ?? 0)
                    ZStack {
                        VanTreeLandscape(canvas: canvas, size: proxy.size, time: cloudTime)
                        VanTreeLights(time: time, canvas: canvas, twinkles: motion.lights)
                        // The leaves come down behind Pip, so none lands on his face. Calm, they go altogether, so
                        // none is left hanging in the air.
                        VanFallingLeaves(canvas: canvas, time: time, count: 13)
                            .opacity(motion.showsFallingLeaves ? 1 : 0)
                            .animation(.easeInOut(duration: 0.8), value: motion.showsFallingLeaves)
                        // After the start film his catches carry on from its clock, so he doesn't jump as the film gives
                        // way to the session.
                        VanTreePipCollecting(
                            fraction: progress, time: reduceMotion ? 0 : max(0, timeline.date.timeIntervalSince(catchesFrom)),
                            still: !motion.pip, scale: scale
                        )
                        .position(canvas.point(VanTreePip.centreX, VanTreePip.centreY, in: proxy.size))
                    }
                    }
                }
                .frame(width: proxy.size.width, height: proxy.size.height)
                .clipped()
            }
            .ignoresSafeArea()
            .accessibilityHidden(true)
            VanStatusShade()
            if dimmed {
                VanPalette.outline.opacity(0.45).ignoresSafeArea().allowsHitTesting(false)
            }
            if filming {
                // A tap anywhere skips to Pip settled in the fork.
                Color.clear
                    .contentShape(Rectangle())
                    .ignoresSafeArea()
                    .onTapGesture(perform: endFilm)
                    .accessibilityElement()
                    .accessibilityLabel(VanFilmPlayer.spoken(.start))
                    .accessibilityHint("Skips to the end")
                    .accessibilityAddTraits(.isButton)
                    .accessibilityAction { endFilm() }
            }
            words
                .opacity(showsWords ? 1 : 0)
                .allowsHitTesting(showsWords)
        }
        .animation(.easeInOut(duration: 0.6), value: dimmed)
        .onAppear {
            if calm { cloudsHeldSince = start }
        }
        .onChange(of: motion.pip ? catchesFrom : nil, initial: true) { _, from in onCatches(from) }
        .task(id: filmBegan) {
            guard let filmBegan, !filmOver else { return }
            // The film hands him over between catches, and they carry on from there.
            catchesFrom = filmBegan.addingTimeInterval(VanFilm.start.seconds - PipBasket.handOver)
            // The words fade in as he settles in the fork; then the scene is the session's own.
            let settles = 8.2 - Date().timeIntervalSince(filmBegan)
            if settles > 0 { try? await Task.sleep(for: .seconds(settles)) }
            guard !Task.isCancelled, !filmOver else { return }
            withAnimation(.easeInOut(duration: 0.8)) { wordsIn = true }
            try? await Task.sleep(for: .seconds(max(0, VanFilm.start.seconds - Date().timeIntervalSince(filmBegan))))
            filmOver = true
        }
        .onChange(of: calm) { _, isCalm in
            if isCalm {
                cloudsHeldSince = Date()
            } else if let since = cloudsHeldSince {
                cloudsHeld += Date().timeIntervalSince(since)
                cloudsHeldSince = nil
            }
        }
    }

    /// The words show at once without a film; with one, once Pip settles. (The film can be handed over a moment after
    /// this screen first appears, so this is worked out, not set on appearing.)
    private var showsWords: Bool {
        filmBegan == nil || wordsIn
    }

    /// Pip's start film is playing.
    private var filming: Bool {
        filmBegan != nil && !filmOver
    }

    private func endFilm() {
        filmOver = true
        // Skipped, the film leaves him where its end would have.
        catchesFrom = Date().addingTimeInterval(-PipBasket.handOver)
        withAnimation(.easeInOut(duration: 0.5)) { wordsIn = true }
    }

    private var words: some View {
        VStack(spacing: 0) {
            HStack(alignment: .top, spacing: 10) {
                Button(action: onMinimise) {
                    Image(systemName: "chevron.down")
                        .font(.system(.body, design: .rounded).weight(.heavy))
                        .foregroundStyle(VanPalette.outline)
                        .frame(width: 44, height: 44)
                        .vanInked(.ellipse, fill: VanPalette.cream)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Minimise")
                // One line, so the plate stays clear of Pip's ears.
                Text(title)
                    .font(.system(.subheadline, design: .rounded).weight(.heavy))
                    .lineLimit(1)
                    .foregroundStyle(VanPalette.outline)
                    .modifier(VanPlate(horizontal: 14))
                Spacer(minLength: 0)
                calmButton
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)
            Spacer(minLength: 0)
            VStack(spacing: -2) {
                Text(time)
                    .font(.system(size: 60, weight: .heavy, design: .rounded))
                    .monospacedDigit()
                    .minimumScaleFactor(0.6)
                    .lineLimit(1)
                Text(caption)
                    .font(.system(.subheadline, design: .rounded).weight(.bold))
                if let subtitle {
                    Text(subtitle)
                        .font(.system(.footnote, design: .rounded).weight(.semibold))
                        .opacity(0.7)
                        .padding(.top, 6)
                }
            }
            .foregroundStyle(VanPalette.outline)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text([spoken, subtitle].compactMap { $0 }.joined(separator: " ")))
            .padding(.bottom, 14)
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 10) { buttons }
                VStack(spacing: 8) { buttons }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 18)
        }
        .vanChrome()
    }

    /// Top right, over the sky: falling leaves when the scene is moving, a leaf lying still when it is calm.
    private var calmButton: some View {
        Button {
            calm.toggle()
        } label: {
            VanMedallion(
                name: calm ? "VanIconLeavesStill" : "VanIconLeavesFalling", size: 44, fill: calm ? VanPalette.goldLight : VanPalette.cream
            )
            .contentShape(Circle())
        }
        .buttonStyle(VanPressStyle())
        .accessibilityLabel("Calm")
        .accessibilityValue(calm ? "On" : "Off")
        .accessibilityHint(calm ? "Lets the leaves and clouds move again" : "Stops the leaves and clouds; Pip keeps going")
        .accessibilityAddTraits(.isToggle)
    }

    @ViewBuilder
    private var buttons: some View {
        if let breakTitle {
            plateButton(breakTitle, fill: VanPalette.cream, action: onBreak)
        }
        plateButton(endTitle, fill: VanPalette.cream, action: onEnd)
            .accessibilityFocused(controlsFocused)
    }

    private func plateButton(_ title: String, fill: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(.headline, design: .rounded).weight(.heavy))
                .foregroundStyle(VanPalette.outline)
                .lineLimit(1)
                .fixedSize()
                .modifier(VanPlate(fill: fill, horizontal: 22))
        }
        .buttonStyle(.plain)
    }
}

/// Leaves coming down from the canopy to the grass: the concept's own three leaves, placed by `FallingLeaves`, swinging
/// as they fall and carried by its gusts. With Reduce Motion they hang still.
struct VanFallingLeaves: View {
    let canvas: VanCanvas
    /// Seconds since the scene appeared.
    let time: Double
    var count = FallingLeaves.defaultCount

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private static let names = ["VanLeafOrange", "VanLeafYellow", "VanLeafRed"]
    /// In the canvas's own units: out of the canopy, down to the grass; a leaf is about this wide.
    private static let top = 620.0
    private static let bottom = 1720.0
    private static let leafWidth = 104.0

    var body: some View {
        let seconds = reduceMotion ? 4 : time
        Canvas { context, size in
            let scale = canvas.scale(width: size.width, height: size.height)
            let left = (size.width - canvas.width * scale) / 2
            let topEdge = (size.height - canvas.height * scale) / 2
            for leaf in FallingLeaves.leaves(at: seconds, count: count) {
                let image = context.resolve(Image(Self.names[leaf.colour]))
                let width = Self.leafWidth * leaf.size * scale
                let height = width * image.size.height / max(1, image.size.width)
                var drawing = context
                drawing.opacity = leaf.opacity
                drawing.translateBy(
                    x: left + leaf.x * canvas.width * scale,
                    y: topEdge + (Self.top + (Self.bottom - Self.top) * leaf.fall) * scale
                )
                drawing.rotate(by: .radians(leaf.turn))
                drawing.draw(image, in: CGRect(x: -width / 2, y: -height / 2, width: width, height: height))
            }
        }
        .allowsHitTesting(false)
    }
}

/// The string lights round the maple's trunk, twinkling: a soft glow over each bulb, drawn by Maple in the bulbs' own
/// colour (`VanAmbience.bulb`).
struct VanTreeLights: View {
    let time: Double
    let canvas: VanCanvas
    /// Calm: a steady glow.
    var twinkles = true

    /// The bulbs in the tree picture.
    private static let bulbs: [(x: Double, y: Double)] = [(238, 875), (295, 917), (370, 937), (442, 933)]

    var body: some View {
        Canvas { context, size in
            let scale = canvas.scale(width: size.width, height: size.height)
            var glow = context
            glow.blendMode = .screen
            for (index, bulb) in Self.bulbs.enumerated() {
                let middle = canvas.point(bulb.x, bulb.y, in: size)
                let radius = 48 * scale
                var drawing = glow
                drawing.opacity = twinkles ? 0.15 + 0.6 * VanAmbience.bulb(index, at: time) : 0.5
                let colour = Color(red: 1, green: 0.93, blue: 0.62)
                drawing.fill(
                    Path(ellipseIn: CGRect(x: middle.x - radius, y: middle.y - radius, width: 2 * radius, height: 2 * radius)),
                    with: .radialGradient(
                        Gradient(colors: [colour, colour.opacity(0.5), colour.opacity(0)]), center: middle, startRadius: 0,
                        endRadius: radius
                    )
                )
            }
        }
        .allowsHitTesting(false)
    }
}
