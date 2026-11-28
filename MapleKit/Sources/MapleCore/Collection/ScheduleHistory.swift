import Foundation

/// The schedules that judged past nights, so a bedtime edit applies from the next night: an edit made after 18:00
/// leaves tonight on the old schedule (rewards.md: "Schedule edits apply from the next night"). The time-saved window
/// and the streak's day read it (`CollectionSnapshot.focusWindow`).
///
/// All that is left of the sleep ledger (no sleep in Maple, 28 Nov 2026). It is saved under the collection's "nights"
/// key, as the ledger was, with only the ledger's `pastSchedules` array, so older files load as they are.
public struct ScheduleHistory: Sendable, Hashable {
    /// A schedule that was replaced, and the last night it judged. One saved before weekend schedules existed decodes
    /// as the same schedule every night (`WeeklySleepSchedule`'s coding).
    public struct PastSchedule: Codable, Sendable, Hashable {
        public var through: LocalDay
        public var schedule: WeeklySleepSchedule

        public init(through: LocalDay, schedule: WeeklySleepSchedule) {
            self.through = through
            self.schedule = schedule
        }
    }

    /// Oldest first.
    public private(set) var pastSchedules: [PastSchedule]

    static let kept = 64
    /// Nothing reads a night more than two days back (`AwakeWindow.frozen`); a week leaves room.
    static let keptNights = 7

    public init(pastSchedules: [PastSchedule] = []) {
        self.pastSchedules = pastSchedules
    }

    /// The night `date` belongs to: the evening it began on (nights run 18:00 to 18:00).
    public static func night(containing date: Date, calendar: Calendar) -> LocalDay {
        LocalDay(calendar.date(byAdding: .hour, value: -18, to: date) ?? date, calendar: calendar)
    }

    /// `time` on `night`: that evening, or the next morning for a time before 18:00.
    public static func date(_ time: ClockTime, on night: LocalDay, calendar: Calendar) -> Date {
        let day = time.hour >= 18 ? night : night.adding(days: 1, calendar: calendar)
        let parts = DateComponents(year: day.year, month: day.month, day: day.day, hour: time.hour, minute: time.minute)
        return calendar.date(from: parts) ?? day.startDate(in: calendar)
    }

    /// A schedule was replaced at `date`: nights that had begun by then (the 18:00 cut-off) keep `old`.
    public mutating func scheduleChanged(from old: WeeklySleepSchedule, at date: Date, calendar: Calendar) {
        let through = Self.night(containing: date, calendar: calendar)
        let oldest = through.adding(days: -Self.keptNights, calendar: calendar)
        pastSchedules.removeAll { $0.through < oldest }
        pastSchedules.append(PastSchedule(through: through, schedule: old))
        if pastSchedules.count > Self.kept {
            pastSchedules.removeFirst(pastSchedules.count - Self.kept)
        }
    }

    /// The weekly schedule that judges `night`: the one in force at 18:00 that evening.
    public func schedule(for night: LocalDay, current: WeeklySleepSchedule) -> WeeklySleepSchedule {
        pastSchedules.first { $0.through >= night }?.schedule ?? current
    }

    /// `night`'s bedtime and wake as it is judged: the weekly schedule in force at 18:00 that evening, and within it
    /// the night's own variant (a night waking into a weekend day uses the weekend schedule), in `calendar`.
    public func times(for night: LocalDay, current: WeeklySleepSchedule, calendar: Calendar) -> NightTimes {
        schedule(for: night, current: current).times(forNight: night, calendar: calendar)
    }
}

// MARK: - Codable (tolerant: an unreadable history is empty, never failing the collection)

extension ScheduleHistory: Codable {
    private enum CodingKeys: String, CodingKey {
        case pastSchedules
    }

    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.init(pastSchedules: (try? c.decodeIfPresent([PastSchedule].self, forKey: .pastSchedules)) ?? [])
    }

    public func encode(to encoder: any Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(pastSchedules, forKey: .pastSchedules)
    }
}
