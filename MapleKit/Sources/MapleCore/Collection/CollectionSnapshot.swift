import Foundation

/// Whether the member has agreed to count their leaves in the rarity stats (D5: opt-in, asked once).
public enum RarityConsent: String, Codable, Sendable {
    /// Never asked. The consent sheet follows the first morning reveal.
    case notAsked
    case included
    case declined
}

/// Everything Maple remembers about the member's collection, saved as one JSON file.
/// The domain rules that change it live in `CollectionSnapshot+Rules.swift`; `CollectionStore` persists it.
public struct CollectionSnapshot: Sendable, Equatable, Codable {
    public static let currentVersion = 2

    public var version: Int
    /// Created on first launch; seeds the tree, so the member's silhouette is personal and stable (spec §4.2).
    public var profileID: UUID
    public var createdAt: Date
    /// Earned leaves in unlock order, opened or not.
    public var unlocks: [LeafUnlock]
    /// When each opened leaf was opened (placed on the tree); drives the 24-hour new-leaf halo.
    public var revealedAt: [String: Date]
    /// Each category's counter: monotonic, never lowered.
    public var counters: [RewardCategoryID: Double]
    /// Closing counters per local day, for the 14-day pace. About a month is kept.
    public var history: [DailyCounters]
    /// Days on which a counter other than First steps or Community challenges rose (spec §4.1), ascending.
    public var tendedDays: [LocalDay]
    /// Pinned from leaf detail as the next leaf.
    public var pinnedSpeciesID: String?
    /// Chosen in leaf detail; nil means "the newest earned leaf".
    public var featuredSpeciesID: String?
    public var rarityConsent: RarityConsent
    /// Reveals ever opened; the first 3 get the full ritual (D8).
    public var revealsOpened: Int
    /// The schedules that judged past nights, so a bedtime edit applies from the next night. Saved under "nights",
    /// where the sleep ledger was (no sleep in Maple, 28 Nov 2026); a `recentNights` key in an older file is ignored.
    public var scheduleHistory: ScheduleHistory
    /// Every Maple day's focus credit (F1 design §3.5). The focus counters are its totals.
    public var focus: FocusBook
    /// Set by the decoder when a field that was in the file couldn't be read and took its default, or an unlock was
    /// dropped. Never saved: `CollectionStore` keeps a copy of such a file before it saves the repaired one. A field
    /// that is simply missing (an older file) is not a loss.
    public private(set) var decodedWithLosses = false

    public init(
        profileID: UUID, createdAt: Date, unlocks: [LeafUnlock] = [], revealedAt: [String: Date] = [:],
        counters: [RewardCategoryID: Double] = [:], history: [DailyCounters] = [], tendedDays: [LocalDay] = [],
        pinnedSpeciesID: String? = nil, featuredSpeciesID: String? = nil,
        rarityConsent: RarityConsent = .notAsked, revealsOpened: Int = 0,
        scheduleHistory: ScheduleHistory = ScheduleHistory(), focus: FocusBook = FocusBook()
    ) {
        self.version = Self.currentVersion
        self.profileID = profileID
        self.createdAt = createdAt
        self.unlocks = unlocks
        self.revealedAt = revealedAt
        self.counters = counters
        self.history = history
        self.tendedDays = tendedDays
        self.pinnedSpeciesID = pinnedSpeciesID
        self.featuredSpeciesID = featuredSpeciesID
        self.rarityConsent = rarityConsent
        self.revealsOpened = revealsOpened
        self.scheduleHistory = scheduleHistory
        self.focus = focus
    }

    /// A first-run collection: nothing earned yet.
    public static func empty(profileID: UUID, createdAt: Date) -> CollectionSnapshot {
        CollectionSnapshot(profileID: profileID, createdAt: createdAt)
    }

    /// The tree's seed (`SplitMix64.seed(for:)` of the profile id).
    public var treeSeed: UInt64 {
        SplitMix64.seed(for: profileID)
    }

    /// Saved by a newer build: read what this build knows, but never save over it.
    public var isFromNewerBuild: Bool { version > Self.currentVersion }

    // MARK: Codable (tolerant, field by field: a missing or damaged field takes its default)

    // `decodedWithLosses` is deliberately not a key: it describes how the file read, not the collection.

    private enum CodingKeys: String, CodingKey {
        case version, profileID, createdAt, unlocks, revealedAt, counters, history, tendedDays
        case pinnedSpeciesID, featuredSpeciesID, rarityConsent, revealsOpened, scheduleHistory = "nights", focus
    }

    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        var losses = false
        func field<Value: Decodable>(_ key: CodingKeys, _ fallback: Value) -> Value {
            do {
                return try c.decodeIfPresent(Value.self, forKey: key) ?? fallback
            } catch {
                losses = true
                return fallback
            }
        }
        // Only these two can't be defaulted: they are the member's maple.
        profileID = try c.decode(UUID.self, forKey: .profileID)
        createdAt = try c.decode(Date.self, forKey: .createdAt)
        version = field(.version, 1)
        // Element by element: one unreadable unlock (say a colourway from a newer build) drops only itself.
        var readUnlocks: [Lossy<LeafUnlock>] = []
        do {
            readUnlocks = try c.decodeIfPresent([Lossy<LeafUnlock>].self, forKey: .unlocks) ?? []
        } catch {
            losses = true
        }
        let keptUnlocks = readUnlocks.compactMap(\.value)
        if keptUnlocks.count != readUnlocks.count { losses = true }
        unlocks = keptUnlocks
        revealedAt = field(.revealedAt, [:])
        do {
            counters = try CategoryCounterCoding.decode(c, forKey: .counters)
        } catch {
            counters = [:]
            losses = true
        }
        history = field(.history, [])
        tendedDays = field(.tendedDays, [])
        pinnedSpeciesID = field(.pinnedSpeciesID, String?.none)
        featuredSpeciesID = field(.featuredSpeciesID, String?.none)
        rarityConsent = field(.rarityConsent, RarityConsent.notAsked)
        revealsOpened = field(.revealsOpened, 0)
        scheduleHistory = field(.scheduleHistory, ScheduleHistory())
        focus = field(.focus, FocusBook())
        decodedWithLosses = losses
    }

    public func encode(to encoder: any Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(max(version, Self.currentVersion), forKey: .version)
        try c.encode(profileID, forKey: .profileID)
        try c.encode(createdAt, forKey: .createdAt)
        try c.encode(unlocks, forKey: .unlocks)
        try c.encode(revealedAt, forKey: .revealedAt)
        try CategoryCounterCoding.encode(counters, to: &c, forKey: .counters)
        try c.encode(history, forKey: .history)
        try c.encode(tendedDays, forKey: .tendedDays)
        try c.encodeIfPresent(pinnedSpeciesID, forKey: .pinnedSpeciesID)
        try c.encodeIfPresent(featuredSpeciesID, forKey: .featuredSpeciesID)
        try c.encode(rarityConsent, forKey: .rarityConsent)
        try c.encode(revealsOpened, forKey: .revealsOpened)
        try c.encode(scheduleHistory, forKey: .scheduleHistory)
        try c.encode(focus, forKey: .focus)
    }
}
