import MapleCore
import MapleDesign
import SwiftUI

/// History's pieces with the van (the owner, 29 Nov 2026, of the History screen: "this part still hints of the old
/// maple"): drawn the van's way, from the slider's syrup and the plates' cream and ink. History's words and taps stay
/// `HistoryPage`'s.

/// Two or more choices side by side on one drawn bar, the chosen one in gold: History's Week and Month.
struct VanSegmentToggle<Option: Hashable>: View {
    @Binding var selection: Option
    let options: [Option]
    let title: (Option) -> String

    var body: some View {
        HStack(spacing: 6) {
            ForEach(options, id: \.self) { option in
                let isSelected = option == selection
                Button {
                    selection = option
                } label: {
                    Text(title(option))
                        .font(.system(.subheadline, design: .rounded).weight(.heavy))
                        .foregroundStyle(VanPalette.outline.opacity(isSelected ? 1 : 0.7))
                        .lineLimit(1)
                        .frame(maxWidth: .infinity, minHeight: 36)
                        .background {
                            if isSelected {
                                VanInked(outline: .roundedRect(radius: 16), part: .fill, lineWidth: 2.2).fill(VanPalette.goldLight)
                                VanInked(outline: .roundedRect(radius: 16), part: .ink, lineWidth: 2.2)
                                    .fill(VanPalette.outline, style: FillStyle(eoFill: true))
                            }
                        }
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
        .padding(5)
        .vanInked(.roundedRect(radius: 21), fill: VanPalette.cream)
        .animation(.snappy(duration: 0.18), value: selection)
    }
}

/// One day's bar: a drawn track that fills with syrup from the bottom, as the length's slider fills from the left.
struct VanHistoryBar: View {
    /// 0 to 1 of the tallest day.
    let share: Double
    let hasTime: Bool
    /// A month's bars are thin: a finer line, so the ink doesn't swallow the syrup.
    let isThin: Bool

    var body: some View {
        let radius: CGFloat = isThin ? 3 : 7
        let line: CGFloat = isThin ? 1.3 : 2.2
        let track = VanInked(outline: .roundedRect(radius: radius), part: .fill, lineWidth: line, wobble: isThin ? 0.4 : 1.1)
        GeometryReader { proxy in
            ZStack(alignment: .bottom) {
                track.fill(VanPalette.cream)
                if hasTime {
                    LinearGradient(colors: [VanPalette.syrupLight, VanPalette.syrup], startPoint: .top, endPoint: .bottom)
                        .frame(height: max(line * 2, proxy.size.height * min(1, max(0, share))))
                        .frame(maxHeight: .infinity, alignment: .bottom)
                        .mask(track)
                }
                VanInked(outline: .roundedRect(radius: radius), part: .ink, lineWidth: line, wobble: isThin ? 0.4 : 1.1)
                    .fill(VanPalette.outline.opacity(hasTime ? 1 : 0.45), style: FillStyle(eoFill: true))
            }
        }
    }
}

/// A session's ring in History with the van: whole for one that ran to its end, half for one ended early, in syrup on
/// a pale ring.
struct VanSessionRing: View {
    let isFull: Bool

    var body: some View {
        ZStack {
            Circle().stroke(VanPalette.outline.opacity(0.18), lineWidth: 2.4)
            Circle()
                .trim(from: 0, to: isFull ? 1 : 0.5)
                .stroke(VanPalette.syrup, style: StrokeStyle(lineWidth: 2.6, lineCap: .round))
                .rotationEffect(.degrees(-90))
        }
        .padding(1.5)
        .accessibilityHidden(true)
    }
}

/// History's cream card round a group of rows, with the van; the rows as they were without it.
struct VanCardIf: ViewModifier {
    let isVan: Bool

    @ViewBuilder
    func body(content: Content) -> some View {
        if isVan {
            content.vanCard()
        } else {
            content
        }
    }
}

/// The van's cap on text size (`vanChrome`), with the van.
struct VanChromeIf: ViewModifier {
    let isVan: Bool

    @ViewBuilder
    func body(content: Content) -> some View {
        if isVan {
            content.vanChrome()
        } else {
            content
        }
    }
}

extension View {
    /// A cream card with the van's hand-drawn line, round a group of rows.
    func vanCard(padding: CGFloat = 14) -> some View {
        self
            .padding(.horizontal, padding)
            .padding(.vertical, padding * 0.5)
            .vanInked(.roundedRect(radius: 22), fill: VanPalette.cream)
    }
}
