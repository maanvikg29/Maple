import Foundation
import Testing
@testable import MapleCore

private extension ReminderPlan {
    func of(_ kind: ReminderKind) -> [ReminderRequest] { requests.filter { $0.kind == kind } }
}

@Suite("Reminder plan")
struct ReminderPlanTests {
    @Test("Identifiers are deterministic, so rescheduling replaces instead of duplicating")
    func deterministic() {
        let settings = ReminderSettings(studyReminder: ClockTime(hour: 16))
        let running = ReminderPlan.RunningSession(id: FocusFixtures.session, plannedEnd: at(2026, 10, 12, 9, 50),
                                                  presetName: "Study", plannedMinutes: 50, isPlainTimer: false)
        func plan(_ now: Date) -> ReminderPlan {
            ReminderPlan(.init(settings: settings, now: now, calendar: utc, locale: enGB, runningSession: running))
        }
        let first = plan(at(2026, 10, 12, 9))
        #expect(first == plan(at(2026, 10, 12, 9)))
        #expect(first.requests.count == 8)                              // the session's end and seven study days
        // An hour later the same days keep the same identifiers.
        #expect(Set(plan(at(2026, 10, 12, 9, 30)).requests.map(\.id)).isSubset(of: Set(first.requests.map(\.id))))
        #expect(first.requests.allSatisfy { $0.id.hasPrefix(ReminderKind.identifierPrefix) })
    }

    @Test("Identifiers name their kind; anything else isn't Maple's, wind-down's included")
    func kinds() {
        #expect(ReminderKind.allCases == [.sessionEnd, .studyReminder])
        #expect(ReminderKind(identifier: "maple.reminder.studyReminder.2026-10-12") == .studyReminder)
        #expect(ReminderKind(identifier: "maple.reminder.windDown.2026-10-12") == nil)
        #expect(ReminderKind(identifier: "maple.reminder.morningLeaf.2026-10-12") == nil)
        #expect(ReminderKind(identifier: "maple.reminder.other") == nil)
        #expect(ReminderKind(identifier: "com.example.windDown") == nil)
    }

    @Test("Turned off, it schedules nothing")
    func allOff() {
        let running = ReminderPlan.RunningSession(id: FocusFixtures.session, plannedEnd: at(2026, 10, 12, 9, 50),
                                                  presetName: "Study", plannedMinutes: 50, isPlainTimer: false)
        let plan = ReminderPlan(.init(settings: .allOff, now: at(2026, 10, 12, 9), calendar: utc, locale: enGB,
                                      runningSession: running))
        #expect(plan.requests.isEmpty)
    }

    @Test("Copy is calm: one short line each, no exclamation marks, no emoji")
    func copy() {
        let lines = [
            ReminderCopy.sessionDoneTitle, ReminderCopy.timerDoneTitle, ReminderCopy.studyTitle, ReminderCopy.studyBody,
            ReminderCopy.sessionEndBody(presetName: "Study", minutes: 50, isPlainTimer: false),
            ReminderCopy.sessionEndBody(presetName: "Study", minutes: 50, isPlainTimer: true),
        ]
        for line in lines {
            #expect(!line.contains("!"))
            #expect(line.count <= 32)
            #expect(wordCount(line) <= 7)
            #expect(line.unicodeScalars.allSatisfy { !$0.properties.isEmojiPresentation })
            #expect(line.first?.isUppercase == true || line.first?.isNumber == true)
        }
    }
}

@Suite("Session and study reminders")
struct FocusReminderTests {
    private func plan(
        now: Date, settings: ReminderSettings = .allOn, running: ReminderPlan.RunningSession? = nil, lastStart: Date? = nil
    ) -> ReminderPlan {
        ReminderPlan(.init(
            settings: settings, now: now, calendar: utc, locale: enGB, schedule: .standard, runningSession: running,
            lastSessionStart: lastStart
        ))
    }

    private func session(endingAt end: Date, plain: Bool = false) -> ReminderPlan.RunningSession {
        ReminderPlan.RunningSession(id: FocusFixtures.session, plannedEnd: end, presetName: "Study", plannedMinutes: 50, isPlainTimer: plain)
    }

    @Test("A running session's end is one absolute request, even after bedtime")
    func sessionEnd() throws {
        let result = plan(now: at(2026, 10, 12, 22, 50), running: session(endingAt: at(2026, 10, 12, 23, 40)))
        let end = try #require(result.of(.sessionEnd).first)
        #expect(result.of(.sessionEnd).count == 1)
        #expect(end.fireDate == at(2026, 10, 12, 23, 40))
        #expect(end.isAbsolute)
        #expect(end.id == "maple.reminder.sessionEnd.\(FocusFixtures.session.uuidString.lowercased())")
        #expect(end.title == "Session done")
        #expect(end.body == "Study, 50 minutes")
        let timer = try #require(plan(now: at(2026, 10, 12, 14), running: session(endingAt: at(2026, 10, 12, 14, 50), plain: true)).of(.sessionEnd).first)
        #expect(timer.title == "Timer done")
        #expect(timer.body == "50 minutes")
    }

    @Test("An evening session's end says good morning: the apps are open again")
    func eveningEnd() throws {
        var running = session(endingAt: at(2026, 10, 13, 7))
        running.isEvening = true
        let end = try #require(plan(now: at(2026, 10, 12, 22, 30), running: running).of(.sessionEnd).first)
        #expect(end.fireDate == at(2026, 10, 13, 7))
        #expect(end.title == "Good morning")
        #expect(end.body == "Your apps are open again.")
    }

    @Test("A session's end is named by its id, and the name gives the id back, so a tap opens its receipt")
    func sessionEndIdentifier() {
        let id = FocusFixtures.session
        let name = ReminderKind.sessionEndIdentifier(for: id)
        #expect(name == "maple.reminder.sessionEnd.\(id.uuidString.lowercased())")
        #expect(ReminderKind(identifier: name) == .sessionEnd)
        #expect(ReminderKind.session(inSessionEndIdentifier: name) == id)
        #expect(ReminderKind.session(inSessionEndIdentifier: "maple.reminder.windDown.2026-10-12") == nil)
        #expect(ReminderKind.session(inSessionEndIdentifier: "maple.reminder.sessionEnd.demo") == nil)
        #expect(ReminderKind.session(inSessionEndIdentifier: "com.example.\(id.uuidString)") == nil)
    }

    @Test("No end reminder when it's switched off or the end has passed")
    func noSessionEnd() {
        let running = session(endingAt: at(2026, 10, 12, 14, 50))
        #expect(plan(now: at(2026, 10, 12, 14), settings: ReminderSettings(sessionEnd: false), running: running).of(.sessionEnd).isEmpty)
        #expect(plan(now: at(2026, 10, 12, 14, 51), running: running).of(.sessionEnd).isEmpty)
    }

    @Test("The study reminder comes once a day in the Day phase, skipping days a session has started")
    func study() {
        let settings = ReminderSettings(studyReminder: ClockTime(hour: 16))
        let week = plan(now: at(2026, 10, 12, 9), settings: settings).of(.studyReminder)
        #expect(week.count == 7)
        #expect(week.first?.fireDate == at(2026, 10, 12, 16))
        #expect(week.first?.title == "Ready to study?")
        #expect(week.first?.body == "Your apps can rest for a while.")
        #expect(!(week.first?.isAbsolute ?? true))
        let started = plan(now: at(2026, 10, 12, 9), settings: settings, lastStart: at(2026, 10, 12, 8, 30)).of(.studyReminder)
        #expect(started.first?.fireDate == at(2026, 10, 13, 16))
        #expect(plan(now: at(2026, 10, 12, 9), settings: ReminderSettings(studyReminder: ClockTime(hour: 21))).of(.studyReminder).isEmpty)
        #expect(plan(now: at(2026, 10, 12, 9), settings: ReminderSettings(studyReminder: ClockTime(hour: 8))).of(.studyReminder).isEmpty)
        #expect(plan(now: at(2026, 10, 12, 9)).of(.studyReminder).isEmpty)
    }
}
