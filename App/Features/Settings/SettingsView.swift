import SwiftUI
import MapleCore
import MapleDesign
import MapleServices

/// Settings (spec §8.7, F1 design §5.12): hemisphere, the evenings and the reveal sound, as one Level-1 group, then
/// the reminders and, once Focus ships in a build that can block, "Release all apps". Every change saves at once
/// through `AppSettings`; the hemisphere moves the seasons (and the tree) straight away.
///
/// "Evenings" opens the schedule editor as a sheet over the Profile sheet: when the phone goes down and comes back up,
/// which places wind-down, the evening session and the awake window (R6). The sleep goal went with sleep (28 Nov 2026).
struct SettingsView: View {
    @Environment(\.theme) private var theme
    @Environment(\.locale) private var locale
    @Environment(\.mapleClock) private var clock
    @Environment(AppSettings.self) private var settings
    @Environment(ScheduleStore.self) private var schedule
    @Environment(CollectionStore.self) private var collection
    @Environment(FocusSessionStore.self) private var sessions
    @State private var editsSchedule = false
    @State private var editorDetent: PresentationDetent = .medium
    /// A time whose wheel the editor opens with (DEBUG launches only).
    @State private var editorField: ScheduleEditor.Field?
    /// The nights the editor opens on (DEBUG launches only; otherwise tonight's).
    @State private var editorNights: ScheduleEditor.Nights?

    var body: some View {
        @Bindable var settings = settings
        let tonight = schedule.tonight(at: clock.now())
        // Built here, so the editor opens with the time and nights set just before it: a sheet's content closure alone
        // can hold an older copy of them.
        let editor = scheduleEditor
        ProfilePage("Settings") {
            ProfileListGroup {
                // Nothing the van draws reads the season, so it has no hemisphere to choose.
                if !collection.context.features.syrupVan {
                    ProfileSettingRow("Hemisphere", detail: Text(hemisphereDetail), stacked: true, controlIsLabelled: false) {
                        HemispherePicker(selection: $settings.hemisphere)
                    }
                }
                // "Evenings · 23:00 → 07:00 ›"; the value hides at accessibility sizes (ProfileNavigationRow).
                Button {
                    editorDetent = .medium
                    editsSchedule = true
                } label: {
                    ProfileNavigationRow("Evenings", value: RestCopy.span(tonight, locale: locale))
                }
                .buttonStyle(.profileRow)
                .accessibilityValue(Text(RestCopy.spokenSchedule(tonight, locale: locale)))
                // The van has no leaf types, so no leaf is ever revealed (the owner, 28 Nov 2026).
                if !collection.context.features.syrupVan {
                    ProfileSettingRow("Reveal sound", detail: Text("A soft chime as a new leaf opens.")) {
                        ProfileToggle("Reveal sound", isOn: $settings.revealSound)
                    }
                }
            }
            // The reminders, with iOS's permission (RemindersSettingsGroup).
            RemindersSettingsGroup()
            // "Release all apps", once Focus ships, in a build that can block (F1 design §5.12).
            if collection.context.features.focus && sessions.blocking.capability.canBlock {
                ReleaseAllSettingsGroup()
            }
            #if DEBUG
            // DEBUG only: the ledger's events, with no content (F1 design §7.7).
            ProfileListGroup {
                NavigationLink(value: ProfileRoute.ledgerInspector) { ProfileNavigationRow("Ledger inspector") }
            }
            .buttonStyle(.profileRow)
            #endif
        }
        #if DEBUG
        // `-MapleDemoSettingsOpen` (SettingsDemo): the page opens scrolled to its end, where the Focus rows are.
        .environment(\.profilePageScrollAnchor, SettingsDemo.scrollsToEnd ? .bottom : nil)
        #endif
        // A sheet over the Profile sheet, as the reminders primer is (RemindersSettingsGroup).
        .sheet(isPresented: $editsSchedule, onDismiss: editorDismissed) {
            editor
        }
        #if DEBUG
        .task {
            // `-MapleDemoPresent schedule[:…]` (App/DemoPresenter.swift opens this page): the editor, once the page
            // has settled.
            guard let request = SleepDemo.takeScheduleEditor() else { return }
            try? await Task.sleep(for: .seconds(1))
            editorField = request.field
            editorNights = request.nights
            editorDetent = request.field == nil ? .medium : .large
            editsSchedule = true
        }
        #endif
    }

    /// The editor, opening on tonight's nights. Its `onSave` hands back the First-steps leaf only on the first schedule
    /// save ever, which onboarding makes. A first save made here (only a DEBUG demo of an unplanted collection) leaves
    /// that leaf waiting on Home, as "Open your new leaf".
    private var scheduleEditor: some View {
        let calendar = collection.context.calendar
        let tonight = WeeklySleepSchedule.variant(
            forNight: schedule.weekly.currentNight(at: clock.now(), calendar: calendar), calendar: calendar
        )
        return ScheduleEditor(
            schedule: schedule.weekly, nights: editorNights ?? .opening(schedule.weekly, tonight: tonight),
            editing: editorField, detent: $editorDetent
        ) { _ in }
    }

    private func editorDismissed() {
        editorField = nil
        editorNights = nil
    }

    /// "Northern, from your region. It's autumn now." / "It's spring now in the southern hemisphere."
    private var hemisphereDetail: String {
        let hemisphere = settings.resolvedHemisphere
        let season = Season(for: clock.now(), hemisphere: hemisphere).rawValue
        if settings.hemisphere == .automatic {
            return "\(hemisphere.rawValue.capitalized), from your region. It's \(season) now."
        }
        return "It's \(season) now in the \(hemisphere.rawValue) hemisphere."
    }
}

/// Automatic, Northern, Southern as a segmented capsule; at accessibility text sizes, where three segments can't
/// hold their words, as chips that wrap.
private struct HemispherePicker: View {
    @Environment(\.theme) private var theme
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Binding var selection: HemisphereChoice

    var body: some View {
        if dynamicTypeSize.isAccessibilitySize {
            ChipFlow(spacing: theme.spacing.xs, lineSpacing: 0) {
                ForEach(HemisphereChoice.allCases, id: \.self) { choice in
                    Chip(choice.displayName, isSelected: selection == choice) { selection = choice }
                }
            }
        } else {
            SegmentedCapsule(selection: $selection, options: HemisphereChoice.allCases, fillsWidth: true) {
                $0.displayName
            }
        }
    }
}
