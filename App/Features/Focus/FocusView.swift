import SwiftUI
import MapleCore
import MapleDesign
import MapleServices

/// The Focus tab (F1 design §5): the one screen the session store's state calls for (`FocusRoute`). It is read
/// again whenever the store changes, and when a break or the session runs out with nothing else changing.
///
/// - Before the store's first refresh (`FocusSessionStore.isLoaded`) nothing is drawn, so a session that ended while
///   Maple was closed opens straight on its receipt.
/// - At a session's planned end its screen keeps its last frame (never 0:00) until the refresh that ends the session
///   brings the receipt (`FocusRoute.endGrace`), so the finish follows with no blank beat.
/// - A running session shows its screen (its break while one runs), or the start screen's running state once
///   minimised.
/// - Otherwise an unseen receipt (`ReceiptPicker.pending`, P5) comes first, then Needs Screen Time while blocking
///   isn't available (until the member picks the plain timer), then the start screen. A build that can never block
///   remembers the plain timer once picked, so from then on its Focus tab goes straight to the plain timer's start
///   screen; a build that can block asks again after each start, since Screen Time may be turned on (owner, 2026-10-29).
///
/// With the syrup van as home (`ShippedFeatures.syrupVan`) the clock (`ClockTimerView`) stands where the start screen
/// and Needs Screen Time stood, a minimised session goes home to the van instead of to the start screen, and closing a
/// receipt goes home too. The running session, its break and the receipt are the same screens either way.
///
/// Cross-tab requests arrive through `AppRouter.focusRequest` and are applied once. The tab's own choices live in
/// `FocusTabState`, which every Focus screen reads from the environment, and its one sheet is `FocusTabState.sheet`.
struct FocusView: View {
    @Environment(\.theme) private var theme
    @Environment(FocusSessionStore.self) private var sessions
    @Environment(PresetStore.self) private var presets
    @Environment(AppSettings.self) private var settings
    @Environment(AppRouter.self) private var router
    @Environment(CollectionStore.self) private var collection
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var tab = FocusTabState()
    /// The session whose film home from the maple (`VanEndFilmView`, `PipMoment`) has been seen, so it plays once.
    @AppStorage("van.walkedBack") private var walkedBack = ""
    /// Bumped when the route can change with time alone (a break running out), so the route is read again.
    @State private var tick = 0
    /// With the van, the screen on show: it follows the route a moment later, inside `crossFade`.
    @State private var shown: FocusRoute?
    /// The session whose moment has just been seen, set inside `crossFade` so the receipt fades in; `walkedBack`
    /// keeps it across launches.
    @State private var momentSeen: UUID?

    /// How one screen of the timer gives way to the next with the van.
    private static let crossFade = Animation.easeInOut(duration: 0.5)

    /// Each of a session's screens by its own identity, so the next one is always a new view, with its own state.
    private enum Screen: Hashable {
        /// Running, on a break, or (with the van, for a frame) minimised: one view, so it keeps its state.
        case session(UUID)
        /// Pip's walk back or tumble.
        case moment(UUID)
        case receipt(UUID)
    }

    var body: some View {
        @Bindable var tab = tab
        let now = sessions.now
        let pending = ReceiptPicker.pending(sessions.sessions, seen: settings.lastReceiptSeen, now: now)
        // The first refresh has run (so a session that ended while away is already its receipt), and the ledger can
        // still be read.
        let route = FocusRoute.resolve(
            isLoaded: sessions.isLoaded && sessions.isLedgerReadable, running: sessions.running,
            receipt: tab.shownReceipt ?? pending?.id,
            isMinimised: tab.isMinimised, canBlock: canBlock,
            usesPlainTimer: tab.plainTimer(settings: settings, capability: sessions.blocking.capability) != nil, now: now
        )
        // Read, so a tick reads the route again.
        let _ = tick
        let van = collection.context.features.syrupVan
        destination(van ? (shown ?? route) : route, now: now)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            // With the van, one screen of the timer gives way to the next with a cross-fade: the clock to the maple,
            // the maple to Pip's moment, the moment to the receipt. The change comes from the stores, outside any
            // animation (an `.animation(_:value:)` here left it a cut), so the screen on show follows the route
            // inside one, on a turn of its own: changes made alongside it (the receipt held at a session's end)
            // would otherwise carry it unanimated.
            .onChange(of: route, initial: true) { _, new in
                guard shown != new else { return }
                if van, shown != nil {
                    Task { @MainActor in withAnimation(Self.crossFade) { shown = new } }
                } else {
                    shown = new
                }
            }
            // With the van, minimising a session is going home to the van, where the gauge and the button lead back
            // (syrup van design §6.5). The tab keeps the session's screen, so whatever selects it again finds it there.
            .onChange(of: tab.isMinimised, initial: true) { _, minimised in
                guard minimised, collection.context.features.syrupVan else { return }
                tab.isMinimised = false
                router.selectedTab = .home
            }
            // With the van, closing a receipt goes home to the van, not to the clock.
            .onChange(of: route) { old, new in
                guard collection.context.features.syrupVan, case .receipt = old, new == .start || new == .needsScreenTime else { return }
                router.selectedTab = .home
            }
            // Still stars and a low glow in the season's tint (F1-34); with the van, its plain sky.
            .background { FocusSky().ignoresSafeArea() }
            .background(theme.colors.background)
            .toolbarVisibility(.hidden, for: .navigationBar)
            .sheet(item: $tab.sheet) { sheet in
                FocusTabSheetContent(sheet: sheet)
                    #if DEBUG
                    .revealDemoMotion()
                    #endif
            }
            .navigationDestination(isPresented: $tab.showsHistory) { HistoryView() }
            .onChange(of: pending?.id, initial: true) { _, id in holdReceipt(id) }
            .onChange(of: sessions.running?.id) { old, new in sessionChanged(from: old, to: new) }
            // A receipt a notification tap asked for before the first replay goes once the ledger can't draw it.
            .onChange(of: sessions.isLedgerReadable) { dropUnshowableReceipt() }
            .onChange(of: router.focusRequest, initial: true) { _, request in apply(request) }
            // Once Screen Time allows Maple, a plain timer chosen on Needs Screen Time gives way to blocking again.
            .onChange(of: canBlock) { _, allowed in
                if allowed, tab.plainTimer == .chosen { tab.plainTimer = nil }
            }
            .task(id: FocusRoute.nextChange(running: sessions.running, now: now)) { await waitForChange() }
            // §5.1, Locking: a soft haptic as the block is confirmed and the session's screen settles.
            .sensoryFeedback(.impact(flexibility: .soft), trigger: tab.lastStarted)
            #if DEBUG
            .task { FocusDemoPresenter.apply(to: tab, presets: presets) }
            #endif
            // Outermost, so the sheets see it too.
            .environment(tab)
    }

    /// Blocking is available: the build can block, and Screen Time allows Maple.
    private var canBlock: Bool {
        sessions.blocking.capability.canBlock && sessions.probe.isAllowed
    }

    @ViewBuilder
    private func destination(_ route: FocusRoute, now: Date) -> some View {
        switch route {
        case .settling:
            // Nothing to draw yet. With the van there is no tab bar to leave by, so the way home is always there.
            Color.clear
                .overlay(alignment: .topLeading) {
                    if collection.context.features.syrupVan {
                        VanBackButton(title: "Van") { router.selectedTab = .home }
                            .padding(16)
                    }
                }
        case .start, .needsScreenTime:
            // With the van, the clock stands where the start screen stood, and starts a plain timer when Maple can't
            // block (syrup van design §6.4).
            if collection.context.features.syrupVan {
                ClockTimerView()
            } else if route == .start {
                FocusStartView()
            } else {
                NeedsScreenTimeView()
            }
        case .minimised(let id):
            if collection.context.features.syrupVan {
                // With the van nothing stays minimised (see `leaveForVan`): the session's screen holds for the frame
                // before home shows.
                RunningSessionView(sessionID: id)
                    .id(Screen.session(id))
            } else {
                FocusStartView(minimised: id)
            }
        case .running(let id), .breakTime(let id):
            // One view for both, so the screen keeps its state as a break starts and runs out (§5.5).
            RunningSessionView(sessionID: id)
                .id(Screen.session(id))
        case .receipt(let id):
            // One over the other, so the moment fades out as the receipt fades in.
            ZStack {
                if collection.context.features.syrupVan, !reduceMotion, !ProcessInfo.processInfo.isLowPowerModeEnabled,
                   walkedBack != id.uuidString, momentSeen != id,
                   let record = session(id), let moment = PipMoment(after: record) {
                    // Pip's film home from the maple, once, and then the receipt: with his full basket after a session
                    // that ran to its end, tumbling and with it empty after one ended early. The session has already
                    // ended (the apps are back); this only shows it. With Reduce Motion, or in Low Power Mode, the
                    // receipt comes straight.
                    VanEndFilmView(session: record, film: moment == .tumble ? .endEarly : .end) {
                        // On a turn of its own, apart from the moment's own last change, so the receipt fades in.
                        // The stored copy reaches the screen outside any animation and would cut the fade short, so
                        // it is written once the fade is over.
                        Task { @MainActor in
                            withAnimation(Self.crossFade) { momentSeen = id }
                            try? await Task.sleep(for: .seconds(0.6))
                            walkedBack = id.uuidString
                        }
                    }
                    .id(Screen.moment(id))
                    .transition(.opacity)
                } else {
                    ReceiptView(sessionID: id)
                        .id(Screen.receipt(id))
                        .transition(.opacity)
                }
            }
        }
    }

    private func session(_ id: UUID) -> SessionRecord? {
        sessions.sessions.first { $0.id == id }
    }

    /// Keeps a receipt on screen once it shows, so marking it seen (Task 13) doesn't take it away mid-read.
    private func holdReceipt(_ id: UUID?) {
        guard let id, tab.shownReceipt == nil, sessions.running == nil else { return }
        tab.shownReceipt = id
    }

    /// A session starting clears the last receipt and this start's plain-timer choice (one a build that can never block
    /// remembers stays in `AppSettings`); one ending or being replaced leaves
    /// nothing minimised. (At launch the first replay finds the running session: a minimised state set for a DEBUG
    /// launch survives that.)
    private func sessionChanged(from old: UUID?, to new: UUID?) {
        if let old {
            tab.isMinimised = false
            tab.releasesAll = false
            // An evening session ends with the morning: no receipt, no moment for Pip, just the van.
            if new == nil, collection.context.features.syrupVan, session(old)?.plan.isEvening == true {
                router.selectedTab = .home
            }
        }
        if new != nil {
            tab.shownReceipt = nil
            tab.plainTimer = nil
        }
    }

    /// Lets go of a receipt the tab can't show now the ledger is read (`ReceiptPicker.canShow`), so the tab falls back to
    /// its usual screen instead of waiting on it.
    private func dropUnshowableReceipt() {
        guard let id = tab.shownReceipt,
              !ReceiptPicker.canShow(id, isLoaded: sessions.isLedgerReadable, running: sessions.running, sessions: sessions.sessions)
        else { return }
        tab.shownReceipt = nil
    }

    private func apply(_ request: FocusRequest?) {
        guard let request else { return }
        router.focusRequest = nil
        switch request {
        case .selectPreset(let id):
            tab.selectedPresetID = id
            tab.minutes = nil
        case .chooseApps(let id):
            tab.selectedPresetID = id
            tab.sheet = .blocking
        case .needsScreenTime:
            tab.plainTimer = nil
        case .receipt(let id):
            // A tapped notification can be old, or name a session the ledger doesn't hold (`ReceiptPicker.canShow`).
            guard ReceiptPicker.canShow(
                id, isLoaded: sessions.isLedgerReadable, running: sessions.running, sessions: sessions.sessions
            ) else {
                // With the van there is no receipt to show (an evening's "Good morning", an old one): home to the van.
                if collection.context.features.syrupVan { router.selectedTab = .home }
                return
            }
            tab.shownReceipt = id
        case .returnToSession:
            tab.isMinimised = false
        case .releaseAll:
            if sessions.running != nil {
                tab.isMinimised = false
                tab.releasesAll = true
            } else {
                // The session ended on the way here: nothing to go through.
                Task { await sessions.releaseAll() }
            }
        }
    }

    /// Sleeps until the route's next change by time alone, then reads the route again.
    private func waitForChange() async {
        guard let next = FocusRoute.nextChange(running: sessions.running, now: sessions.now) else { return }
        try? await Task.sleep(for: .seconds(max(0, next.timeIntervalSince(sessions.now))))
        guard !Task.isCancelled else { return }
        tick += 1
    }
}

/// What the Focus tab remembers between its screens for this launch. Nothing in it is saved.
@Observable
final class FocusTabState {
    /// The chip the member picked, or the one Home's Start asked for; nil uses the last-used preset (Quick for the
    /// first session, P4).
    var selectedPresetID: UUID?
    /// This session's length from turning the dial; nil uses the preset's.
    var minutes: Int?
    /// "What's this for?", saved with the session when it starts.
    var intention: String?
    /// The dial has been turned once this launch: its caption shows the preset name instead of the hint (§4.5).
    var hasTurnedDial = false
    /// ⌄ on the running session: the start screen shows the session's running state (§5.1).
    var isMinimised = false
    /// The member is starting a plain timer instead of a blocking session, and why; nil for a blocking session. A start
    /// clears it; a choice that a build that can never block remembers is `AppSettings`' (`plainTimer(settings:capability:)`).
    var plainTimer: PlainTimerReason?
    /// The receipt on screen, kept until Done even once it is marked seen.
    var shownReceipt: UUID?
    /// The sheet over the tab.
    var sheet: FocusTabSheet?
    /// The last session this tab started, for the soft haptic as its block is confirmed (§5.1).
    var lastStarted: UUID?
    /// Settings' "Release all apps" arrived during a session: the session screen opens its way out and clears this.
    var releasesAll = false
    /// The subject picked for the next session (F2 Study record); nil follows the one the preset was last used with.
    /// Choosing another preset and starting a session both clear it.
    var subjectPick: SubjectPick?
    /// The moment the clock of Pip's catches in the maple read 0 (`PipBasket`), from the session's screen, so that the
    /// film at its end takes him from where he is; nil while he is still.
    var pipCatches: Date?
    /// History is pushed over the tab.
    var showsHistory = false

    /// The next session's subject for `preset`: the pick, else the preset's last-used one. Never a subject that is no
    /// longer offered.
    func subjectID(preset: UUID, subjects: SubjectStore) -> UUID? {
        switch subjectPick {
        case .noSubject: nil
        case .subject(let id): subjects.active.contains { $0.id == id } ? id : nil
        case nil: subjects.lastUsed(with: preset)
        }
    }

    /// Why the start screen starts a plain timer now: the tab's own choice since the last start, else the plain timer
    /// that a build that can never block remembers (`AppSettings.opensPlainTimer(capability:)`, owner 2026-10-29); nil
    /// for a blocking session.
    func plainTimer(settings: AppSettings, capability: BlockingCapability) -> PlainTimerReason? {
        plainTimer ?? (settings.opensPlainTimer(capability: capability) ? .chosen : nil)
    }
}

/// What the member picked on the subject sheet for the next session.
enum SubjectPick: Hashable {
    case noSubject
    case subject(UUID)
}

/// Why the start screen starts a plain timer (§5.1, §5.3).
enum PlainTimerReason: Hashable {
    /// "Use a plain timer · it won't count" on Needs Screen Time.
    case chosen
    /// The block couldn't be applied: "Couldn't lock your apps · Start as a plain timer?"
    case lockFailed
}

/// The sheets the Focus tab presents. A screen asks for one by setting `FocusTabState.sheet`.
enum FocusTabSheet: Identifiable, Hashable {
    /// "Blocking 6 apps ›" (§5.14).
    case blocking
    /// Holding a chip edits its preset; "+" (nil) makes a new one (§5.13).
    case preset(UUID?)
    /// "What's this for?" (§5.16).
    case intention
    /// Tapping the receipt's numeral (§5.9), on the day of the total it showed; nil for today. `earlier`: that day is
    /// an earlier one than the day being lived in, so the sheet is "Saved that day" (F1-31).
    case saved(LocalDay?, earlier: Bool = false)
    /// The streak sheet (§5.15).
    case streak
    /// The start screen's subject line: the next session's subject (F2 Study record).
    case subject
    /// The receipt's subject line: that session's subject, changed afterwards.
    case retag(UUID)

    var id: String {
        switch self {
        case .blocking: "blocking"
        case .preset(let id): "preset.\(id?.uuidString ?? "new")"
        case .intention: "intention"
        case .saved: "saved"
        case .streak: "streak"
        case .subject: "subject"
        case .retag(let id): "retag.\(id.uuidString)"
        }
    }
}

extension EnvironmentValues {
    /// This launch's Focus stores, for the commands that span them (`FocusStores.start(_:intention:settings:)`).
    /// Set at the root (`MapleApp`); nil only in a view built outside it.
    @Entry var focusStores: FocusStores? = nil
}
