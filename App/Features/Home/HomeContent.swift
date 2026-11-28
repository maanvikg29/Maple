import Foundation
import MapleCore
import MapleDesign
import MapleServices

/// Everything Home shows at one moment, read from the collection once per minute (every second while a session runs;
/// spec §3, F1 design §5.10). Views never compute unlocks, phases or estimates; this only gathers what the stores
/// already decided.
struct HomeContent {
    let now: Date
    let state: NowState
    /// Home's next leaf; nil when no leaf can be earned (all earned, or Screen Time isn't on).
    let next: LeafProgress?
    /// With no next leaf for want of a permission (no Screen Time): the cheapest leaf turning it on would make
    /// earnable, for the row's needs-permission variant.
    let permissionPrompt: LeafProgress?
    let tree: TreeSceneModel
    let stage: TreeStage
    /// N in "23 of 155": opened leaves (`CollectionStore.leafCount`), for the caption, Tree view and VoiceOver.
    let leaves: Int
    let total: Int
    let tendedDays: Int
    let streak: Int
    let avatar: HomeHeader.Avatar?
    let newestID: String?
    /// The leaf the tappable amber bud stands for.
    let waitingBudID: String?
    let grewToday: Bool

    /// - Parameters:
    ///   - focus: Today's focus (`FocusStores.status(at:collection:settings:)`), once Focus ships: the numeral, caption
    ///     and Start.
    ///   - provisionalSeconds: A running session's provisional seconds, which the next-leaf row adds, as the dial does
    ///     (F1 design §4.3).
    init(
        collection: CollectionStore, now: Date, focus: FocusStatus? = nil, provisionalSeconds: Int = 0
    ) {
        self.now = now
        let state = collection.nowState(at: now, focus: focus)
        self.state = state
        let next = collection.nextLeaf(at: now)?.displaying(provisionalSeconds: provisionalSeconds)
        self.next = next
        permissionPrompt = next == nil ? collection.permissionPrompt(at: now) : nil
        let inputs = collection.treeInputs(at: now)
        #if DEBUG
        let vitality = Self.demoVitality ?? inputs.vitality
        #else
        let vitality = inputs.vitality
        #endif
        tree = TreeSceneModel(
            seed: inputs.seed, growth: inputs.growth,
            species: inputs.species.map { .init(speciesID: $0.speciesID, pressed: $0.pressed) },
            buds: inputs.buds.map { .init(speciesID: $0.speciesID, progress: $0.progress) },
            waiting: inputs.waiting, featured: inputs.featured,
            season: inputs.season, seasonDay: inputs.seasonDay, phase: state.phase, vitality: vitality,
            newLeafHalos: inputs.newLeafHalos.map { .init(speciesID: $0.speciesID, placedAt: $0.placedAt) },
            unlockOrder: inputs.unlockOrder
        )
        stage = inputs.stage
        // One count rule (spec §5.2): opened leaves only; a waiting leaf is the amber bud, not part of N.
        let count = collection.leafCount
        leaves = count.opened
        total = count.total
        tendedDays = inputs.tendedDays
        // The Focus streak's current run (F1 design §5.10): only once Focus ships; the header hides it under 2.
        streak = collection.context.features.focus ? collection.currentRun(at: now) : 0
        if let featured = collection.featuredLeaf, let species = LeafCatalog.shared.species(id: featured),
           let unlock = collection.unlock(for: featured) {
            avatar = HomeHeader.Avatar(species: species, colourway: unlock.colourway)
        } else {
            avatar = nil
        }
        newestID = collection.earned.last?.speciesID
        waitingBudID = inputs.waiting.first
        let today = LocalDay(now, calendar: collection.context.calendar)
        grewToday = collection.snapshot.tendedDays.contains(today)
    }

    #if DEBUG
    /// DEBUG `-MapleDemoVitality 0.4…1`: shows the tree at that vitality (0.45 is the quiet tree, spec §4.8). It only
    /// changes what Home and the Tree view draw; no night is recorded, so the member's files are never touched.
    static var demoVitality: Double? {
        guard UserDefaults.standard.object(forKey: "MapleDemoVitality") != nil else { return nil }
        return min(1, max(Vitality.minimum, UserDefaults.standard.double(forKey: "MapleDemoVitality")))
    }
    #endif

    /// The tree's VoiceOver label (spec §4.11).
    var treeLabel: String {
        HomeSpeech.treeLabel(stage: stage, leaves: leaves, total: total, tendedDays: tendedDays)
    }

    /// The tree's VoiceOver value: newest, next, and "A new leaf is waiting.", "Grew today.", "Resting.".
    var treeValue: String {
        let newest = newestID.flatMap { LeafCatalog.shared.species(id: $0)?.displayName }
        return HomeSpeech.treeValue(
            newest: newest, next: next, waiting: tree.waiting.count, grewToday: grewToday, resting: tree.isQuiet
        )
    }

    /// The next-leaf row's content: the waiting variant while leaves can be opened, else the next leaf, else (with
    /// nothing earnable until Screen Time is on) the needs-permission variant. Nil when there is nothing at all. Nil too
    /// before the session store's first refresh
    /// (`NowState.Content.settling`), while Screen Time's state and a running session's time aren't known.
    var row: NextLeafRow.Content? {
        if state.content == .settling { return nil }
        if state.waitingCount > 0 {
            return .waiting(count: state.waitingCount)
        }
        if let next {
            return .leaf(next, remainder: LeafRemainder(next, phase: state.phase))
        }
        return permissionPrompt.map { .needsPermission($0) }
    }
}
