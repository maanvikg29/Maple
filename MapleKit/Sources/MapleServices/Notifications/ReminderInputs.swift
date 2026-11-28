import Foundation
import MapleCore

/// Builds `ReminderPlan`'s input from the app's stores: the reminder switches, the weekly schedule (the study
/// reminder's Day phase), and the session store's running session and latest start. `ReminderUpkeep` reschedules
/// with `plan(…sessions:…)` whenever one of those changes.
public enum ReminderInputs {
    /// - Parameters:
    ///   - runningSession: The session running now, for its end reminder.
    ///   - lastSessionStart: When the latest session started, so the study reminder skips that day.
    public static func plan(
        collection: CollectionStore, schedule: ScheduleStore, settings: AppSettings,
        runningSession: ReminderPlan.RunningSession?, lastSessionStart: Date?, now: Date, locale: Locale
    ) -> ReminderPlan {
        ReminderPlan(.init(
            settings: settings.reminders, now: now, calendar: collection.context.calendar, locale: locale,
            schedule: schedule.weekly, runningSession: runningSession, lastSessionStart: lastSessionStart
        ))
    }

    /// The plan from the session store, on its trusted time (F1 design §3.2, §6): its running session, for the end
    /// reminder, and its latest start, so the study reminder skips that day.
    /// - Returns: Nil until the store has read its ledger. Before that it can't say whether a session runs, and a plan
    ///   without one would remove the running session's end reminder.
    public static func plan(
        collection: CollectionStore, schedule: ScheduleStore, settings: AppSettings, sessions: FocusSessionStore,
        locale: Locale
    ) -> ReminderPlan? {
        guard sessions.isLedgerReadable else { return nil }
        return plan(
            collection: collection, schedule: schedule, settings: settings, runningSession: sessions.reminderSession,
            lastSessionStart: sessions.lastSessionStart, now: sessions.now, locale: locale
        )
    }
}
