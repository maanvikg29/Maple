import Foundation

/// The evening session (no sleep in Maple, 28 Nov 2026): the zzz button rests the chosen apps until tonight's wake
/// time. It earns no leaves and no time saved, and is no streak day (`FocusPlan.isEvening`).
///
/// A session started on the clock at night is one too (5 Dec 2026): it runs for the length picked instead of until
/// morning, and is the same in everything else (`isNight`).
public enum EveningSession {
    /// The night: from wind-down start until the wake time, the hours the zzz shows. A session started then earns
    /// nothing, whatever started it.
    public static func isNight(_ phase: NowPhase) -> Bool {
        phase == .windDown || phase == .night
    }

    /// The clock's line at night, by Start.
    public static let clockNote = "At night, sessions earn no leaves."

    /// No night is longer than this, whatever the schedule says.
    public static let longest: TimeInterval = 16 * 3600

    /// Tonight's wake: the night `now` belongs to under the schedule (still last evening's night after midnight, until
    /// an hour before wake), with the times Settings shows now. A wake moved this evening moves tonight's end too: the
    /// 18:00 cut-off (`ScheduleHistory`) keeps edits from changing what a night earns, and this session earns nothing.
    public static func until(at now: Date, schedule: WeeklySleepSchedule, calendar: Calendar) -> Date {
        let night = schedule.currentNight(at: now, calendar: calendar)
        return schedule.times(forNight: night, calendar: calendar).wake
    }

    /// The sheet's title: "Rest your apps until 7:00 AM".
    /// Without block mode the evening is a plain timer: "Put your phone down until 7:00 AM".
    public static func sheetTitle(until: Date, locksApps: Bool = true, locale: Locale, calendar: Calendar) -> String {
        let time = clock(until, locale: locale, calendar: calendar)
        return locksApps ? "Rest your apps until \(time)" : "Put your phone down until \(time)"
    }

    /// The running session's line: "Until 7:00 AM".
    public static func untilLine(until: Date, locale: Locale, calendar: Calendar) -> String {
        "Until \(clock(until, locale: locale, calendar: calendar))"
    }

    /// "8h 30m left".
    public static func timeLeft(seconds: Int) -> String {
        "\(FocusTimeText.remaining(Double(max(0, seconds)))) left"
    }

    /// The running scene for VoiceOver: "Resting your apps until 7:00 AM, 8 hours, 30 minutes left".
    /// A plain timer: "Phone down until 7:00 AM, 8 hours, 30 minutes left".
    public static func spokenLine(
        until: Date, secondsLeft: Int, locksApps: Bool = true, locale: Locale, calendar: Calendar
    ) -> String {
        let minutes = Int((Double(max(0, secondsLeft)) / 60).rounded(.up))
        return "\(locksApps ? "Resting your apps" : "Phone down") until \(clock(until, locale: locale, calendar: calendar)), "
            + "\(HomeFormat.spokenDuration(minutes: minutes, locale: locale)) left"
    }

    /// The zzz button's VoiceOver label.
    public static let spokenButton = "Rest your apps until morning"
    /// The session-end notification's words, at the wake time.
    public static let notificationTitle = "Good morning"
    /// "Your apps are open again.", or for a plain timer, which locked nothing, "Your evening is over."
    public static func notificationBody(locksApps: Bool) -> String {
        locksApps ? "Your apps are open again." : "Your evening is over."
    }

    private static func clock(_ date: Date, locale: Locale, calendar: Calendar) -> String {
        HomeFormat.clock(HomeFormat.clockTime(of: date, calendar: calendar), locale: locale)
    }
}

extension VanHomeModel {
    /// The zzz: from wind-down start until morning, when no session runs and the session store has loaded.
    public static func offersEveningSession(phase: NowPhase, isSessionRunning: Bool, isSettled: Bool) -> Bool {
        isSettled && !isSessionRunning && EveningSession.isNight(phase)
    }
}
