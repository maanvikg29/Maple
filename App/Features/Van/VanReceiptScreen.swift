import MapleCore
import MapleDesign
import SwiftUI

/// The receipt with the van (the owner, 29 Nov 2026, of the old one: "even this part is of the old maple see how to make
/// it like the new version"): the same words and the same taps as `ReceiptView`'s, drawn the van's way. The title in a
/// cream plate, "Apps open again" in the heavy rounded type, the clock's gauge with the counted time poured in as syrup
/// (`VanGauge`), drawn chips for "How did it go?", and Done as the gold plate. `ReceiptView` decides everything; this
/// only draws it.
struct VanReceiptScreen: View {
    /// "Focus", or "Study · Chemistry ch. 4".
    let title: String
    /// "Apps open again", or "Plain timer".
    let subtitle: String
    /// "Ended at 18 of 50m", over the gauge after an early end, and its spoken form.
    let note: String?
    let noteSpoken: String?
    let gauge: VanReceiptGauge.Reading
    /// "saved · 2h 10m today".
    let caption: String
    /// The numeral and caption as one line: at accessibility sizes it stands in for the caption, since the gauge's
    /// numeral stops growing.
    let timeLine: String
    /// "Locked the whole time · 1 break", and its spoken form.
    let breakdown: String?
    let breakdownSpoken: String?
    /// "12 leaves into the basket" (`VanReceiptLeaves`).
    let leaves: String
    let reflectionPrompt: String?
    let choices: [ReceiptModel.Choice]
    /// "Add a subject", or the session's subject, top right; nil without the study record.
    let subject: HeaderLink?
    let finish: FinishFrame
    /// Seconds into the finish, for the syrup's pour; NaN is the settled frame.
    let time: Double
    let onSaved: () -> Void
    let onReflect: (Reflection) -> Void
    let onDone: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        ZStack {
            VanPalette.sky.ignoresSafeArea()
            GeometryReader { proxy in
                ScrollView {
                    // The title at the top, Done at the foot, the gauge and its lines in the middle of what's left;
                    // at large text sizes it all scrolls.
                    VStack(spacing: 0) {
                        header
                        Spacer(minLength: 0)
                        middle(height: proxy.size.height)
                        Spacer(minLength: 0)
                        done
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 8)
                    .padding(.bottom, 24)
                    .frame(minHeight: proxy.size.height)
                }
                .scrollBounceBehavior(.basedOnSize)
            }
        }
        .vanChrome()
    }

    /// - Parameter height: The screen's, so the gauge shrinks to keep Done in view on a small phone: the rest of the
    ///   receipt takes about 420 points at the default text size.
    private func middle(height: CGFloat) -> some View {
        VStack(spacing: 0) {
            Text(subtitle)
                .font(.system(.title2, design: .rounded).weight(.heavy))
                .foregroundStyle(VanPalette.outline)
                .multilineTextAlignment(.center)
                .padding(.top, 18)
                .opacity(finish.numeralOpacity)
            if let note {
                Text(note)
                    .font(.system(.footnote, design: .rounded).weight(.bold))
                    .foregroundStyle(VanPalette.outline.opacity(0.75))
                    .accessibilityLabel(Text(noteSpoken ?? note))
                    .padding(.top, 6)
            }
            VanReceiptGauge(
                reading: gauge, level: VanGauge.poured(at: time, reduceMotion: reduceMotion), finish: finish
            )
            .frame(maxWidth: min(300, max(180, height - 420)))
            .padding(.horizontal, 24)
            .padding(.top, 14)
            .contentShape(Circle())
            .onTapGesture(perform: onSaved)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(gauge.label))
            .accessibilityHint(Text(gauge.hint))
            .accessibilityAddTraits(.isButton)
            .accessibilityAction(.default, onSaved)
            Text(dynamicTypeSize.isAccessibilitySize ? timeLine : caption)
                .font(.system(.subheadline, design: .rounded).weight(.heavy))
                .foregroundStyle(VanPalette.outline)
                .multilineTextAlignment(.center)
                .padding(.top, 12)
                .accessibilityHidden(true)
                .opacity(finish.numeralOpacity)
                .offset(y: finish.numeralRise)
            if let breakdown {
                Text(breakdown)
                    .font(.system(.footnote, design: .rounded).weight(.semibold))
                    .foregroundStyle(VanPalette.outline.opacity(0.75))
                    .multilineTextAlignment(.center)
                    .accessibilityLabel(Text(breakdownSpoken ?? breakdown))
                    .padding(.top, 6)
                    .opacity(finish.lineOpacity)
                    .offset(y: finish.lineRise)
            }
            HStack(spacing: 6) {
                VanIcon(name: "VanIconBasket", size: 30)
                Text(leaves)
                    .font(.system(.subheadline, design: .rounded).weight(.heavy))
                    .foregroundStyle(VanPalette.outline)
            }
            .accessibilityElement(children: .combine)
            .padding(.top, 10)
            .opacity(finish.lineOpacity)
            .offset(y: finish.lineRise)
            if let reflectionPrompt {
                reflection(reflectionPrompt)
                    .padding(.top, 22)
                    .opacity(finish.actionsOpacity)
                    .offset(y: finish.actionsRise)
            }
        }
        .padding(.vertical, 12)
    }

    private var done: some View {
        Button(action: onDone) {
            Text(FocusCopy.done)
                .font(.system(.title3, design: .rounded).weight(.heavy))
                .foregroundStyle(VanPalette.outline)
                .lineLimit(1)
                .frame(maxWidth: 280)
                .modifier(VanPlate(fill: VanPalette.goldLight))
        }
        .buttonStyle(VanPressStyle())
        .padding(.top, 12)
        .opacity(finish.actionsOpacity)
        .offset(y: finish.actionsRise)
    }

    /// The session's title in a cream plate, as the running screen shows it, and the subject's plate top right.
    private var header: some View {
        HStack(alignment: .top, spacing: 10) {
            Text(title)
                .font(.system(.subheadline, design: .rounded).weight(.heavy))
                .foregroundStyle(VanPalette.outline)
                .lineLimit(2)
                .modifier(VanPlate(horizontal: 14))
                .accessibilityAddTraits(.isHeader)
            Spacer(minLength: 0)
            if let subject {
                Button(action: subject.action) {
                    HStack(spacing: 4) {
                        Text(subject.title)
                            .lineLimit(1)
                        VanChevron()
                    }
                    .font(.system(.footnote, design: .rounded).weight(.bold))
                    .foregroundStyle(VanPalette.outline)
                    .modifier(VanPlate(horizontal: 12))
                }
                .buttonStyle(VanPressStyle())
                .accessibilityLabel(Text(subject.spoken ?? subject.title))
                .opacity(finish.lineOpacity)
            }
        }
    }

    /// "How did it go?" with one tap: three drawn chips, the chosen one gold.
    private func reflection(_ prompt: String) -> some View {
        VStack(spacing: 10) {
            Text(prompt)
                .font(.system(.subheadline, design: .rounded).weight(.bold))
                .foregroundStyle(VanPalette.outline.opacity(0.8))
            ChipFlow(spacing: 8, lineSpacing: 8, alignment: .center) {
                ForEach(choices, id: \.reflection) { choice in
                    Button { onReflect(choice.reflection) } label: {
                        Text(choice.title)
                            .font(.system(.subheadline, design: .rounded).weight(.heavy))
                            .foregroundStyle(VanPalette.outline)
                            .lineLimit(1)
                            .padding(.horizontal, 16)
                            .padding(.vertical, 9)
                            .vanInked(.roundedRect(radius: 19), fill: choice.isSelected ? VanPalette.goldLight : VanPalette.cream,
                                      lineWidth: 2.2)
                    }
                    .buttonStyle(VanPressStyle())
                    .accessibilityAddTraits(choice.isSelected ? .isSelected : [])
                }
            }
        }
        .accessibilityElement(children: .contain)
    }
}

/// The clock's face as the receipt's gauge: the brass rim, the face set back in it, the session's length as a pale
/// wedge from 12, the counted time poured in as syrup, the long hand following the syrup round, and the time saved in
/// the hub.
struct VanReceiptGauge: View {
    /// What the gauge shows, decided once by the receipt.
    struct Reading {
        /// How much of the face the session's length takes (`VanGauge.wedge`).
        let wedge: Double
        /// The counted time (`VanGauge.syrup`).
        let runs: [VanGauge.Run]
        /// "50m".
        let numeral: String
        /// "50 minutes saved. 2 hours, 10 minutes today."
        let label: String
        /// "Opens Saved today".
        let hint: String
    }

    let reading: Reading
    /// How far the syrup has poured, 0 to 1 (`VanGauge.poured`).
    let level: Double
    let finish: FinishFrame

    var body: some View {
        GeometryReader { proxy in
            let side = min(proxy.size.width, proxy.size.height)
            let poured = VanGauge.clip(reading.runs, wedge: reading.wedge, level: level)
            ZStack {
                VanInked(outline: .ellipse, part: .fill, lineWidth: 0, wobble: side * 0.0028).fill(VanPalette.outline)
                Circle().fill(LinearGradient(colors: [VanPalette.goldLight, VanPalette.gold, VanPalette.copper],
                                             startPoint: .topLeading, endPoint: .bottomTrailing))
                    .padding(side * 0.014)
                Circle().strokeBorder(VanPalette.face.opacity(0.55), lineWidth: side * 0.012).padding(side * 0.03)
                VanInked(outline: .ellipse, part: .fill, lineWidth: 0, wobble: side * 0.0022).fill(VanPalette.outline)
                    .padding(side * 0.085)
                Circle().fill(VanPalette.face).padding(side * 0.098)
                // The session's length, pale, and the syrup poured into it.
                VanArc(start: 0, end: reading.wedge)
                    .fill(VanPalette.syrupLight.opacity(0.22))
                    .padding(side * 0.098)
                ForEach(Array(poured.enumerated()), id: \.offset) { _, run in
                    VanArc(start: run.start, end: run.end)
                        .fill(LinearGradient(colors: [VanPalette.syrupLight, VanPalette.syrup.opacity(0.85)],
                                             startPoint: .top, endPoint: .bottom))
                        .padding(side * 0.098)
                }
                Circle()
                    .strokeBorder(
                        LinearGradient(colors: [VanPalette.outline.opacity(0.34), .clear], startPoint: .top, endPoint: .center),
                        lineWidth: side * 0.05
                    )
                    .padding(side * 0.098)
                ticks(side: side)
                Capsule()
                    .fill(VanPalette.outline)
                    .frame(width: side * 0.03, height: side * 0.29)
                    .offset(y: -side * 0.29 / 2 - side * 0.1)
                    .rotationEffect(.degrees(360 * VanGauge.hand(reading.runs, wedge: reading.wedge, level: level)))
                    .shadow(color: VanPalette.outline.opacity(0.28), radius: side * 0.012, x: side * 0.012, y: side * 0.018)
                // The hub, with the time saved in it.
                VanInked(outline: .ellipse, part: .fill, lineWidth: 0, wobble: side * 0.0022).fill(VanPalette.outline)
                    .frame(width: side * 0.4, height: side * 0.4)
                Circle().fill(VanPalette.cream).frame(width: side * 0.372, height: side * 0.372)
                Text(reading.numeral)
                    .font(.system(size: side * 0.12, weight: .heavy, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(VanPalette.outline)
                    .minimumScaleFactor(0.5)
                    .lineLimit(1)
                    .frame(width: side * 0.32)
                    .opacity(finish.numeralOpacity)
                    .offset(y: finish.numeralRise)
            }
            .frame(width: side, height: side)
            .position(x: proxy.size.width / 2, y: proxy.size.height / 2)
        }
        .aspectRatio(1, contentMode: .fit)
    }

    private func ticks(side: Double) -> some View {
        ForEach(0 ..< 60, id: \.self) { index in
            let major = index % 5 == 0
            Capsule()
                .fill(VanPalette.outline.opacity(major ? 1 : 0.45))
                .frame(width: side * (major ? 0.014 : 0.006), height: side * (major ? 0.05 : 0.024))
                .offset(y: -side * (major ? 0.355 : 0.368))
                .rotationEffect(.degrees(Double(index) * 6))
        }
    }
}

/// A stretch of a face, `start` to `end` as fractions of the whole face clockwise from 12.
nonisolated struct VanArc: Shape {
    var start: Double
    var end: Double

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let from = min(1, max(0, start))
        let to = min(1, max(0, end))
        guard to > from else { return path }
        let centre = CGPoint(x: rect.midX, y: rect.midY)
        path.move(to: centre)
        path.addArc(center: centre, radius: min(rect.width, rect.height) / 2, startAngle: .degrees(-90 + 360 * from),
                    endAngle: .degrees(-90 + 360 * to), clockwise: false)
        path.closeSubpath()
        return path
    }
}
