import Foundation
import Testing
import UserNotifications
@testable import MapleCore
@testable import MapleServices

/// A notification center that keeps its requests in memory and records what was asked of it.
@MainActor
final class FakeNotificationCenter: NotificationCentering {
    var status: ReminderAuthorization
    /// What the prompt answers.
    var grants = true
    private(set) var prompts = 0
    private(set) var pending: [String: (request: ReminderRequest, trigger: ReminderTrigger)] = [:]
    var delivered: [String] = []
    private(set) var removedDelivered: [String] = []
    private(set) var adds = 0

    init(status: ReminderAuthorization = .allowed, pending others: [String] = []) {
        self.status = status
        for identifier in others {
            let request = ReminderRequest(
                id: identifier, kind: .studyReminder, fireDate: .distantFuture, calendar: utc, title: "", body: "",
                threadID: "", interruption: .active, playsSound: false
            )
            pending[identifier] = (request, .after(60))
        }
    }

    func authorization() async -> ReminderAuthorization { status }

    func requestAuthorization() async throws -> Bool {
        prompts += 1
        status = grants ? .allowed : .denied
        return grants
    }

    func pendingIdentifiers() async -> [String] { Array(pending.keys) }
    func deliveredIdentifiers() async -> [String] { delivered }

    func removePending(_ identifiers: [String]) {
        for identifier in identifiers { pending[identifier] = nil }
    }

    func removeDelivered(_ identifiers: [String]) {
        removedDelivered += identifiers
        delivered.removeAll { identifiers.contains($0) }
    }

    func add(_ request: ReminderRequest, trigger: ReminderTrigger) async throws {
        // A real center answers later: let other work run in between, as it would.
        await Task.yield()
        adds += 1
        pending[request.id] = (request, trigger)
    }

    var mapleIdentifiers: Set<String> { Set(pending.keys.filter { $0.hasPrefix(ReminderKind.identifierPrefix) }) }
}

@Suite("Notification scheduler")
@MainActor
struct NotificationSchedulerTests {
    private let now = at(2026, 10, 12, 21)

    /// The study reminder at 16:00: from 21:00 on the 12th, the next seven afternoons.
    private func plan(at date: Date, settings: ReminderSettings = ReminderSettings(studyReminder: ClockTime(hour: 16))) -> ReminderPlan {
        ReminderPlan(.init(settings: settings, now: date, calendar: utc, locale: Locale(identifier: "en_GB")))
    }

    @Test("Rescheduling leaves exactly the plan's requests pending, at their wall-clock times")
    func reschedule() async throws {
        let center = FakeNotificationCenter()
        let scheduler = NotificationScheduler(center: center, clock: .fixed(now))
        let plan = plan(at: now)
        await scheduler.reschedule(plan: plan)
        #expect(center.mapleIdentifiers == Set(plan.requests.map(\.id)))
        #expect(center.mapleIdentifiers.count == 7)
        #expect(scheduler.scheduled == plan.requests)
        let tomorrow = try #require(center.pending["maple.reminder.studyReminder.2026-10-13"])
        #expect(tomorrow.trigger == .date(DateComponents(year: 2026, month: 10, day: 13, hour: 16, minute: 0, second: 0)))
        #expect(tomorrow.request.interruption == .active)
    }

    @Test("A session's end is scheduled after its real time left, and goes when the session does")
    func sessionEnd() async throws {
        let center = FakeNotificationCenter()
        let scheduler = NotificationScheduler(center: center, clock: .fixed(now))
        let running = ReminderPlan.RunningSession(id: UUID(), plannedEnd: now.addingTimeInterval(50 * 60), presetName: "Study",
                                                  plannedMinutes: 50, isPlainTimer: false)
        let withSession = ReminderPlan(.init(
            settings: .allOn, now: now,
            calendar: utc, locale: Locale(identifier: "en_GB"), runningSession: running
        ))
        await scheduler.reschedule(plan: withSession)
        let end = try #require(center.pending.values.first { $0.request.kind == .sessionEnd })
        #expect(end.trigger == .after(50 * 60))
        await scheduler.reschedule(plan: plan(at: now))
        #expect(!center.pending.values.contains { $0.request.kind == .sessionEnd })
    }

    @Test("A session's end counts its time left from the moment the plan was made for, not the scheduler's clock")
    func trustedNow() async throws {
        let center = FakeNotificationCenter()
        // The member has set the clock an hour forward; the session store's trusted time is still `now`.
        let scheduler = NotificationScheduler(center: center, clock: .fixed(now.addingTimeInterval(3600)))
        let running = ReminderPlan.RunningSession(id: UUID(), plannedEnd: now.addingTimeInterval(50 * 60), presetName: "Study",
                                                  plannedMinutes: 50, isPlainTimer: false)
        let withSession = ReminderPlan(.init(
            settings: .allOn, now: now,
            calendar: utc, locale: Locale(identifier: "en_GB"), runningSession: running
        ))
        await scheduler.reschedule(plan: withSession, now: now)
        let end = try #require(center.pending.values.first { $0.request.kind == .sessionEnd })
        #expect(end.trigger == .after(50 * 60))
        // On the moved clock alone the end looks past, and it would be dropped.
        await scheduler.reschedule(plan: withSession)
        #expect(!center.pending.values.contains { $0.request.kind == .sessionEnd })
    }

    @Test("Rescheduling again replaces rather than duplicates, and drops what the plan no longer has")
    func replaces() async {
        let center = FakeNotificationCenter()
        let scheduler = NotificationScheduler(center: center, clock: .fixed(now))
        await scheduler.reschedule(plan: plan(at: now))
        await scheduler.reschedule(plan: plan(at: now))
        #expect(center.mapleIdentifiers.count == 7)
        // The study reminder turned off: nothing is left.
        await scheduler.reschedule(plan: plan(at: now, settings: .allOff))
        #expect(center.mapleIdentifiers.isEmpty)
    }

    @Test("A morning reminder left pending by an earlier build is removed")
    func leftoverMorningReminderRemoved() async {
        let center = FakeNotificationCenter(pending: ["maple.reminder.morningLeaf.2026-10-12"])
        let scheduler = NotificationScheduler(center: center, clock: .fixed(now))
        await scheduler.reschedule(plan: plan(at: now))
        #expect(center.pending["maple.reminder.morningLeaf.2026-10-12"] == nil)
        #expect(center.mapleIdentifiers.count == 7)
    }

    @Test("Other identifiers are never touched")
    func onlyMaple() async {
        let center = FakeNotificationCenter(pending: ["com.example.other", "focus.session"])
        let scheduler = NotificationScheduler(center: center, clock: .fixed(now))
        await scheduler.reschedule(plan: plan(at: now, settings: .allOff))
        #expect(Set(center.pending.keys) == ["com.example.other", "focus.session"])
    }

    @Test("Nothing is scheduled until iOS allows it, and anything left over is removed")
    func needsPermission() async {
        let center = FakeNotificationCenter(status: .allowed)
        let scheduler = NotificationScheduler(center: center, clock: .fixed(now))
        await scheduler.reschedule(plan: plan(at: now))
        #expect(center.mapleIdentifiers.count == 7)
        center.status = .denied
        await scheduler.reschedule(plan: plan(at: now))
        #expect(scheduler.authorization == .denied)
        #expect(center.mapleIdentifiers.isEmpty)
        #expect(scheduler.scheduled.isEmpty)

        let undecided = FakeNotificationCenter(status: .notDetermined)
        let fresh = NotificationScheduler(center: undecided, clock: .fixed(now))
        await fresh.reschedule(plan: plan(at: now))
        #expect(undecided.mapleIdentifiers.isEmpty)
        #expect(undecided.prompts == 0)
    }

    @Test("Never more than the next 7 days, whatever the plan holds")
    func horizon() async {
        let center = FakeNotificationCenter()
        let scheduler = NotificationScheduler(center: center, clock: .fixed(now))
        let far = ReminderRequest(
            id: "maple.reminder.studyReminder.2026-10-30", kind: .studyReminder, fireDate: at(2026, 10, 30, 16), calendar: utc,
            title: "Ready to study?", body: "Your apps can rest for a while.", threadID: "maple.studyReminder", interruption: .active, playsSound: true
        )
        let past = ReminderRequest(
            id: "maple.reminder.studyReminder.2026-10-01", kind: .studyReminder, fireDate: at(2026, 10, 1, 16), calendar: utc,
            title: "Ready to study?", body: "Your apps can rest for a while.", threadID: "maple.studyReminder", interruption: .active, playsSound: true
        )
        await scheduler.reschedule(plan: ReminderPlan(requests: [far, past]))
        #expect(center.mapleIdentifiers.isEmpty)
    }

    @Test("Two reschedules at once never interleave: the later plan wins")
    func serialised() async {
        let center = FakeNotificationCenter()
        let scheduler = NotificationScheduler(center: center, clock: .fixed(now))
        let first = Task { await scheduler.reschedule(plan: plan(at: now)) }
        let second = Task { await scheduler.reschedule(plan: plan(at: now, settings: .allOff)) }
        await first.value
        await second.value
        #expect(center.mapleIdentifiers.isEmpty)
    }

    @Test("A delivered wind-down banner from an older build is cleared; others stay")
    func legacyWindDownCleared() async {
        let center = FakeNotificationCenter()
        let sessionEnd = ReminderKind.sessionEndIdentifier(for: UUID())
        center.delivered = ["maple.reminder.windDown.2026-10-11", "com.example.other", sessionEnd]
        let scheduler = NotificationScheduler(center: center, clock: .fixed(at(2026, 10, 12, 12)))
        await scheduler.reschedule(plan: plan(at: at(2026, 10, 12, 12)))
        #expect(center.removedDelivered == ["maple.reminder.windDown.2026-10-11"])
        #expect(center.delivered == ["com.example.other", sessionEnd])
    }

    @Test("A wind-down reminder left pending by an older build is removed")
    func legacyWindDownPending() async {
        let center = FakeNotificationCenter(pending: ["maple.reminder.windDown.2026-10-12"])
        let scheduler = NotificationScheduler(center: center, clock: .fixed(now))
        await scheduler.reschedule(plan: plan(at: now))
        #expect(center.pending["maple.reminder.windDown.2026-10-12"] == nil)
    }

    @Test("The prompt asks once at a time and reports the answer")
    func prompt() async {
        let center = FakeNotificationCenter(status: .notDetermined)
        let scheduler = NotificationScheduler(center: center, clock: .fixed(now))
        #expect(await scheduler.requestAuthorization())
        #expect(scheduler.authorization == .allowed)
        #expect(center.prompts == 1)

        let declining = FakeNotificationCenter(status: .notDetermined)
        declining.grants = false
        let other = NotificationScheduler(center: declining, clock: .fixed(now))
        #expect(await other.requestAuthorization() == false)
        #expect(other.authorization == .denied)
    }

    @Test("DEBUG demo launches never touch the member's reminders")
    func demoLaunchesDontSchedule() async {
        let center = FakeNotificationCenter()
        let scheduler = NotificationScheduler(center: center, clock: .fixed(now))
        scheduler.schedulesReminders = false
        await scheduler.reschedule(plan: plan(at: now))
        #expect(center.adds == 0)
        #expect(center.mapleIdentifiers.isEmpty)
    }

    @Test("iOS's authorization states map onto Maple's three")
    func authorizationMapping() {
        #expect(ReminderAuthorization(.notDetermined) == .notDetermined)
        #expect(ReminderAuthorization(.denied) == .denied)
        #expect(ReminderAuthorization(.authorized) == .allowed)
        #expect(ReminderAuthorization(.provisional) == .allowed)
        #expect(ReminderAuthorization(.ephemeral) == .allowed)
    }
}

@Suite("Reminder settings")
@MainActor
struct ReminderSettingsTests {
    @Test("The session-end switch is on and the study reminder off by default; both are saved")
    func focusReminders() throws {
        let url = try temporaryDirectory().appendingPathComponent(AppSettings.file)
        let settings = AppSettings(storage: JSONStorage(.file(url)), regionCode: "GB")
        #expect(settings.sessionEndReminder)
        #expect(settings.studyReminderTime == nil)
        #expect(settings.reminders == .allOn)
        settings.sessionEndReminder = false
        settings.studyReminderTime = ClockTime(hour: 16)
        let reloaded = AppSettings(storage: JSONStorage(.file(url)), regionCode: "GB")
        #expect(reloaded.reminders == ReminderSettings(sessionEnd: false, studyReminder: ClockTime(hour: 16)))
        let old = #"{"version":1,"hemisphere":"northern","sleepGoalMinutes":450,"revealSound":false,"windDownReminder":true}"#
        let snapshot = try JSONDecoder().decode(SettingsSnapshot.self, from: Data(old.utf8))
        #expect(snapshot.sessionEndReminder)
        #expect(snapshot.studyReminder == nil)
    }

    @Test("Reminder inputs come from the stores")
    func inputs() {
        let collection = CollectionStore(storage: JSONStorage(.memory), context: testContext, now: at(2026, 10, 12, 9))
        let schedule = ScheduleStore(storage: JSONStorage(.memory), collection: collection)
        let settings = AppSettings(storage: JSONStorage(.memory), regionCode: "GB")
        let running = ReminderPlan.RunningSession(id: UUID(), plannedEnd: at(2026, 10, 12, 14, 50), presetName: "Study",
                                                  plannedMinutes: 50, isPlainTimer: false)
        let plan = ReminderInputs.plan(collection: collection, schedule: schedule, settings: settings,
                                       runningSession: running, lastSessionStart: nil, now: at(2026, 10, 12, 14),
                                       locale: Locale(identifier: "en_GB"))
        #expect(plan.requests.map(\.kind) == [.sessionEnd])
    }

    @Test("A settings file from before the reminders existed loads, with the session's end on")
    func olderFile() throws {
        let old = #"{"version":1,"hemisphere":"southern","sleepGoalMinutes":480,"revealSound":true}"#
        let snapshot = try JSONDecoder().decode(SettingsSnapshot.self, from: Data(old.utf8))
        #expect(snapshot.sessionEndReminder)
        #expect(snapshot.hemisphere == .southern)
        let roundTrip = try JSONDecoder().decode(SettingsSnapshot.self, from: JSONEncoder().encode(snapshot))
        #expect(roundTrip == snapshot)
    }

    @Test("A settings file with the old morning-leaf switch still loads, and the switch is dropped on save")
    func olderFileWithMorningSwitch() throws {
        let old = #"{"version":1,"hemisphere":"northern","sleepGoalMinutes":450,"revealSound":false,"windDownReminder":false,"morningLeafReminder":true}"#
        let snapshot = try JSONDecoder().decode(SettingsSnapshot.self, from: Data(old.utf8))
        #expect(snapshot.hemisphere == .northern)
        let saved = String(decoding: try JSONEncoder().encode(snapshot), as: UTF8.self)
        #expect(!saved.contains("morningLeaf"))
    }

    @Test("A settings file with the old wind-down reminder loads, and saving drops the key")
    func oldSleepKeysDropped() throws {
        let json = #"{"version":1,"sleepGoalMinutes":480,"windDownReminder":false,"sessionEndReminder":false}"#
        let settings = try JSONDecoder().decode(SettingsSnapshot.self, from: Data(json.utf8))
        #expect(settings.sessionEndReminder == false)
        let saved = try JSONSerialization.jsonObject(with: JSONEncoder().encode(settings)) as? [String: Any]
        #expect(saved?["windDownReminder"] == nil)
    }
}
