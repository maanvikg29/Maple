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
        #expect(EveningSession.until(at: at(10, 12, 22, 30), schedule: .standard, history: ScheduleHistory(), calendar: calendar) == at(10, 13, 7))
        #expect(EveningSession.until(at: at(10, 13, 2), schedule: .standard, history: ScheduleHistory(), calendar: calendar) == at(10, 13, 7))
    }

    @Test("A weekend morning uses the weekend wake")
    func weekend() {
        let schedule = WeeklySleepSchedule(
            weekday: .standard,
            weekend: SleepSchedule(bedtime: ClockTime(hour: 0), wake: ClockTime(hour: 9), windDownMinutes: 45)
        )
        // Friday 16 Oct 2026, 23:00 → Saturday 09:00.
        #expect(EveningSession.until(at: at(10, 16, 23), schedule: schedule, history: ScheduleHistory(), calendar: calendar) == at(10, 17, 9))
    }

    @Test("A bedtime edit made this evening doesn't move tonight's wake")
    func editedTonight() {
        var history = ScheduleHistory()
        let late = WeeklySleepSchedule.everyNight(
            SleepSchedule(bedtime: ClockTime(hour: 0, minute: 30), wake: ClockTime(hour: 8, minute: 30), windDownMinutes: 45)
        )
        history.scheduleChanged(from: .standard, at: at(10, 12, 20), calendar: calendar)
        #expect(EveningSession.until(at: at(10, 12, 22, 30), schedule: late, history: history, calendar: calendar) == at(10, 13, 7))
    }

    @Test("On the night the clocks go back it still ends at 7:00 on the wall")
    func daylightSaving() {
        // 25 Oct 2026 is the UK's change back to GMT.
        let end = EveningSession.until(at: at(10, 24, 23), schedule: .standard, history: ScheduleHistory(), calendar: calendar)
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
        #expect(EveningSession.notificationBody == "Your apps are open again.")
        for line in [EveningSession.sheetTitle(until: wake, locale: us, calendar: calendar), EveningSession.notificationBody] {
            #expect(!line.contains("!") && !line.lowercased().contains("leaf") && !line.lowercased().contains("sleep"))
        }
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
