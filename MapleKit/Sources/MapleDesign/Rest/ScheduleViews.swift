import MapleCore
import SwiftUI

/// One time in the schedule editor: its name over the time in `statNumeral`, on a quiet tile that lifts when
/// it is the time being edited (with the van, a drawn plate, gold when it is the one being edited). A button: tapping it opens (or closes) that time's picker.
public struct ScheduleTimeField: View {
    @Environment(\.theme) private var theme
    @Environment(\.locale) private var locale

    private let title: String
    private let time: ClockTime
    private let isSelected: Bool
    private let action: () -> Void

    public init(_ title: String, time: ClockTime, isSelected: Bool, action: @escaping () -> Void) {
        self.title = title
        self.time = time
        self.isSelected = isSelected
        self.action = action
    }

    public var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: theme.spacing.xxs) {
                Text(title)
                    .font(MapleFont.callout)
                    .foregroundStyle(theme.colors.textSecondary)
                StatNumber(StatNumber.Part.clockParts(HomeFormat.clockParts(time, locale: locale)), size: .stat)
            }
            .padding(.horizontal, theme.spacing.md)
            .padding(.vertical, theme.spacing.sm)
            .frame(maxWidth: .infinity, minHeight: 80, alignment: .leading)
            .contentShape(RoundedRectangle(cornerRadius: theme.radius.tile, style: .continuous))
        }
        .buttonStyle(ScheduleTimeFieldStyle(isSelected: isSelected))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(title))
        .accessibilityValue(Text(HomeFormat.clock(time, locale: locale)))
        .accessibilityHint(Text(isSelected ? "Hides the time picker" : "Shows a time picker"))
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
    }
}

private struct ScheduleTimeFieldStyle: ButtonStyle {
    let isSelected: Bool

    func makeBody(configuration: Configuration) -> some View {
        Tile(configuration: configuration, isSelected: isSelected)
    }

    private struct Tile: View {
        @Environment(\.theme) private var theme
        let configuration: Configuration
        let isSelected: Bool

        var body: some View {
            if theme.look == .van {
                // A drawn plate, as onboarding's times: gold for the time on the wheel, cream for the other.
                configuration.label
                    .handDrawn(
                        .roundedRect(radius: theme.radius.tile),
                        fill: isSelected ? theme.colors.primaryFillTop : theme.colors.surface2, ink: theme.colors.hairlineTop
                    )
                    .opacity(configuration.isPressed ? 0.7 : 1)
                    .mapleAnimation(theme.motion.press, value: configuration.isPressed)
                    .mapleAnimation(theme.motion.gentle, value: isSelected)
            } else {
                let shape = RoundedRectangle(cornerRadius: theme.radius.tile, style: .continuous)
                configuration.label
                    .background { shape.fill(fill) }
                    .overlay { shape.strokeBorder(edge, lineWidth: theme.elevation.hairlineWidth) }
                    .opacity(configuration.isPressed ? 0.7 : 1)
                    .mapleAnimation(theme.motion.press, value: configuration.isPressed)
                    .mapleAnimation(theme.motion.gentle, value: isSelected)
            }
        }

        /// Sheets are `surface2`, so a tile lifts with white rather than a darker surface.
        private var fill: AnyShapeStyle {
            AnyShapeStyle(.white.opacity(isSelected ? 0.09 : 0.04))
        }

        private var edge: AnyShapeStyle {
            AnyShapeStyle(theme.topLitHairline(isSelected ? theme.selectedHairline : theme.colors.hairlineTop))
        }
    }
}

fileprivate extension StatNumber.Part {
    /// Core's numeral parts ("11:00 PM") as `StatNumber` parts.
    static func clockParts(_ numeral: [NumeralPart]) -> [StatNumber.Part] {
        numeral.map { $0.isUnit ? .unit($0.text) : .value($0.text) }
    }
}
