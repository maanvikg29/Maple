import Foundation
import MapleFocusCore

/// What the Live Activity shows for a running session (F1 design §5.11): display only, no buttons.
///
/// The Lock Screen and the compact view show the preset name only; the intention, capped at 40 characters, appears
/// only in the expanded view, which the member opens on purpose. The store builds this from the session; the Live
/// Activity controller then adds the intention, the season tint and the next hours leaf with `described(…)`.
public struct FocusActivityState: Sendable, Hashable {
    /// The longest intention the expanded view shows (§5.11).
    public static let intentionLimit = 40

    public var sessionID: UUID
    public var presetName: String
    public var start: Date
    public var plannedEnd: Date
    public var isPlainTimer: Bool
    /// When a running break ends ("Study · break until 14:28"); nil outside a break.
    public var breakEnd: Date?
    /// The session's intention, trimmed and capped at `intentionLimit` characters; nil when there is none.
    public private(set) var intention: String?
    /// The session's subject (F2 Study record); the controller turns it into `subject`, its name.
    public var subjectID: UUID?
    /// The session's subject by name; nil when there is none.
    public private(set) var subject: String?
    /// The Lock Screen leaf's colour: the season tint as 0xRRGGBB, never gold. Nil until described.
    public private(set) var tint: LeafColor?
    /// The next hours leaf, drawn as a skeleton. Always nil for a plain timer, which shows no leaf.
    public private(set) var leafID: String?

    /// Whether a session gets a Live Activity: not the evening session, which runs past the 8 hours iOS keeps one up
    /// and is ended by the morning's notification.
    public static func showsOnLockScreen(_ plan: FocusPlan) -> Bool {
        !plan.isEvening
    }

    public init(session: SessionRecord, now: Date) {
        self.init(
            sessionID: session.id, presetName: session.plan.presetName, start: session.countdownStart,
            plannedEnd: session.plannedEnd, isPlainTimer: session.plan.kind == .plainTimer, breakEnd: session.breakEnd(at: now),
            subjectID: session.subjectID
        )
    }

    public init(
        sessionID: UUID, presetName: String, start: Date, plannedEnd: Date, isPlainTimer: Bool, breakEnd: Date? = nil,
        subjectID: UUID? = nil, intention: String? = nil, subject: String? = nil, tint: LeafColor? = nil, leafID: String? = nil
    ) {
        self.sessionID = sessionID
        self.presetName = presetName
        self.start = start
        self.plannedEnd = plannedEnd
        self.isPlainTimer = isPlainTimer
        self.breakEnd = breakEnd
        self.subjectID = subjectID
        self.intention = Self.capped(intention)
        self.subject = subject.flatMap(Subject.normalizedName)
        self.tint = tint
        self.leafID = isPlainTimer ? nil : leafID
    }

    /// This state with what the store doesn't know: the session's intention, its subject's name, the season's tint and
    /// the next hours leaf (none for a plain timer).
    public func described(intention: String?, subject: String? = nil, tint: LeafColor, leafID: String?) -> FocusActivityState {
        FocusActivityState(
            sessionID: sessionID, presetName: presetName, start: start, plannedEnd: plannedEnd, isPlainTimer: isPlainTimer,
            breakEnd: breakEnd, subjectID: subjectID, intention: intention, subject: subject, tint: tint, leafID: leafID
        )
    }

    /// `text` trimmed and capped at `intentionLimit` characters, a longer one ending in "…"; nil when empty.
    public static func capped(_ text: String?) -> String? {
        guard let text = text?.trimmingCharacters(in: .whitespacesAndNewlines), !text.isEmpty else { return nil }
        guard text.count > intentionLimit else { return text }
        return String(text.prefix(intentionLimit - 1)).trimmingCharacters(in: .whitespaces) + "…"
    }

    /// The words the Live Activity shows, worked out in the app because the widget can't link MapleCore.
    public struct Lines: Sendable, Hashable {
        /// "Study", or "Plain timer".
        public var title: String
        /// Under the timer on the Lock Screen: "until 14:52 · Study"; "Study · break until 14:28" during a break.
        public var lockLine: String
        /// The expanded view's line: "Study · Chemistry ch. 4"; "Study · break until 14:28" during a break.
        public var expandedLine: String
        /// Once the planned end has passed (the activity is stale): "Session complete".
        public var complete: String
        /// During a break, how VoiceOver reads both lines: "Study, break until 14:28". Nil outside a break, where the
        /// lines are read as they are shown.
        public var breakSpoken: String?
    }

    /// The lines in `locale`'s clock style ("14:52", "2:52 PM") and `calendar`'s time zone.
    ///
    /// During a break both lines name the session and when its break ends: "Study · break until 14:28". With Maple
    /// suspended nothing updates the activity as the break runs out, so the line must stay true afterwards, which
    /// "break until" does (owner, 2026-10-29: F1-27). The intention stays out of it, as on the Lock Screen.
    public func lines(locale: Locale, calendar: Calendar) -> Lines {
        func clock(_ date: Date) -> String {
            HomeFormat.clock(HomeFormat.clockTime(of: date, calendar: calendar), locale: locale)
        }
        let title = isPlainTimer ? "Plain timer" : presetName
        let until = breakEnd.map { "break until \(clock($0))" }
        let breakLine = until.map { "\(title) · \($0)" }
        // "Study · Biology": the subject sits beside the preset outside a break (F2 Study record).
        let named = ([title] + [subject].compactMap { $0 }).joined(separator: " · ")
        return Lines(
            title: title,
            lockLine: breakLine ?? "until \(clock(plannedEnd)) · \(named)",
            expandedLine: breakLine ?? ([named] + [intention].compactMap { $0 }).joined(separator: " · "),
            complete: "Session complete",
            breakSpoken: until.map { "\(title), \($0)" }
        )
    }
}
