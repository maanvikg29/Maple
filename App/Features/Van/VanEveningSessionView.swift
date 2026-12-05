import MapleCore
import MapleDesign
import SwiftUI

/// The evening session with the van (no sleep in Maple, 28 Nov 2026): the maple at night, Pip asleep against its trunk
/// with Zs drifting up from him, and when the apps open again ("Until 7:00 AM", with the time left). There is no calm
/// switch, the scene being calm already, and no basket: the evening earns nothing.
///
/// The maple, its land and Pip are the concept pictures, unchanged; the night is a tint laid over them, with the string
/// lights glowing through it. With Reduce Motion the Zs stand still, as the rest of the van does; dimmed, they rest.
struct VanEveningSessionView: View {
    /// The session's end, tonight's wake (`FocusPlan.endsAt`).
    let until: Date
    let secondsLeft: Int
    let endTitle: String
    /// "6 apps resting", or "Plain timer · apps aren't locked" (`RunningSessionModel.restingLine`).
    let restingLine: String
    /// Off for a plain timer, which locks nothing: the words then don't say the apps are resting.
    let locksApps: Bool
    /// After 30 seconds without a touch the scene goes dim.
    let dimmed: Bool
    let onMinimise: () -> Void
    let onEnd: () -> Void
    var controlsFocused: AccessibilityFocusState<Bool>.Binding

    @Environment(\.locale) private var locale
    @Environment(AppRouter.self) private var router
    @Environment(\.calendar) private var calendar
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var start = Date()

    /// The night: deep blue at the top of the sky to dusky violet at the horizon, multiplied over the picture.
    private static let night = LinearGradient(
        colors: [Color(red: 0.11, green: 0.13, blue: 0.27), Color(red: 0.36, green: 0.27, blue: 0.42)],
        startPoint: .top, endPoint: .bottom
    )
    /// The top of the night sky.
    private static let nightSky = Color(red: 0.11, green: 0.13, blue: 0.27)
    /// A Z's whole rise, and the gap between one Z and the next.
    private static let zedSeconds = 12.0
    private static let zedGap = 4.0
    /// With Reduce Motion: the moment the three Zs stand at, all of them showing, one above the other.
    private static let restingZeds = 1.8
    /// Pip asleep against the trunk: his eyes closed soft (`∪`), as content's are; the rest of him as drawn.
    private static let asleep: PipBody = {
        var body = PipBody.rest
        body.face = .still(.content)
        return body
    }()

    var body: some View {
        ZStack {
            Self.nightSky.ignoresSafeArea()
            GeometryReader { proxy in
                let canvas = VanCanvas.tree
                let scale = canvas.scale(width: proxy.size.width, height: proxy.size.height)
                // Asleep where the tumble leaves him: sitting on the grass against the trunk.
                let pose = PipFall.pose(at: PipFall.seconds)
                let place = { (x: Double, y: Double) in canvas.point(VanTreePip.centreX + x, VanTreePip.centreY + y, in: proxy.size) }
                TimelineView(.animation(minimumInterval: 1.0 / 30, paused: dimmed || reduceMotion)) { timeline in
                    let time = reduceMotion ? Self.restingZeds : timeline.date.timeIntervalSince(start)
                    ZStack {
                        // The clouds stand still at night.
                        VanTreeLandscape(canvas: canvas, size: proxy.size, time: 0)
                        VanTreePipFigure(feet: .still, heap: nil, body: Self.asleep, unit: VanTreePip.width / PipSquare.width * scale)
                            .scaleEffect(x: 1 + (1 - pose.squash) * 0.5, y: pose.squash, anchor: .bottom)
                            .rotationEffect(.radians(pose.turn))
                            .position(place(pose.x, pose.y))
                        Self.night
                            .blendMode(.multiply)
                            .opacity(0.85)
                        VanTreeLights(time: 0, canvas: canvas, twinkles: false)
                        ForEach(0 ..< 3, id: \.self) { index in
                            let zed = Self.zed(index, at: time)
                            Image("VanPipZed")
                                .resizable()
                                .scaledToFit()
                                .frame(width: 46 * zed.size * scale)
                                .opacity(zed.opacity)
                                .position(place(pose.x + 40 + zed.x, pose.y - 150 - zed.rise))
                        }
                    }
                    .compositingGroup()
                }
                .frame(width: proxy.size.width, height: proxy.size.height)
                .clipped()
            }
            .ignoresSafeArea()
            .accessibilityHidden(true)
            VanStatusShade(tint: Self.nightSky)
            if dimmed {
                Color.black.opacity(0.35).ignoresSafeArea().allowsHitTesting(false)
            }
            words
        }
        .animation(.easeInOut(duration: 0.6), value: dimmed)
        // Light clock and battery over the night sky (the root reads it: `MapleApp`), only while it is on screen:
        // gone home to the van, the session's screen stays in its tab, and the van is light.
        .preference(key: VanNightStatusKey.self, value: router.selectedTab == .focus)
    }

    private var words: some View {
        VStack(spacing: 0) {
            HStack {
                Button(action: onMinimise) {
                    Image(systemName: "chevron.down")
                        .font(.system(.body, design: .rounded).weight(.heavy))
                        .foregroundStyle(VanPalette.outline)
                        .frame(width: 44, height: 44)
                        .vanInked(.ellipse, fill: VanPalette.cream)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Minimise")
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)
            VStack(spacing: 2) {
                Text(EveningSession.untilLine(until: until, locale: locale, calendar: calendar))
                    .font(.system(size: 52, weight: .heavy, design: .rounded))
                    .monospacedDigit()
                    .minimumScaleFactor(0.6)
                    .lineLimit(1)
                Text(EveningSession.timeLeft(seconds: secondsLeft))
                    .font(.system(.subheadline, design: .rounded).weight(.bold))
                    .monospacedDigit()
                    .opacity(0.85)
                Text(restingLine)
                    .font(.system(.footnote, design: .rounded).weight(.semibold))
                    .multilineTextAlignment(.center)
                    .opacity(0.75)
                    .padding(.top, 2)
            }
            .foregroundStyle(VanPalette.cream)
            .shadow(color: .black.opacity(0.35), radius: 6, y: 2)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(
                EveningSession.spokenLine(until: until, secondsLeft: secondsLeft, locksApps: locksApps, locale: locale, calendar: calendar)
                    + (locksApps ? "" : ". \(restingLine)")
            ))
            .padding(.top, 28)
            .padding(.horizontal, 16)
            Spacer(minLength: 0)
            Button(action: onEnd) {
                Text(endTitle)
                    .font(.system(.headline, design: .rounded).weight(.heavy))
                    .foregroundStyle(VanPalette.outline)
                    .lineLimit(1)
                    .fixedSize()
                    .modifier(VanPlate(fill: VanPalette.cream, horizontal: 22))
            }
            .buttonStyle(.plain)
            .accessibilityFocused(controlsFocused)
            .padding(.bottom, 18)
        }
        .vanChrome()
    }

    /// The `index`th Z at `time`: it starts at Pip's head every 12 seconds, 4 seconds after the one before, and rises
    /// and drifts a little to the right as it grows, fading in and then out.
    private static func zed(_ index: Int, at time: Double) -> (x: Double, rise: Double, size: Double, opacity: Double) {
        let phase = ((time + Double(index) * zedGap).truncatingRemainder(dividingBy: zedSeconds)) / zedSeconds
        let fadeIn = min(1, phase / 0.15)
        let fadeOut = min(1, (1 - phase) / 0.35)
        return (x: 60 * phase + 14 * sin(phase * 2 * .pi), rise: 260 * phase, size: 0.7 + 0.6 * phase, opacity: fadeIn * fadeOut)
    }
}
