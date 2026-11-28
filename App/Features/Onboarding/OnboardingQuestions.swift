import SwiftUI
import MapleCore
import MapleDesign
import MapleServices

/// The two onboarding questions (spec §8.8), one per screen, before "Your evenings":
///
/// 1. "When do you need to be up on weekdays?": a time wheel.
/// 2. "And on weekends?": "Same time" or "Later", with a wheel for the later time.
///
/// Every change is saved at once (`OnboardingStore`), so a relaunch opens on the same question with the same
/// answers. The sleep-need and wind-down questions went with sleep (28 Nov 2026); "Your evenings" proposes the
/// phone-down time 8 hours before the wake time.
struct OnboardingQuestionView: View {
    let step: OnboardingStep
    var onBack: (() -> Void)?
    var onContinue: () -> Void

    @Environment(OnboardingStore.self) private var onboarding
    @Environment(\.theme) private var theme

    var body: some View {
        OnboardingPage(step: step, onBack: onBack, primary: .init(title: "Continue", action: onContinue)) {
            Group {
                switch step {
                case .weekdayWake: WeekdayWakeQuestion()
                case .weekendWake: WeekendWakeQuestion()
                case .schedule, .notifications, .sprout: EmptyView()
                }
            }
            .padding(.top, theme.spacing.xxl)
        }
    }
}

/// A question's layout: the words at the same height on every question, so they never jump between screens, and
/// the answer centred in the room between them and the capsule.
private struct QuestionLayout<Answer: View>: View {
    let title: String
    let subtitle: String?
    @ViewBuilder var answer: Answer

    @Environment(\.theme) private var theme

    var body: some View {
        VStack(spacing: 0) {
            OnboardingQuestionHeader(title: title, subtitle: subtitle)
            Spacer(minLength: theme.spacing.xxl)
            answer
            Spacer(minLength: theme.spacing.xl)
        }
    }
}

/// The answers as a binding into the store, so every change is saved.
private struct AnswerBinding {
    let store: OnboardingStore

    func callAsFunction<Value>(_ keyPath: WritableKeyPath<OnboardingAnswers, Value>) -> Binding<Value> {
        Binding {
            store.answers[keyPath: keyPath]
        } set: { value in
            var answers = store.answers
            answers[keyPath: keyPath] = value
            store.answers = answers
        }
    }
}

/// The quiet consequence line under an answer: "Up at 07:00, as on weekdays".
private struct ConsequenceLine: View {
    let text: String
    @Environment(\.theme) private var theme

    var body: some View {
        Text(text)
            .font(MapleFont.callout)
            .monospacedDigit()
            .foregroundStyle(theme.colors.textSecondary)
            .multilineTextAlignment(.center)
            .contentTransition(.numericText())
            .mapleAnimation(theme.motion.gentle, value: text)
            .fixedSize(horizontal: false, vertical: true)
    }
}

// MARK: - 1. Weekday wake

private struct WeekdayWakeQuestion: View {
    @Environment(OnboardingStore.self) private var onboarding
    @Environment(\.theme) private var theme

    var body: some View {
        let answer = AnswerBinding(store: onboarding)
        QuestionLayout(title: "When do you need to be up on weekdays?", subtitle: "Your evenings are worked back from it.") {
            ClockWheel(label: "Weekday wake-up time", time: answer(\.weekdayWake))
        }
    }
}

// MARK: - 2. Weekend wake

private struct WeekendWakeQuestion: View {
    @Environment(OnboardingStore.self) private var onboarding
    @Environment(\.theme) private var theme
    @Environment(\.locale) private var locale
    @Environment(\.calendar) private var calendar

    private enum Choice: Hashable {
        case same, later

        var title: String { self == .same ? "Same time" : "Later" }
    }

    var body: some View {
        let answers = onboarding.answers
        let choice: Binding<Choice> = Binding {
            answers.weekendWake == nil ? .same : .later
        } set: { choice in
            var updated = onboarding.answers
            updated.weekendWake = choice == .same ? nil : (updated.weekendWake ?? updated.suggestedWeekendWake)
            onboarding.answers = updated
        }
        let later = Binding<ClockTime> {
            onboarding.answers.weekendWake ?? onboarding.answers.suggestedWeekendWake
        } set: { time in
            var updated = onboarding.answers
            updated.weekendWake = time
            onboarding.answers = updated
        }

        QuestionLayout(title: "And on weekends?", subtitle: RestCopy.weekendMornings(calendar: calendar)) {
            SegmentedCapsule(selection: choice, options: [Choice.same, .later], size: .regular, fillsWidth: true) { $0.title }
                .frame(maxWidth: Self.choiceWidth)
                .accessibilityLabel(Text("Weekend wake-up"))
            // The wheel's room is kept for "Same time" too, so nothing moves under the finger.
            ZStack(alignment: .top) {
                if answers.weekendWake != nil {
                    ClockWheel(label: "Weekend wake-up time", time: later)
                        .transition(.opacity)
                } else {
                    ConsequenceLine(text: "Up at \(HomeFormat.clock(answers.weekdayWake, locale: locale)), as on weekdays")
                        .padding(.top, theme.spacing.lg)
                        .transition(.opacity)
                }
            }
            .frame(maxWidth: .infinity, minHeight: Self.wheelHeight, alignment: .top)
            .padding(.top, theme.spacing.md)
            .mapleAnimation(theme.motion.gentle, value: answers.weekendWake == nil)
        }
    }

    /// The system wheel's height, kept for the "Same time" line.
    private static let wheelHeight: CGFloat = 216
    /// The choice capsule's width: the wheel's, so it never reads as a second primary capsule.
    static let choiceWidth: CGFloat = 320
}
