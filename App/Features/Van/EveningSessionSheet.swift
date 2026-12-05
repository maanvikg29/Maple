import MapleCore
import MapleDesign
import MapleServices
import SwiftUI

/// The van's zzz, from wind-down start until morning (no sleep in Maple, 28 Nov 2026): "Rest your apps until 7:00 AM".
/// Start begins the evening session, which runs until tonight's wake time with the van timer's apps; it earns nothing
/// and has no receipt (`EveningSession`). Not now closes the sheet.
///
/// Block mode is the clock's own switch (`van.blocksApps`): off, or in a build that can't block, the evening runs as a
/// plain timer. With no apps chosen it locks every app, as the clock's Start does; the apps row opens the clock's app
/// list to narrow it.
struct EveningSessionSheet: View {
    @Environment(\.focusStores) private var focusStores
    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(CollectionStore.self) private var collection
    @Environment(AppSettings.self) private var settings
    @Environment(AppRouter.self) private var router
    @AppStorage("van.blocksApps") private var wantsBlock = true
    @State private var notice: String?
    /// What the sheet holds, measured; it opens at about its usual height so it doesn't jump from full height.
    @State private var contentHeight: CGFloat = 380

    var body: some View {
        ScrollView {
            VStack(spacing: 18) {
                VanMedallion(name: "VanIconSleep", size: 76)
                    .padding(.top, 28)
                if let focusStores {
                    content(focusStores)
                }
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 12)
            .frame(maxWidth: .infinity)
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { contentHeight = $0 }
        }
        .scrollBounceBehavior(.basedOnSize)
        // As tall as what it holds, so nothing is cut off on a small phone (half a 375x667 screen is too short); at
        // accessibility sizes the whole height, scrolling if it needs to.
        .presentationDetents(dynamicTypeSize.isAccessibilitySize ? [.large] : [.height(contentHeight)])
        .presentationBackground(VanPalette.sky)
        .vanChrome()
    }

    @ViewBuilder
    private func content(_ stores: FocusStores) -> some View {
        let preset = VanTimer.eveningPreset(from: VanTimer.preset(from: base(stores)))
        let appSet = preset.appSetID.flatMap { stores.appSets.set(id: $0) }
        let blocking = blocking(stores, appSet: appSet)
        let until = until(stores)
        Text(EveningSession.sheetTitle(
            until: until, locksApps: !blocking.startsPlainTimer, locale: locale, calendar: collection.context.calendar
        ))
            .font(.system(.title2, design: .rounded).weight(.heavy))
            .foregroundStyle(VanPalette.outline)
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityAddTraits(.isHeader)
        Button {
            if blocking == .needsScreenTime {
                // Apple's own prompt, asked once; after that iOS sends the member to Settings.
                Task { _ = await stores.sessions.requestAuthorization() }
            } else {
                chooseApps(preset)
            }
        } label: {
            appsRow(blocking)
        }
        .buttonStyle(.plain)
        .disabled(blocking.rowAction == nil)
        .padding(.horizontal, 16)
        .vanInked(.roundedRect(radius: 22), fill: VanPalette.cream)
        .frame(maxWidth: 460)
        if let notice {
            Text(notice)
                .font(.system(.footnote, design: .rounded).weight(.semibold))
                .foregroundStyle(VanPalette.outline)
                .multilineTextAlignment(.center)
        }
        Button { start(stores, preset: preset, appSet: appSet) } label: {
            Text("Start")
                .font(.system(.title3, design: .rounded).weight(.heavy))
                .foregroundStyle(VanPalette.outline)
                .frame(maxWidth: 240)
                .modifier(VanPlate(fill: VanPalette.goldLight))
        }
        .buttonStyle(.plain)
        .disabled(stores.sessions.isStarting)
        Button("Not now") { dismiss() }
            .font(.system(.body, design: .rounded).weight(.bold))
            .foregroundStyle(VanPalette.outline.opacity(0.7))
            .frame(minHeight: 44)
    }

    private func appsRow(_ blocking: VanBlocking) -> some View {
        ViewThatFits(in: .horizontal) {
            HStack {
                Text(blocking.line).font(.system(.body, design: .rounded).weight(.bold))
                Spacer(minLength: 8)
                rowAction(blocking)
            }
            VStack(alignment: .leading, spacing: 4) {
                Text(blocking.line).font(.system(.body, design: .rounded).weight(.bold))
                rowAction(blocking)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .foregroundStyle(VanPalette.outline)
        .padding(.vertical, 14)
        .contentShape(Rectangle())
    }

    @ViewBuilder
    private func rowAction(_ blocking: VanBlocking) -> some View {
        if let action = blocking.rowAction {
            HStack(spacing: 6) {
                Text(action)
                    .font(.system(.body, design: .rounded).weight(.semibold))
                    .opacity(0.7)
                VanChevron().opacity(0.5)
            }
        }
    }

    /// The clock's own preset: the last one used, else the first.
    private func base(_ stores: FocusStores) -> FocusPreset? {
        stores.presets.presets.first { $0.id == stores.presets.lastUsedID } ?? stores.presets.presets.first
    }

    private func blocking(_ stores: FocusStores, appSet: AppSet?) -> VanBlocking {
        VanBlocking(
            buildCanBlock: stores.sessions.blocking.capability.canBlock, isAllowed: stores.sessions.probe.isAllowed,
            wantsBlock: wantsBlock, hasApps: !(appSet?.summary.isEmpty ?? true)
        )
    }

    /// Tonight's wake, on the session store's trusted time.
    private func until(_ stores: FocusStores) -> Date {
        EveningSession.until(at: stores.sessions.now, schedule: collection.schedule, calendar: collection.context.calendar)
    }

    /// The clock's app list, in the Focus tab.
    private func chooseApps(_ preset: FocusPreset) {
        dismiss()
        router.showFocus(.chooseApps(preset.id))
    }

    private func start(_ stores: FocusStores, preset: FocusPreset, appSet: AppSet?) {
        guard !stores.sessions.isStarting else { return }
        // A sheet left open into the morning starts nothing: tonight's wake would be tomorrow's by then.
        let phase = collection.phase(at: stores.sessions.now)
        guard VanHomeModel.offersEveningSession(phase: phase, isSessionRunning: false, isSettled: true) else {
            dismiss()
            return
        }
        let blocking = blocking(stores, appSet: appSet)
        let request = FocusSessionStore.StartRequest(
            preset: preset, minutes: DialLayout.minimumMinutes, appSet: blocking.startSet(chosen: appSet),
            plainTimer: blocking.startsPlainTimer, from: .home, until: until(stores)
        )
        notice = nil
        Task {
            switch await stores.start(request, intention: nil, settings: settings) {
            case .started, .alreadyRunning:
                dismiss()
                router.showFocus(.returnToSession)
            case .blockingFailed:
                notice = "Couldn't lock your apps. Turn block mode off on the clock to start without locking."
            case .ledgerUnavailable, .notRecorded:
                notice = FocusStartLines.couldntStart
            }
        }
    }
}
