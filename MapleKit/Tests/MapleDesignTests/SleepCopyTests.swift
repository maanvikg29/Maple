import Foundation
import MapleCore
import Testing
@testable import MapleDesign

/// The sleep schedule's words (Settings › Sleep schedule, the editor) and wind-down mode's (spec §8.1). They were
/// tested with the Rest tab's dial, which F1 retires (F1 design §1.1).
@Suite("Sleep copy")
struct SleepCopyTests {
    private let h24 = Locale(identifier: "en_GB")
    private let h12 = Locale(identifier: "en_US")
    private let late = SleepSchedule(bedtime: ClockTime(hour: 0, minute: 30), wake: ClockTime(hour: 8, minute: 30), windDownMinutes: 60)

    @Test("Settings' row reads the evening as a span, and VoiceOver hears it in the no-sleep words")
    func settingsRow() {
        #expect(RestCopy.span(.standard, locale: h24) == "23:00 → 07:00")
        #expect(RestCopy.span(.standard, locale: h12) == "11:00 PM → 7:00 AM")
        #expect(RestCopy.spokenSchedule(.standard, locale: h24) == "Phone down at 23:00, up at 07:00")
        #expect(RestCopy.spokenSchedule(.standard, locale: h12) == "Phone down at 11:00 PM, up at 7:00 AM")
        #expect(RestCopy.spokenSchedule(late, locale: h12) == "Phone down at 12:30 AM, up at 8:30 AM")
    }

    @Test("The evenings summary names the wind-down start, and never time in bed; choices read like Home's durations")
    func summary() {
        #expect(RestCopy.sameTimesError == "Phone down and up at need to be different times")
        #expect(RestCopy.editorSummary(.standard, locale: h24) == "Wind-down from 22:15")
        #expect(RestCopy.editorSummary(late, locale: h24) == "Wind-down from 23:30")
        #expect(RestCopy.windDownOption(minutes: 30) == "30m")
        #expect(RestCopy.windDownOption(minutes: 60) == "1h")
    }
}
