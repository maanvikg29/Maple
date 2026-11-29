import MapleCore
import MapleDesign
import SwiftUI

/// The slider under the clock that sets a session's length, in place of the minus and plus buttons (the owner,
/// 28 Nov 2026: "add a slider instead of a plus minus button for the timer"): a drawn track that fills with syrup from
/// the left, a drawn knob with a maple leaf on it, and the shortest and longest lengths at its ends. Slide or tap
/// anywhere along it; it moves in the clock's own steps (`ClockSetting.slide(toFraction:)`), and the clock turns with
/// it.
struct VanLengthSlider: View {
    @Binding var setting: ClockSetting

    private static let knob: CGFloat = 40
    private static let track: CGFloat = 20

    var body: some View {
        VStack(spacing: 4) {
            GeometryReader { proxy in
                let run = max(1, proxy.size.width - Self.knob)
                let x = Self.knob / 2 + run * setting.sliderFraction
                let track = VanInked(outline: .roundedRect(radius: Self.track / 2), part: .fill, lineWidth: 2.4)
                ZStack(alignment: .leading) {
                    // The track, the syrup in it up to the knob, and its drawn outline over both.
                    ZStack(alignment: .leading) {
                        track.fill(VanPalette.cream)
                        Rectangle()
                            .fill(VanPalette.syrupLight)
                            .frame(width: x)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .mask(track)
                        VanInked(outline: .roundedRect(radius: Self.track / 2), part: .ink, lineWidth: 2.4)
                            .fill(VanPalette.outline, style: FillStyle(eoFill: true))
                    }
                    .frame(height: Self.track)
                    VanMedallion(name: "VanLeafOrange", size: Self.knob, fill: VanPalette.goldLight)
                        .offset(x: x - Self.knob / 2)
                }
                .animation(.snappy(duration: 0.18), value: setting.minutes)
                .frame(width: proxy.size.width, height: proxy.size.height)
                .contentShape(Rectangle())
                // A tap jumps there; a drag takes over only once it has moved, so a swipe up the screen still
                // scrolls it on small phones instead of setting a length.
                .onTapGesture { location in
                    setting.slide(toFraction: (location.x - Self.knob / 2) / run)
                }
                .gesture(
                    DragGesture(minimumDistance: 8)
                        .onChanged { value in
                            setting.slide(toFraction: (value.location.x - Self.knob / 2) / run)
                        }
                )
            }
            .frame(height: Self.knob)
            HStack {
                Text(FocusTimeText.length(minutes: DialLayout.minimumMinutes))
                Spacer(minLength: 0)
                Text(FocusTimeText.length(minutes: DialLayout.maximumMinutes))
            }
            .font(.system(.footnote, design: .rounded).weight(.bold))
            .foregroundStyle(VanPalette.outline.opacity(0.7))
            .padding(.horizontal, 4)
        }
        // The clock above reads and adjusts the same length; one element for it is enough for VoiceOver.
        .accessibilityHidden(true)
    }
}
