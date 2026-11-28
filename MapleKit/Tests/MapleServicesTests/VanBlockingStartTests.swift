import Foundation
import Testing
@testable import MapleCore
@testable import MapleServices

@Suite("The van's block mode at the start")
struct VanBlockingStartTests {
    private let six = AppSet(id: AppSet.distractionsID, name: "Distractions", selection: Data("six".utf8),
                             summary: SelectionSummary(mode: .blockThese, apps: 6, sites: 0, categories: 0))

    @Test("All apps is its own list, never one of the member's: nothing on its allow list, so every app is blocked")
    func allAppsSet() {
        let all = AppSet.allApps
        #expect(all.name == "All apps")
        #expect(all.selection.isEmpty)
        #expect(all.summary == .allApps)
        #expect(!AppSet.starters().contains { $0.id == all.id })
    }

    @Test("A start blocks all apps with nothing chosen, the chosen list once there is one, and nothing as a plain timer")
    func startSet() {
        let allApps = VanBlocking(buildCanBlock: true, isAllowed: true, wantsBlock: true, hasApps: false)
        #expect(allApps.startSet(chosen: nil) == .allApps)
        #expect(allApps.startSet(chosen: AppSet.starters()[0]) == .allApps)
        let on = VanBlocking(buildCanBlock: true, isAllowed: true, wantsBlock: true, hasApps: true)
        #expect(on.startSet(chosen: six) == six)
        for plain in [VanBlocking.unavailable, .needsScreenTime, .off] {
            #expect(plain.startSet(chosen: six) == nil)
        }
    }
}
