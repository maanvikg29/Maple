import Foundation
import Testing
@testable import MapleCore

@Suite("The evening session: rest your apps until morning")
struct EveningSessionTests {
    private let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/London")!
        return calendar
    }()

    private func at(_ month: Int, _ day: Int, _ hour: Int, _ minute: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: month, day: day, hour: hour, minute: minute))!
    }

    @Test("Started in the evening it runs until tomorrow's wake; started after midnight, until this morning's")
    func untilWake() {
        #expect(EveningSession.until(at: at(10, 12, 22, 30), schedule: .standard, calendar: calendar) == at(10, 13, 7))
        #expect(EveningSession.until(at: at(10, 13, 2), schedule: .standard, calendar: calendar) == at(10, 13, 7))
    }

    @Test("A weekend morning uses the weekend wake")
    func weekend() {
        let schedule = WeeklySleepSchedule(
            weekday: .standard,
            weekend: SleepSchedule(bedtime: ClockTime(hour: 0), wake: ClockTime(hour: 9), windDownMinutes: 45)
        )
        // Friday 16 Oct 2026, 23:00 → Saturday 09:00.
        #expect(EveningSession.until(at: at(10, 16, 23), schedule: schedule, calendar: calendar) == at(10, 17, 9))
    }

    @Test("A wake moved this evening moves tonight's end: Settings and the zzz say the new time, and the session earns nothing to protect")
    func editedTonight() {
        let late = WeeklySleepSchedule.everyNight(
            SleepSchedule(bedtime: ClockTime(hour: 0, minute: 30), wake: ClockTime(hour: 8, minute: 30), windDownMinutes: 45)
        )
        #expect(EveningSession.until(at: at(10, 12, 22, 30), schedule: late, calendar: calendar) == at(10, 13, 8, 30))
    }

    @Test("On the night the clocks go back it still ends at 7:00 on the wall")
    func daylightSaving() {
        // 25 Oct 2026 is the UK's change back to GMT.
        let end = EveningSession.until(at: at(10, 24, 23), schedule: .standard, calendar: calendar)
        #expect(calendar.dateComponents([.day, .hour, .minute], from: end) == DateComponents(day: 25, hour: 7, minute: 0))
    }

    @Test("The words: until the wake time in the member's own clock")
    func words() {
        let us = Locale(identifier: "en_US"), uk = Locale(identifier: "en_GB")
        let wake = at(10, 13, 7)
        #expect(EveningSession.sheetTitle(until: wake, locale: us, calendar: calendar) == "Rest your apps until 7:00 AM")
        #expect(EveningSession.untilLine(until: wake, locale: uk, calendar: calendar) == "Until 07:00")
        #expect(EveningSession.timeLeft(seconds: 8 * 3600 + 30 * 60) == "8h 30m left")
        #expect(EveningSession.spokenButton == "Rest your apps until morning")
        #expect(EveningSession.spokenLine(until: wake, secondsLeft: 8 * 3600 + 30 * 60, locale: us, calendar: calendar)
            == "Resting your apps until 7:00 AM, 8 hours, 30 minutes left")
        #expect(EveningSession.notificationTitle == "Good morning")
        for line in [EveningSession.sheetTitle(until: wake, locale: us, calendar: calendar), EveningSession.notificationBody(locksApps: true)] {
            #expect(!line.contains("!") && !line.lowercased().contains("leaf") && !line.lowercased().contains("sleep"))
        }
    }

    @Test("Without block mode the evening is a plain timer, and its words don't say the apps are resting or open again")
    func plainWords() {
        let us = Locale(identifier: "en_US")
        let wake = at(10, 13, 7)
        #expect(EveningSession.sheetTitle(until: wake, locksApps: false, locale: us, calendar: calendar)
            == "Put your phone down until 7:00 AM")
        #expect(EveningSession.spokenLine(until: wake, secondsLeft: 3600, locksApps: false, locale: us, calendar: calendar)
            == "Phone down until 7:00 AM, 1 hour left")
        #expect(EveningSession.notificationBody(locksApps: false) == "Your evening is over.")
        #expect(EveningSession.notificationBody(locksApps: true) == "Your apps are open again.")
        for line in [
            EveningSession.sheetTitle(until: wake, locksApps: false, locale: us, calendar: calendar),
            EveningSession.spokenLine(until: wake, secondsLeft: 3600, locksApps: false, locale: us, calendar: calendar),
            EveningSession.notificationBody(locksApps: false),
        ] {
            #expect(!line.lowercased().contains("apps"))
        }
    }

    @Test("The morning note for a plain-timer evening doesn't say the apps are open again")
    func plainMorningNote() {
        let session = ReminderPlan.RunningSession(
            id: UUID(), plannedEnd: at(10, 13, 7), presetName: "Evening", plannedMinutes: 510, isPlainTimer: true,
            isEvening: true
        )
        let plan = ReminderPlan(ReminderPlan.Input(
            settings: .allOn, now: at(10, 12, 22, 30), calendar: calendar, locale: Locale(identifier: "en_US"),
            runningSession: session
        ))
        let note = plan.requests.first { $0.kind == .sessionEnd }
        #expect(note?.title == "Good morning")
        #expect(note?.body == "Your evening is over.")
    }

    @Test("Night is wind-down and the night: a session started then earns nothing, whatever started it")
    func night() {
        #expect(EveningSession.isNight(.windDown))
        #expect(EveningSession.isNight(.night))
        for phase in [NowPhase.morning, .day, .evening] {
            #expect(!EveningSession.isNight(phase))
        }
    }

    @Test("A timer started at night that ends before morning says the timer is done, not good morning")
    func nightTimerNote() {
        func note(plain: Bool) -> ReminderRequest? {
            let session = ReminderPlan.RunningSession(
                id: UUID(), plannedEnd: at(10, 12, 22, 55), presetName: "Study", plannedMinutes: 25, isPlainTimer: plain,
                isEvening: true, endsBeforeMorning: true
            )
            let plan = ReminderPlan(ReminderPlan.Input(
                settings: .allOn, now: at(10, 12, 22, 30), calendar: calendar, locale: Locale(identifier: "en_US"),
                runningSession: session
            ))
            return plan.requests.first { $0.kind == .sessionEnd }
        }
        #expect(note(plain: false)?.title == "Timer done")
        #expect(note(plain: false)?.body == "Your apps are open again.")
        #expect(note(plain: true)?.title == "Timer done")
        #expect(note(plain: true)?.body == "25 minutes")
    }

    @Test("The clock says up front that a session started at night earns no leaves")
    func clockNote() {
        #expect(EveningSession.clockNote == "At night, sessions earn no leaves.")
    }

    @Test("The zzz shows from wind-down start until morning, never over a running session or before the store loads")
    func window() {
        #expect(VanHomeModel.offersEveningSession(phase: .windDown, isSessionRunning: false, isSettled: true))
        #expect(VanHomeModel.offersEveningSession(phase: .night, isSessionRunning: false, isSettled: true))
        for phase in [NowPhase.morning, .day, .evening] {
            #expect(!VanHomeModel.offersEveningSession(phase: phase, isSessionRunning: false, isSettled: true))
        }
        #expect(!VanHomeModel.offersEveningSession(phase: .night, isSessionRunning: true, isSettled: true))
        #expect(!VanHomeModel.offersEveningSession(phase: .night, isSessionRunning: false, isSettled: false))
    }

    @Test("The evening preset is the van timer's: Gentle, no break, the member's apps, named Evening")
    func preset() {
        let mine = FocusPreset(name: "Study", verb: .study, minutes: 50, hasBreak: true, appSetID: UUID(), strictness: .locked)
        let evening = VanTimer.eveningPreset(from: mine)
        #expect(evening.name == "Evening")
        #expect(evening.strictness == .gentle && !evening.hasBreak)
        #expect(evening.appSetID == mine.appSetID && evening.id == mine.id)
    }
}
