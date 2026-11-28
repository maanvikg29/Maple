import Foundation

/// Files from features Maple no longer has (no sleep in Maple, 28 Nov 2026): Apple Health's permission record, its
/// sleep import cache and wind-down's bedside log, with any damaged copies `JSONStorage` set aside. Deleted at launch;
/// a file that isn't there, or can't be deleted yet (before first unlock), is left for the next launch. Never creates
/// anything.
nonisolated public enum RetiredFiles {
    static let names = ["health.json", "bedside.json", "LocalHealth"]
    static let damagedPrefixes = ["health.damaged-", "bedside.damaged-"]

    public static func remove(in directory: URL) {
        let manager = FileManager.default
        for name in names {
            try? manager.removeItem(at: directory.appendingPathComponent(name))
        }
        let left = (try? manager.contentsOfDirectory(atPath: directory.path)) ?? []
        for name in left where damagedPrefixes.contains(where: { name.hasPrefix($0) }) {
            try? manager.removeItem(at: directory.appendingPathComponent(name))
        }
    }
}
