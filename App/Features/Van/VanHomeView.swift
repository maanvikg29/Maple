import Combine
import MapleCore
import MapleDesign
import SwiftUI

/// Home: the van under the maple (the concept picture itself), a welcome, the time, what is waiting, and the timer's
/// button (syrup van design §5.1). Everything is done from here: the pot on the stove cooks a leaf, and the round
/// buttons beside the timer's open the study record and the machines.
///
/// Pip is alive in the picture (`PipStage`). He breathes, looks about and blinks, and now and then he does something of
/// his own. A tap on him makes him hop; a touch near him, or a leaf falling past, catches his eye; cooking and a
/// finished session make him dance. In the evening his face is sleepier. While a session runs he keeps to his place.
/// With Reduce Motion he keeps still and only his face answers, fading softly: a smile for 1.5 s when he is tapped,
/// and sleepy in the evening (spec `2026-11-30-pip-alive-design.md` §2.9).
struct VanHomeView: View {
    let model: VanHomeModel
    let now: Date
    let streak: Int
    /// The zzz, from wind-down start until morning: it opens "Rest your apps until 7:00 AM" (`EveningSessionSheet`).
    let evening: (() -> Void)?
    /// How many leaves have been cooked from here: each one is a light tap in the hand, and a dance from Pip.
    let cooked: Int
    /// How many finished sessions Pip has come home from while this view has been up: each one is a dance.
    let cheers: Int
    /// How far through the running session, 0 to 1; nil when none runs. While one runs Pip is up in the maple with his
    /// basket, filling it.
    let inMaple: Double?
    /// A session runs (an evening's too, during which he stays at his spot): he does nothing of his own, and can't be
    /// picked up.
    let isSessionRunning: Bool
    /// The clock is in the evening, wind-down or the night (`NowPhase.isEvening`): his idle faces are sleepier.
    let isEvening: Bool
    let onEnter: () -> Void
    let onCook: () -> Void
    let onMachines: () -> Void
    let onHistory: () -> Void
    let onProfile: () -> Void
    let onStreak: () -> Void
    /// Today's saved time, under the clock, opens Saved today (focus spec §5.9).
    let onSavedToday: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.locale) private var locale
    /// How the picture is being looked at: pinched in, dragged about.
    @State private var view = VanView.fit
    /// Where it was when the fingers came down.
    /// The gesture's base and the fingers' last pinch and drag while looking (`VanView.following`).
    @State private var held: Looking?
    /// What Pip is doing.
    @State private var pip = PipStage()
    /// DEBUG `-MapleDemoPip <act>:<seconds>`: one frame of him, held.
    @State private var heldPip: PipScene?
    /// DEBUG `-MapleDemoAmbience <seconds>`: the picture's movement held at that moment.
    @State private var heldAmbience: Double?
    /// When home came up: the picture's movement counts from here.
    @State private var appeared = Date()
    /// Under a full-screen cover (the reveal) nothing here is seen (`HomeView`).
    @Environment(\.treeScenesPaused) private var isCovered
    @State private var isLowPower = ProcessInfo.processInfo.isLowPowerModeEnabled

    /// The picture holds its frame where the old maple's scenes did (spec §4.9): under a cover, and in Low Power Mode,
    /// where 60 frames a second for as long as home is open isn't worth the battery.
    private var holdsStill: Bool { isCovered || isLowPower }

    /// He does things of his own, can be tapped, and picked up.
    /// Not in Low Power Mode either, where the picture holds still and couldn't show him getting home.
    private var pipPlays: Bool { !reduceMotion && !holdsStill && !isSessionRunning && heldPip == nil }

    /// With Reduce Motion he can't hop, but a tap on him still makes him smile.
    private var pipSmiles: Bool { reduceMotion && !isCovered && !isSessionRunning && heldPip == nil }

    /// With Reduce Motion, when his face next fades from one to another (or is fading now): the picture is drawn only
    /// for that.
    private var stillFade: Range<Double>? { reduceMotion && !isCovered ? pip.nextStillFade(after: Self.moment()) : nil }
    @State private var isStillFading = false

    /// The gesture's base view (`VanView.following`), and the pinch and the drag so far, each from its own start.
    private struct Looking: Equatable {
        var base: VanView
        var magnification: Double
        var around: CGPoint?
        var translation: CGSize
    }

    /// What a drag is doing, decided as it starts: moving the picture about, or carrying Pip, his feet this far from the
    /// finger (in the picture's pixels).
    private enum Dragging: Equatable {
        case looking
        case carrying(dx: Double, dy: Double)
    }

    @State private var dragging: Dragging?
    /// A finger is down: the system resets this when it cancels a drag (a call, a cover over home), which never ends it.
    @GestureState private var touching = false
    /// Where a carried Pip's feet are now.
    @State private var carriedFeet: HomePoint?

    private static func moment() -> Double { Date().timeIntervalSinceReferenceDate }

    var body: some View {
        ZStack {
            // The picture is the concept art itself, untouched: its full width at the top of the screen, and its own
            // sky colour carrying on below it, where the words are. It can be pinched closer and dragged about.
            GeometryReader { proxy in
                let canvas = VanCanvas.home
                let scale = canvas.scale(width: proxy.size.width, height: proxy.size.height)
                let length = { (value: Double) in value * scale }
                let shown = view.shown(width: proxy.size.width, height: proxy.size.height)
                ZStack {
                    // The picture, alive: its smoke, flags, fire, lights and cat, Pip, and the maple's leaves coming
                    // down over everything. With Reduce Motion the picture is as it is, and Pip with it, except his
                    // face, which fades as it changes: the picture runs only for the fade, and the timeline's date is
                    // old when it holds, so the moment is now.
                    TimelineView(
                        .animation(minimumInterval: 1.0 / 60, paused: reduceMotion ? !isStillFading : heldPip != nil || holdsStill)
                    ) { timeline in
                        VanHomeScene(
                            size: proxy.size, ambience: reduceMotion ? nil : heldAmbience ?? timeline.date.timeIntervalSince(appeared),
                            pip: heldPip ?? shownPip(at: timeline.date),
                            inMaple: inMaple
                        )
                    }
                    // For VoiceOver, which can't tap a place in a picture: the pot and Pip. (The timer and the machines
                    // have their own buttons below.)
                    spoken(
                        "Cooking pot", hint: model.potSpokenHint,
                        width: length(210), height: length(180), action: onCook
                    )
                    .position(canvas.point(764, 1220, in: proxy.size))
                    if pipPlays || pipSmiles {
                        spoken("Pip", hint: pipPlays ? "Makes him hop" : "Makes him smile", width: length(220), height: length(260), action: tapPip)
                            .position(canvas.point(PipHome.standX - 25, PipHome.standY - 125, in: proxy.size))
                    }
                }
                .frame(width: proxy.size.width, height: proxy.size.height)
                // A tap is a place in the picture, wherever the picture has been moved to.
                .contentShape(Rectangle())
                .gesture(SpatialTapGesture().onEnded { tap in
                    let at = canvas.source(x: tap.location.x, y: tap.location.y, width: proxy.size.width, height: proxy.size.height)
                    tapPicture(at: HomePoint(at.x, at.y))
                })
                .scaleEffect(shown.zoom)
                .offset(x: shown.x, y: shown.y)
                .frame(width: proxy.size.width, height: proxy.size.height)
                .clipped()
                .contentShape(Rectangle())
                .gesture(looking(in: proxy.size, canvas: canvas))
                .onChange(of: touching) { _, down in
                    if !down { finishDragging(in: proxy.size) }
                }
                .sensoryFeedback(.impact(weight: .light), trigger: cooked)
                #if DEBUG
                // At each size, not as it appears: home is first laid out much smaller than the screen.
                .onChange(of: proxy.size, initial: true) { _, size in showDemoZoom(in: size, canvas: canvas) }
                #endif
            }
            .ignoresSafeArea()
            VanStatusShade()
            words
        }
        .onReceive(NotificationCenter.default.publisher(for: .NSProcessInfoPowerStateDidChange).receive(on: DispatchQueue.main)) { _ in
            isLowPower = ProcessInfo.processInfo.isLowPowerModeEnabled
        }
        // Syrup cooked, or home from a finished session: a happy dance, unless he is in the middle of something.
        .onChange(of: cooked) { _, _ in
            if pipPlays { pip.play(.dance, at: Self.moment() + 0.15) }
        }
        .onChange(of: cheers) { _, _ in
            if pipPlays { pip.play(.dance, at: Self.moment() + 0.7) }
        }
        // Now and then, something of his own.
        .task(id: pipPlays) {
            guard pipPlays else { return }
            var last: PipAct?
            while !Task.isCancelled {
                let next = PipDirector.next(after: last, roll: UInt64.random(in: .min ... .max))
                try? await Task.sleep(for: .seconds(next.wait))
                guard !Task.isCancelled else { return }
                let moment = Self.moment()
                guard !pip.isBusy(at: moment) else { continue }
                pip.play(next.act, at: moment)
                last = next.act
                try? await Task.sleep(for: .seconds(next.act.seconds))
            }
        }
        .task(id: stillFade) {
            isStillFading = false
            guard let fade = stillFade else { return }
            try? await Task.sleep(for: .seconds(max(0, fade.lowerBound - Self.moment())))
            guard !Task.isCancelled else { return }
            isStillFading = true
            // A moment past its end, so the last frame drawn has the new face whole.
            try? await Task.sleep(for: .seconds(max(0, fade.upperBound - Self.moment()) + 0.05))
            guard !Task.isCancelled else { return }
            isStillFading = false
        }
        .onChange(of: inMaple == nil) { pip.ambienceStart = leavesStart }
        .onChange(of: isEvening) { _, isEvening in pip.setEvening(isEvening, at: Self.moment()) }
        .onAppear {
            // Before the first frame, so home opened in the evening never shows the day's Pip. The picture's leaves
            // count from `appeared`, however long home is covered or away.
            pip.homeOpens(at: Self.moment(), evening: isEvening, ambienceStart: leavesStart)
            #if DEBUG
            showDemoPip()
            #endif
        }
    }

    /// When the picture's falling leaves started, for him to watch them; nil while he is up in the maple, since he
    /// looks at them from his spot by the ladle.
    private var leavesStart: Double? { inMaple == nil ? appeared.timeIntervalSinceReferenceDate : nil }

    /// The frame of him to draw. In Low Power Mode the picture holds one frame, so he stands as he is drawn: any other
    /// moment could be held with his eyes shut, or half way through something.
    private func shownPip(at date: Date) -> PipScene {
        if reduceMotion { return pip.scene(at: Self.moment(), still: true) }
        return isLowPower ? .rest : pip.scene(at: date.timeIntervalSinceReferenceDate)
    }

    /// A tap on Pip: he hops, or with Reduce Motion he smiles.
    private func tapPip() {
        pip.tapped(at: Self.moment(), still: reduceMotion)
    }

    /// A tap at `spot` in the picture. Pip comes first, wherever he has got to: he can stand in front of the pot. A tap
    /// anywhere else catches his eye if it is near him, and the pot and the boiler open. Only those two: the timer has
    /// its own button, so a stray tap never opens it.
    private func tapPicture(at spot: HomePoint) {
        let moment = Self.moment()
        if pipPlays || pipSmiles, pip.scene(at: moment, still: reduceMotion).pose.contains(x: spot.x, y: spot.y) {
            tapPip()
            return
        }
        if pipPlays { pip.touched(at: moment, x: spot.x, y: spot.y) }
        switch VanHomeTarget.at(x: spot.x, y: spot.y) {
        case .pot: onCook()
        case .machines: onMachines()
        case nil: break
        }
    }

    #if DEBUG
    /// `-MapleDemoPip <act>` plays that act a second after home opens; `<act>:<seconds>` holds its frame that far in.
    /// `idle:<seconds>` holds a frame of him just standing. `-MapleDemoDrop <x>,<y>` picks him up a second after home
    /// opens, carries him to that place in the picture, and lets him go there. `-MapleDemoTap <x>,<y>` taps that place in
    /// the picture three seconds after home opens; `<x>,<y>@<seconds>` taps it then, and several, a space apart, each in
    /// their turn.
    private func showDemoPip() {
        heldAmbience = UserDefaults.standard.string(forKey: "MapleDemoAmbience").flatMap(Double.init)
        // A held picture has no falling leaves for him to look at.
        if heldAmbience != nil { pip.ambienceStart = nil }
        for tap in (UserDefaults.standard.string(forKey: "MapleDemoTap") ?? "").split(separator: " ") {
            let numbers = tap.split(whereSeparator: { ",@".contains($0) }).compactMap { Double($0) }
            guard numbers.count >= 2 else { continue }
            Task {
                try? await Task.sleep(for: .seconds(numbers.count > 2 ? numbers[2] : 3))
                tapPicture(at: HomePoint(numbers[0], numbers[1]))
            }
        }
        if let drop = UserDefaults.standard.string(forKey: "MapleDemoDrop") {
            let numbers = drop.split(separator: ",").compactMap { Double($0.trimmingCharacters(in: .whitespaces)) }
            if numbers.count == 2 {
                Task { await demoCarry(to: HomePoint(numbers[0], numbers[1])) }
            }
        }
        guard let value = UserDefaults.standard.string(forKey: "MapleDemoPip") else { return }
        let parts = value.split(separator: ":").map(String.init)
        let seconds = parts.count > 1 ? Double(parts[1]) : nil
        if parts.first == "idle" {
            heldPip = PipScene(pose: PipIdle.pose(at: seconds ?? 0))
        } else if let act = parts.first.flatMap(PipAct.init(rawValue:)) {
            if let seconds {
                heldPip = act.scene(at: seconds)
            } else {
                pip.play(act, at: Self.moment() + 1, cuttingIn: true)
            }
        }
    }

    /// `-MapleDemoZoom <zoom>` opens home pinched in that far (up to `VanView.maxZoom`) about Pip at his spot, where
    /// two fingers would leave it: never past the picture's edge.
    private func showDemoZoom(in size: CGSize, canvas: VanCanvas) {
        guard let zoom = UserDefaults.standard.string(forKey: "MapleDemoZoom").flatMap(Double.init), zoom > 1 else { return }
        let middle = canvas.point(x: PipHome.standX, y: PipHome.standY - 135, width: size.width, height: size.height)
        view = VanView.fit
            .zoomed(by: zoom, aroundX: middle.x, y: middle.y, width: size.width, height: size.height)
            .settled(width: size.width, height: size.height)
    }

    private func demoCarry(to target: HomePoint) async {
        try? await Task.sleep(for: .seconds(1))
        let steps = 40
        for index in 0 ... steps {
            let u = Double(index) / Double(steps)
            let x = PipHome.standX + (target.x - PipHome.standX) * u
            let y = PipHome.standY - 30 + (target.y - PipHome.standY + 30) * u
            pip.hold(at: Self.moment(), feetX: x, feetY: y, velocityX: (target.x - PipHome.standX) / 0.8)
            try? await Task.sleep(for: .seconds(0.8 / Double(steps)))
        }
        pip.hold(at: Self.moment(), feetX: target.x, feetY: target.y, velocityX: 0)
        try? await Task.sleep(for: .seconds(0.6))
        pip.drop(at: Self.moment(), feetX: target.x, feetY: target.y)
    }
    #endif

    /// A place on the screen as a place in the picture, wherever the picture has been zoomed and moved to.
    private func pictureSpot(_ location: CGPoint, in size: CGSize, canvas: VanCanvas) -> HomePoint {
        let shown = view.shown(width: size.width, height: size.height)
        let zoom = max(0.01, shown.zoom)
        let x = size.width / 2 + (location.x - size.width / 2 - shown.x) / zoom
        let y = size.height / 2 + (location.y - size.height / 2 - shown.y) / zoom
        let at = canvas.source(x: x, y: y, width: size.width, height: size.height)
        return HomePoint(at.x, at.y)
    }

    /// A drag that starts on Pip picks him up and carries him (his feet stay where they were under the finger); let
    /// go, he makes his way home. Any other drag moves the picture about; pinch to zoom about the fingers. Letting go
    /// settles the picture back inside its limits.
    private func looking(in size: CGSize, canvas: VanCanvas) -> some Gesture {
        MagnifyGesture()
            .simultaneously(with: DragGesture(minimumDistance: 8))
            .updating($touching) { _, down, _ in down = true }
            .onChanged { value in
                let moment = Self.moment()
                if dragging == nil {
                    dragging = .looking
                    if value.first == nil, let drag = value.second, pipPlays {
                        let start = pictureSpot(drag.startLocation, in: size, canvas: canvas)
                        let pose = pip.scene(at: moment).pose
                        if pose.contains(x: start.x, y: start.y) {
                            dragging = .carrying(dx: pose.x - start.x, dy: pose.y - pose.lift - start.y)
                        } else {
                            // The finger that starts to move the picture catches his eye, once, where it came down.
                            pip.touched(at: moment, x: start.x, y: start.y)
                        }
                    }
                }
                if case let .carrying(dx, dy) = dragging {
                    guard let drag = value.second else { return }
                    let finger = pictureSpot(drag.location, in: size, canvas: canvas)
                    let feet = HomeGround.clamp(x: finger.x + dx, y: finger.y + dy)
                    let perPoint = 1 / max(0.0001, canvas.scale(width: size.width, height: size.height) * view.shown(width: size.width, height: size.height).zoom)
                    pip.hold(at: moment, feetX: feet.x, feetY: feet.y, velocityX: drag.velocity.width * perPoint)
                    carriedFeet = feet
                    return
                }
                // From the gesture's base, which gives way past an edge so turning back moves the picture at once.
                let last = held ?? Looking(base: view, magnification: 1, around: nil, translation: .zero)
                // A gesture that has stopped reporting (one finger lifted) changes nothing more.
                let magnification = value.first.map { Double($0.magnification) } ?? last.magnification
                let translation = value.second?.translation ?? last.translation
                let around = value.first?.startLocation ?? last.around ?? CGPoint(x: size.width / 2, y: size.height / 2)
                let next = VanView.following(
                    last.base, magnification: magnification, aroundX: around.x, y: around.y,
                    movedX: translation.width, y: translation.height, width: size.width, height: size.height
                )
                held = Looking(base: next.base, magnification: magnification, around: around, translation: translation)
                view = next.view
            }
            .onEnded { _ in finishDragging(in: size) }
    }

    /// The fingers lifted, or the system cancelled the drag: a carried Pip is let go, and the picture settles. Once.
    private func finishDragging(in size: CGSize) {
        guard dragging != nil || held != nil else { return }
        defer { dragging = nil }
        if case .carrying = dragging {
            if let feet = carriedFeet { pip.drop(at: Self.moment(), feetX: feet.x, feetY: feet.y) }
            carriedFeet = nil
            return
        }
        held = nil
        let rest = view.settled(width: size.width, height: size.height)
        if reduceMotion {
            view = rest
        } else {
            withAnimation(.spring(response: 0.35, dampingFraction: 0.85)) { view = rest }
        }
    }

    /// A place in the picture that VoiceOver can find and press. Touches go to the picture's own tap, not to this.
    private func spoken(_ label: String, hint: String, width: CGFloat, height: CGFloat, action: @escaping () -> Void) -> some View {
        Color.clear
            .frame(width: max(44, width), height: max(44, height))
            .allowsHitTesting(false)
            .accessibilityElement()
            .accessibilityLabel(label)
            .accessibilityHint(hint)
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { action() }
    }

    private var words: some View {
        ZStack {
            // One row when it fits, tighter when the numbers are long; at large text sizes the counters go above the
            // buttons.
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 10) {
                    counters(compact: false)
                    Spacer(minLength: 0)
                    profile(size: 50)
                }
                HStack(spacing: 6) {
                    counters(compact: true)
                    Spacer(minLength: 0)
                    profile(size: 44)
                }
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 8) {
                        Spacer(minLength: 0)
                        profile(size: 44)
                    }
                    counters(compact: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.horizontal, 14)
            .padding(.top, 8)
            .frame(maxHeight: .infinity, alignment: .top)
            GeometryReader { proxy in
                // Where the picture's grass ends, below this view's top: the welcome sits in the middle of the sky
                // colour between there and the button.
                // The canvas is centred on the screen, so on short phones its top sits above the screen's: ask it
                // where the line is rather than scaling from the top.
                let insets = proxy.safeAreaInsets
                let screen = CGSize(width: proxy.size.width, height: proxy.size.height + insets.top + insets.bottom)
                let grassEnds = max(0, VanCanvas.home.point(0, VanHomeView.grassEnds, in: screen).y - insets.top)
                VStack(spacing: 0) {
                    Spacer(minLength: 0)
                    // Zoomed in, the picture is under these words: they step aside until it is back.
                    // On short phones the lines below the time go first, the pot's hint before the saved minutes.
                    ViewThatFits(in: .vertical) {
                        welcome(hint: true, saved: true)
                        welcome(hint: false, saved: true)
                        welcome(hint: false, saved: false)
                    }
                        .opacity(view.isFit ? 1 : 0)
                        .animation(.easeInOut(duration: 0.2), value: view.isFit)
                        .accessibilityHidden(!view.isFit)
                    Spacer(minLength: 0)
                    enter
                }
                .padding(.top, grassEnds)
                .frame(maxWidth: .infinity)
            }
        }
        .vanChrome()
    }

    /// The bottom of the grass in the picture, in its own pixels.
    private static let grassEnds = 2150.0

    private func welcome(hint showsHint: Bool, saved showsSaved: Bool) -> some View {
        VStack(spacing: 0) {
            Text(model.greeting)
                .font(.system(.title3, design: .rounded).weight(.bold))
            Text(now, format: .dateTime.hour().minute())
                .font(.system(size: 56, weight: .heavy, design: .rounded))
                .minimumScaleFactor(0.6)
                .lineLimit(1)
            if showsSaved, let saved = model.savedToday, let minutes = model.savedTodayMinutes {
                Button(action: onSavedToday) {
                    HStack(spacing: 4) {
                        Text(saved)
                        Image(systemName: "chevron.right")
                            .font(.system(.caption, design: .rounded).weight(.heavy))
                            .opacity(0.6)
                    }
                    .font(.system(.subheadline, design: .rounded).weight(.heavy))
                    .padding(.bottom, 4)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("\(FocusTimeText.spokenLength(minutes: minutes, locale: locale)) saved today")
                .accessibilityHint(FocusSheetCopy.savedTodayHint)
            }
            if !model.status.isEmpty {
                Text(model.status)
                    .font(.system(.subheadline, design: .rounded).weight(.semibold))
                    .multilineTextAlignment(.center)
            }
            if showsHint, let hint = model.potHint {
                Text(hint)
                    .font(.system(.footnote, design: .rounded).weight(.semibold))
                    .multilineTextAlignment(.center)
                    .opacity(0.7)
                    .padding(.top, 2)
            }
        }
        .foregroundStyle(VanPalette.outline)
        .padding(.horizontal, 24)
    }

    /// Home's big buttons along the bottom, drawn things rather than words (the owner, 28 Nov 2026: "increase the size
    /// of the buttons down and instead set the timer add a clock and return to wind down we add zzz"): the study
    /// record's notebook, the timer's clock on a wooden sign in the middle, and the machines' tools; in the evening,
    /// wind-down's moon and Zs above the tools.
    private var enter: some View {
        HStack(alignment: .bottom, spacing: 0) {
            pictureButton("VanIconRecord", label: "Study record", size: 66, action: onHistory)
            Spacer(minLength: 8)
            Button(action: onEnter) {
                VanIcon(name: "VanIconClock", size: 88)
                    .padding(.horizontal, 30)
                    .padding(.vertical, 12)
                    .background { VanBoard() }
                    .contentShape(Rectangle())
            }
            .buttonStyle(VanPressStyle())
            .accessibilityLabel(model.enterTitle)
            .accessibilityHint(model.enterHint)
            Spacer(minLength: 8)
            VStack(spacing: 8) {
                if let evening {
                    pictureButton("VanIconSleep", label: EveningSession.spokenButton, size: 58, action: evening)
                        .transition(.scale.combined(with: .opacity))
                }
                pictureButton("VanIconTools", label: "Machines", size: 66, action: onMachines)
            }
        }
        .padding(.horizontal, 22)
        .padding(.bottom, 14)
    }

    @ViewBuilder
    private func counters(compact: Bool) -> some View {
        if let leaves = model.leavesText { VanCounter(value: leaves, icon: "VanIconBasket", label: "leaves", compact: compact, spoken: model.leavesSpoken) }
        if let syrup = model.syrupText { VanCounter(value: syrup, icon: "VanIconJug", label: "bottles of syrup", compact: compact, spoken: model.syrupSpoken) }
        if streak >= 2 {
            Button(action: onStreak) { VanCounter(value: "\(streak)", icon: "VanIconFire", label: "day streak", compact: compact) }
                .buttonStyle(VanPressStyle())
        }
    }

    /// Pip's face, on its own at the top right: the profile and settings.
    private func profile(size: CGFloat) -> some View {
        Button(action: onProfile) {
            VanMedallion(name: "VanIconPip", size: size)
                .contentShape(Circle())
        }
        .buttonStyle(VanPressStyle())
        .accessibilityLabel("Profile and settings")
    }

    /// A drawn thing standing on its own as a button, like the things in the picture.
    private func pictureButton(_ icon: String, label: String, size: CGFloat, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VanIcon(name: icon, size: size)
                .frame(width: max(44, size), height: max(44, size))
                .contentShape(Rectangle())
        }
        .buttonStyle(VanPressStyle())
        .accessibilityLabel(label)
    }
}

/// A drawn button pressed: it sinks a little, as a thing pushed with a finger.
struct VanPressStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.93 : 1)
            .opacity(configuration.isPressed && reduceMotion ? 0.7 : 1)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}
