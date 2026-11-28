import MapleCore
import SwiftUI

/// What "Turn on" does for a missing permission. Screen Time is the only one Maple asks for (no sleep in Maple, 28 Nov
/// 2026): it opens the Focus tab's Needs Screen Time (F1 design §5.3), because Maple's page in iOS Settings has no
/// Screen Time switch. Home and the Herbarium close their sheets and covers when the Focus tab is asked for.
@MainActor
func turnOnPermission(_ availability: LeafAvailability, router: AppRouter) {
    switch availability {
    case .needsScreenTime:
        router.showFocus(.needsScreenTime)
    case .available, .dormant, .notInThisBuild:
        break
    }
}
