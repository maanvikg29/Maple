import Foundation
import MapleFocusCore

/// The releases this build ships. A category from an unshipped release is "Not earnable yet", and a feature
/// that hasn't shipped is absent everywhere (spec §2.2, §8).
public struct ShippedFeatures: Sendable, Hashable {
    public var releases: Set<RewardRelease>
    /// The syrup van is the app's home: the scene replaces the tree home's stage, the tab bar and the start screen
    /// (syrup van design §9, §12 step 3). Off, the app is as it was before the van.
    public var syrupVan: Bool
    /// Categories nothing in this build can earn, whatever release they came with.
    public var retired: Set<RewardCategoryID>

    /// - Parameter retired: Defaults to what this build has retired (`retiredWithSleep`). Tests of builds from before
    ///   (`ShippedFeatures(releases: [.m1], retired: [])`, the M1 sleep build) pass what was retired then.
    public init(releases: Set<RewardRelease>, syrupVan: Bool = false, retired: Set<RewardCategoryID> = Self.retiredWithSleep) {
        self.releases = releases
        self.syrupVan = syrupVan
        self.retired = retired
    }

    /// What this build ships: the M1 sleep loop, F1's Focus and the syrup van. F2 (phone-free mornings, bedtime kept, sleep sounds)
    /// hasn't shipped, so its categories are "Not earnable yet". Tests of the build before F1 use
    /// `ShippedFeatures(releases: [.m1])`, and DEBUG demos show it with `-MapleDemoShip m1`; `-MapleDemoShip f1` is the
    /// app before the van.
    public static let current = ShippedFeatures(releases: [.m1, .f1], syrupVan: true)
    /// Every release, for previews and tests of later screens.
    public static let all = ShippedFeatures(releases: Set(RewardRelease.allCases), syrupVan: true)

    /// Rested nights came only from Apple Health, which Maple no longer reads (the owner, 28 Nov 2026: "remove all the
    /// sleep stuff"), so nothing can earn it any more. Its counter is kept, and it stays in rewards.json until the
    /// species cleanup.
    public static let retiredWithSleep: Set<RewardCategoryID> = [.restedNights]

    public func isShipped(_ category: RewardCategoryID) -> Bool {
        !retired.contains(category) && releases.contains(RewardCategoryInfo(category).release)
    }

    /// The Focus tab, sessions and their leaves (F1).
    public var focus: Bool { releases.contains(.f1) }
    /// The Study record, F2's first slice: subjects, History and the "This week" strip. It rides on Focus, so it ships
    /// with it; the rest of F2 stays behind `.f2`.
    public var studyRecord: Bool { releases.contains(.f1) }
    /// Sounds (F2).
    public var sleepSounds: Bool { releases.contains(.f2) }
    /// Screen Time: blocking and the leaves that need it (F1).
    public var screenTime: Bool { releases.contains(.f1) }
}

/// System permissions the member has granted. Categories that need a missing one show "Needs Screen Time" and are
/// left out of next-leaf, buds, Almost there and pacing (D9).
///
/// The live app grants only what is real, never by default. DEBUG demo launches may grant more
/// (`-MapleDemoPermissions`). Bits 0 and 1 were Apple Health and a sleep tracker (no sleep in Maple, 28 Nov 2026).
public struct GrantedPermissions: OptionSet, Sendable, Hashable, Codable {
    public let rawValue: Int

    public init(rawValue: Int) {
        self.rawValue = rawValue
    }

    public static let screenTime = GrantedPermissions(rawValue: 1 << 2)
}

extension LeafAvailability {
    /// Whether `category` can be earned: shipped first, then whether this build can block, then the required
    /// permission.
    /// - Parameter blocking: What this build can do (`MapleBuild`); a free build can't block at all.
    public init(
        category: RewardCategoryID, permissions: GrantedPermissions, features: ShippedFeatures,
        blocking: BlockingCapability = .screenTime
    ) {
        guard features.isShipped(category) else {
            self = .dormant
            return
        }
        switch RewardCategoryInfo(category).requirement {
        case .none:
            self = .available
        case .screenTime:
            guard blocking.canBlock else {
                self = .notInThisBuild
                return
            }
            self = permissions.contains(.screenTime) ? .available : .needsScreenTime
        }
    }
}

extension LeafAvailability {
    /// A permission is missing that the member can turn on from Maple (Screen Time).
    public var canBeTurnedOn: Bool {
        self == .needsScreenTime
    }
}
