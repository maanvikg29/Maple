import Foundation
import Testing
@testable import MapleCore

@Suite("Schedule history: a bedtime edit applies from the next night")
struct ScheduleHistoryTests {
    private let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/London")!
        return calendar
    }()

    private func at(_ day: Int, _ hour: Int) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 10, day: day, hour: hour))!
    }

    private func night(_ day: Int) -> LocalDay { LocalDay(year: 2026, month: 10, day: day) }

    private let late = WeeklySleepSchedule.everyNight(
        SleepSchedule(bedtime: ClockTime(hour: 0, minute: 30), wake: ClockTime(hour: 8, minute: 0), windDownMinutes: 45)
    )

    @Test("Nights run 18:00 to 18:00, and a time before 18:00 falls on the next morning")
    func nights() {
        #expect(ScheduleHistory.night(containing: at(12, 17), calendar: calendar) == night(11))
        #expect(ScheduleHistory.night(containing: at(12, 18), calendar: calendar) == night(12))
        #expect(ScheduleHistory.date(ClockTime(hour: 23, minute: 0), on: night(12), calendar: calendar) == at(12, 23))
        #expect(ScheduleHistory.date(ClockTime(hour: 7, minute: 0), on: night(12), calendar: calendar) == at(13, 7))
    }

    @Test("An edit at 20:00 leaves tonight on the old schedule; one at 10:00 changes tonight")
    func cutOff() {
        var evening = ScheduleHistory()
        evening.scheduleChanged(from: .standard, at: at(12, 20), calendar: calendar)
        #expect(evening.schedule(for: night(12), current: late) == .standard)
        #expect(evening.schedule(for: night(13), current: late) == late)
        var morning = ScheduleHistory()
        morning.scheduleChanged(from: .standard, at: at(12, 10), calendar: calendar)
        #expect(morning.schedule(for: night(12), current: late) == late)
        #expect(morning.schedule(for: night(11), current: late) == .standard)
        #expect(morning.times(for: night(11), current: late, calendar: calendar).wake == at(12, 7))
        #expect(morning.times(for: night(12), current: late, calendar: calendar).wake == at(13, 8))
    }

    @Test("Entries more than a week old are let go, and never more than 64 are kept")
    func pruning() {
        var history = ScheduleHistory()
        history.scheduleChanged(from: .standard, at: at(1, 20), calendar: calendar)
        history.scheduleChanged(from: late, at: at(12, 20), calendar: calendar)
        #expect(history.pastSchedules.map(\.schedule) == [late])
        var many = ScheduleHistory()
        for _ in 0 ..< 70 { many.scheduleChanged(from: .standard, at: at(12, 20), calendar: calendar) }
        #expect(many.pastSchedules.count == 64)
    }

    @Test("A collection saved with the whole sleep ledger under \"nights\" keeps its bedtime history and loses the rest")
    func oldLedgerLoads() throws {
        let json = #"""
        {"pending":[],"settledThrough":"2026-10-10","recent":[],"steadyWeeks":[],"sawAsleepTime":true,
         "pastSchedules":[{"through":"2026-10-11","schedule":{"bedtime":{"hour":23,"minute":0},"wake":{"hour":7,"minute":0},"windDownMinutes":45}}]}
        """#
        let history = try JSONDecoder().decode(ScheduleHistory.self, from: Data(json.utf8))
        #expect(history.pastSchedules.map(\.through) == [night(11)])
        #expect(history.pastSchedules.first?.schedule == .standard)
        let saved = try JSONSerialization.jsonObject(with: JSONEncoder().encode(history)) as? [String: Any]
        #expect(saved?.keys.sorted() == ["pastSchedules"])
    }

    @Test("Unreadable history decodes as empty")
    func tolerant() throws {
        let history = try JSONDecoder().decode(ScheduleHistory.self, from: Data(#"{"pastSchedules":7}"#.utf8))
        #expect(history.pastSchedules.isEmpty)
    }
}
