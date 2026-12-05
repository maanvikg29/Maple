import Foundation

/// Maple's local notifications: a session's end and the opt-in study reminder. There is no morning notification
/// (rewards.md; focus spec §8), so a waiting leaf is only ever shown in the app. The wind-down reminder went with
/// sleep (28 Nov 2026); `NotificationScheduler` clears any an older build left behind.
public enum ReminderKind: String, Sendable, Hashable, CaseIterable {
    /// "Session done · Study, 50 minutes" at a running session's planned end (F1 design §6, F1-16).
    case sessionEnd
    /// "Ready to study?", once a day at the member's time, in the Day phase; off by default (F1-4).
    case studyReminder

    /// Every identifier Maple schedules starts with this, so rescheduling touches nothing else.
    public static let identifierPrefix = "maple.reminder."

    /// The prefix of this kind's identifiers ("maple.reminder.studyReminder.").
    public var identifierPrefix: String { Self.identifierPrefix + rawValue + "." }

    /// The notification thread, so iOS stacks each kind on its own.
    public var threadID: String { "maple." + rawValue }

    /// The kind a Maple identifier belongs to; nil for anything else.
    public init?(identifier: String) {
        guard let kind = Self.allCases.first(where: { identifier.hasPrefix($0.identifierPrefix) }) else { return nil }
        self = kind
    }

    /// A running session's end reminder: "maple.reminder.sessionEnd.<the session's id, lowercased>".
    public static func sessionEndIdentifier(for session: UUID) -> String {
        ReminderKind.sessionEnd.identifierPrefix + session.uuidString.lowercased()
    }

    /// The session a session-end identifier names, so tapping it opens that session's receipt; nil for any other
    /// identifier.
    public static func session(inSessionEndIdentifier identifier: String) -> UUID? {
        let prefix = ReminderKind.sessionEnd.identifierPrefix
        guard identifier.hasPrefix(prefix) else { return nil }
        return UUID(uuidString: String(identifier.dropFirst(prefix.count)))
    }
}

/// How a notification arrives (`UNNotificationInterruptionLevel`, without importing UserNotifications).
public enum ReminderInterruption: String, Sendable, Hashable {
    /// Silent: no sound, the screen stays dark; it waits on the Lock Screen and in Notification Center.
    case passive
    /// The usual alert, which Focus modes (Sleep included) may hold back.
    case active
}

/// One local notification to schedule.
public struct ReminderRequest: Sendable, Hashable, Identifiable {
    /// Deterministic: the kind and what it belongs to ("maple.reminder.studyReminder.2026-10-12", named by its day; a
    /// session's end by the session), so rescheduling replaces a request rather than adding a second one.
    public var id: String
    public var kind: ReminderKind
    public var fireDate: Date
    /// The fire date as a local wall-clock time (year to second, no time zone), so the reminder keeps its local
    /// time if the member's time zone changes before Maple reschedules.
    public var fireComponents: DateComponents
    public var title: String
    public var body: String
    public var threadID: String
    public var interruption: ReminderInterruption
    /// The default notification sound; false for a silent one.
    public var playsSound: Bool
    /// Fires after the real time left rather than at a wall-clock time, so a clock or time-zone change can't move it
    /// (a session's end).
    public var isAbsolute: Bool

    /// - Parameter calendar: The member's calendar, which turns `fireDate` into its local wall-clock time.
    public init(
        id: String, kind: ReminderKind, fireDate: Date, calendar: Calendar, title: String, body: String,
        threadID: String, interruption: ReminderInterruption, playsSound: Bool, isAbsolute: Bool = false
    ) {
        self.id = id
        self.kind = kind
        self.fireDate = fireDate
        fireComponents = calendar.dateComponents([.year, .month, .day, .hour, .minute, .second], from: fireDate)
        self.title = title
        self.body = body
        self.threadID = threadID
        self.interruption = interruption
        self.playsSound = playsSound
        self.isAbsolute = isAbsolute
    }
}

/// Which reminders the member wants (Settings). A session's end is on until turned off; the study reminder is off
/// until the member picks its time. Nothing is sent until iOS allows Maple's notifications.
public struct ReminderSettings: Sendable, Hashable {
    public var sessionEnd: Bool
    /// The study reminder's time; nil when it is off.
    public var studyReminder: ClockTime?

    public init(sessionEnd: Bool = true, studyReminder: ClockTime? = nil) {
        self.sessionEnd = sessionEnd
        self.studyReminder = studyReminder
    }

    public static let allOn = ReminderSettings()
    public static let allOff = ReminderSettings(sessionEnd: false, studyReminder: nil)

    public func allows(_ kind: ReminderKind) -> Bool {
        switch kind {
        case .sessionEnd: sessionEnd
        case .studyReminder: studyReminder != nil
        }
    }
}

/// The reminder's words (calm, sentence case, one short line each, no emoji or exclamation marks, never guilt).
public enum ReminderCopy {
    public static let sessionDoneTitle = "Session done"
    public static let timerDoneTitle = "Timer done"
    public static let studyTitle = "Ready to study?"
    public static let studyBody = "Your apps can rest for a while."

    /// "Study, 50 minutes", or "50 minutes" for a plain timer. Fixed when the session starts, so it never says "saved".
    public static func sessionEndBody(presetName: String, minutes: Int, isPlainTimer: Bool) -> String {
        isPlainTimer ? "\(minutes) minutes" : "\(presetName), \(minutes) minutes"
    }
}

/// The local notifications Maple should have scheduled right now. Pure: the app builds the input from its stores,
/// and `NotificationScheduler` replaces Maple's pending requests with `requests`.
///
/// Rules:
/// - **Session end** at a running session's planned end, with an absolute trigger.
/// - **Study reminder** (opt-in) once a day at the member's time, only in the Day phase, skipped on a day a session started.
/// - Only within the next 7 days (`horizonDays`), well under iOS's 64 pending requests.
/// - Turned off, it schedules nothing.
public struct ReminderPlan: Sendable, Equatable {
    /// Days ahead the plan covers.
    public static let horizonDays = 7

    /// The session running now, for its end reminder.
    public struct RunningSession: Sendable, Hashable {
        public var id: UUID
        public var plannedEnd: Date
        public var presetName: String
        public var plannedMinutes: Int
        public var isPlainTimer: Bool
        /// An evening session: its end, at the wake time, says good morning (`EveningSession`).
        public var isEvening: Bool
        /// An evening session that ends while it is still night (a timer started on the clock at night): its end says
        /// the timer is done, not good morning.
        public var endsBeforeMorning: Bool

        public init(
            id: UUID, plannedEnd: Date, presetName: String, plannedMinutes: Int, isPlainTimer: Bool, isEvening: Bool = false,
            endsBeforeMorning: Bool = false
        ) {
            self.id = id
            self.plannedEnd = plannedEnd
            self.presetName = presetName
            self.plannedMinutes = plannedMinutes
            self.isPlainTimer = isPlainTimer
            self.isEvening = isEvening
            self.endsBeforeMorning = endsBeforeMorning
        }
    }

    public struct Input: Sendable {
        public var settings: ReminderSettings
        public var now: Date
        /// The member's calendar, for naming days and placing the study reminder.
        public var calendar: Calendar
        public var locale: Locale
        /// The weekly schedule, for the study reminder's Day phase.
        public var schedule: WeeklySleepSchedule
        public var runningSession: RunningSession?
        /// When the latest session started: the study reminder skips that day.
        public var lastSessionStart: Date?

        public init(
            settings: ReminderSettings, now: Date,
            calendar: Calendar, locale: Locale, schedule: WeeklySleepSchedule = .standard,
            runningSession: RunningSession? = nil, lastSessionStart: Date? = nil
        ) {
            self.settings = settings
            self.now = now
            self.calendar = calendar
            self.locale = locale
            self.schedule = schedule
            self.runningSession = runningSession
            self.lastSessionStart = lastSessionStart
        }
    }

    /// What to schedule, in fire order.
    public let requests: [ReminderRequest]

    public init(requests: [ReminderRequest]) {
        self.requests = requests
    }

    /// Nothing scheduled, nothing cleared.
    public static let empty = ReminderPlan(requests: [])

    public init(_ input: Input) {
        let horizon = input.now.addingTimeInterval(TimeInterval(Self.horizonDays) * 24 * 3600)
        var requests: [ReminderRequest] = []
        if let end = Self.sessionEnd(input: input), end.fireDate > input.now, end.fireDate <= horizon {
            requests.append(end)
        }
        for study in Self.studyReminders(input: input) where study.fireDate > input.now && study.fireDate <= horizon {
            requests.append(study)
        }

        self.requests = requests.sorted { ($0.fireDate, $0.id) < ($1.fireDate, $1.id) }
    }

    // MARK: Rules

    private static func sessionEnd(input: Input) -> ReminderRequest? {
        guard input.settings.sessionEnd, let session = input.runningSession else { return nil }
        let kind = ReminderKind.sessionEnd
        let title: String
        let body: String
        if session.isEvening, session.endsBeforeMorning {
            // Nothing was earned, so not "Session done"; and it isn't morning.
            title = ReminderCopy.timerDoneTitle
            body = session.isPlainTimer
                ? ReminderCopy.sessionEndBody(presetName: session.presetName, minutes: session.plannedMinutes, isPlainTimer: true)
                : EveningSession.notificationBody(locksApps: true)
        } else if session.isEvening {
            title = EveningSession.notificationTitle
            body = EveningSession.notificationBody(locksApps: !session.isPlainTimer)
        } else {
            title = session.isPlainTimer ? ReminderCopy.timerDoneTitle : ReminderCopy.sessionDoneTitle
            body = ReminderCopy.sessionEndBody(presetName: session.presetName, minutes: session.plannedMinutes,
                                               isPlainTimer: session.isPlainTimer)
        }
        return ReminderRequest(
            id: ReminderKind.sessionEndIdentifier(for: session.id), kind: kind, fireDate: session.plannedEnd,
            calendar: input.calendar, title: title, body: body,
            threadID: kind.threadID, interruption: .active, playsSound: true, isAbsolute: true
        )
    }

    /// One a day at the member's time while it falls in the Day phase, skipping the day the latest session started.
    private static func studyReminders(input: Input) -> [ReminderRequest] {
        guard let time = input.settings.studyReminder else { return [] }
        let calendar = input.calendar
        let today = LocalDay(input.now, calendar: calendar)
        let startedDay = input.lastSessionStart.map { LocalDay($0, calendar: calendar) }
        let kind = ReminderKind.studyReminder
        return (0...horizonDays).compactMap { offset -> ReminderRequest? in
            let day = today.adding(days: offset, calendar: calendar)
            guard day != startedDay,
                  let fire = calendar.date(bySettingHour: time.hour, minute: time.minute, second: 0, of: day.startDate(in: calendar)),
                  NowPhase.resolve(date: fire, weekly: input.schedule, calendar: calendar) == .day
            else { return nil }
            return ReminderRequest(
                id: kind.identifierPrefix + day.description, kind: kind, fireDate: fire, calendar: calendar,
                title: ReminderCopy.studyTitle, body: ReminderCopy.studyBody, threadID: kind.threadID,
                interruption: .active, playsSound: true
            )
        }
    }
}
