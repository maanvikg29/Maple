import Foundation
import MapleCore

/// The words and numbers of the evenings (Settings › Evenings, its editor and onboarding), kept pure so they can be
/// tested. Durations follow Home's style ("8h", "7h 30m", "38m"); clock times follow the locale ("23:00" or
/// "11:00 PM").
nonisolated public enum RestCopy {
    // MARK: Schedule

    /// The two times' names, as onboarding says them (no sleep in Maple, 28 Nov 2026).
    public static let phoneDown = "Phone down"
    public static let upAt = "Up at"

    /// The editor's line when the two times are the same.
    public static let sameTimesError = "Phone down and up at need to be different times"

    /// "Phone down at 23:00, up at 07:00": Settings' "Evenings" row, for VoiceOver.
    public static func spokenSchedule(_ schedule: SleepSchedule, locale: Locale) -> String {
        "Phone down at \(HomeFormat.clock(schedule.bedtime, locale: locale)), up at \(HomeFormat.clock(schedule.wake, locale: locale))"
    }

    /// The editor's summary line: "Wind-down from 22:15".
    public static func editorSummary(_ schedule: SleepSchedule, locale: Locale) -> String {
        "Wind-down from \(HomeFormat.clock(schedule.windDownStart, locale: locale))"
    }

    /// The wind-down choice as a segment title: "30m", "45m", "1h".
    public static func windDownOption(minutes: Int) -> String {
        HomeFormat.duration(minutes: minutes)
    }

    // MARK: Weekday and weekend nights

    /// "23:00 → 07:00": Settings' "Evenings" row.
    public static func span(_ schedule: SleepSchedule, locale: Locale) -> String {
        "\(HomeFormat.clock(schedule.bedtime, locale: locale)) → \(HomeFormat.clock(schedule.wake, locale: locale))"
    }

    /// Which nights a variant covers, from the calendar's weekend: "Friday and Saturday nights" and "Sunday to
    /// Thursday nights" where the weekend is Saturday and Sunday.
    public static func nights(_ variant: WeeklySleepSchedule.Variant, calendar: Calendar) -> String {
        let weekend = Set(WeeklySleepSchedule.weekendEvenings(calendar: calendar))
        let evenings = (1...7).filter { weekend.contains($0) == (variant == .weekend) }
        if evenings.count == 7 { return "Every night" }
        return evenings.isEmpty ? "No nights" : "\(days(evenings)) nights"
    }

    /// The mornings weekend nights wake into: "Saturday and Sunday mornings".
    public static func weekendMornings(calendar: Calendar) -> String {
        let mornings = WeeklySleepSchedule.weekendEvenings(calendar: calendar).map { $0 % 7 + 1 }
        return mornings.isEmpty ? "No mornings" : "\(days(mornings)) mornings"
    }

    /// Weekdays (1 is Sunday) as words, in a run that wraps the week where it must: "Friday and Saturday", "Sunday to
    /// Thursday", "Saturday to Wednesday".
    static func days(_ weekdays: [Int]) -> String {
        var english = Calendar(identifier: .gregorian)
        english.locale = Locale(identifier: "en_US_POSIX")
        let names = english.weekdaySymbols
        let set = Set(weekdays)
        guard !set.isEmpty else { return "No" }
        guard set.count < 7 else { return "All" }
        // Start the run after a day that isn't in it, so a run across Saturday and Sunday stays in order.
        let start = (1...7).first { set.contains($0) && !set.contains(($0 + 5) % 7 + 1) } ?? 1
        let ordered = (0..<7).map { (start - 1 + $0) % 7 + 1 }.filter(set.contains)
        let contiguous = ordered.count == set.count
            && zip(ordered, ordered.dropFirst()).allSatisfy { $0 % 7 + 1 == $1 }
        let words = ordered.map { names[$0 - 1] }
        switch words.count {
        case 1: return words[0]
        case 2: return "\(words[0]) and \(words[1])"
        default:
            if contiguous { return "\(words[0]) to \(words[words.count - 1])" }
            return words.dropLast().joined(separator: ", ") + " and " + words[words.count - 1]
        }
    }
}
