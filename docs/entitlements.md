# Entitlements & capabilities

Signing is driven by `Config/Signing.xcconfig`:

| `MAPLE_TIER` | Entitlements file | What it unlocks | Needs |
|---|---|---|---|
| `free` (current) | `Config/Entitlements/Maple-free.entitlements` | App Group | Any Apple ID (personal team) |
| `paid` | `Config/Entitlements/Maple-paid.entitlements` | + Family Controls, iCloud/CloudKit, Push | Apple Developer Program |

The Simulator needs no signing; it applies the entitlements of the selected tier automatically.

## No HealthKit (29 Nov 2026)

Maple has no sleep feature and reads nothing from Apple Health (`docs/superpowers/specs/2026-11-28-no-sleep-evening-session-design.md`). Neither tier carries a HealthKit entitlement, the Info.plist has no Health usage strings, and the background-delivery setting is gone. The App Store category is Productivity.

## Identifiers
| Purpose | Identifier |
|---|---|
| App | `com.maanvikgupta.maple` |
| Live Activity extension (F1) | `com.maanvikgupta.maple.widgets` |
| DeviceActivityMonitor extension (M3) | `com.maanvikgupta.maple.monitor` |
| DeviceActivityReport extension (M3) | `com.maanvikgupta.maple.report` |
| ShieldConfiguration extension (M3) | `com.maanvikgupta.maple.shield` |
| ShieldAction extension (M3) | `com.maanvikgupta.maple.shieldaction` |
| App Group | `group.com.maanvikgupta.maple` |
| iCloud container (M7) | `iCloud.com.maanvikgupta.maple` |

Confirm these before filing the Family Controls request; they're hard to change afterwards.

## Live Activities (F1, checked 2026-10-24)
- The app's Info.plist carries `NSSupportsLiveActivities = YES` (`INFOPLIST_KEY_NSSupportsLiveActivities` in `Config/Maple.xcconfig`). It is a key, not an entitlement, so no capability or approval is needed, and the free team can build it.
- The `MapleWidgets` extension (`Config/MapleWidgets.xcconfig`) has no entitlements file and no App Group: everything it draws arrives in the activity's attributes and content. It is embedded in both tiers.
- No push: activities are started, updated and ended by the app (`pushType: nil`), so there is no push entitlement or token to manage.
- On a free team the extension uses one more App ID of the 10 per 7 days (below).

## Requests to file once on the paid program
1. **Family Controls (Distribution)**: one request per bundle ID above that uses Screen Time: the app, `.monitor`, `.report`, `.shield`, `.shieldaction`. Approval can take weeks; development builds work without it.
2. **Private Cloud Compute model** (optional, M5): managed entitlement; requires the App Store Small Business Program and under 2M first-time downloads.

## No approval needed
App Groups, iCloud/CloudKit, Push Notifications, In-App Purchase, Background Modes (audio). AlarmKit needs `NSAlarmKitUsageDescription`; confirm on device in M6 whether provisioning needs more.

## Free-account limits to remember
- Builds expire after 7 days: re-run from Xcode. Don't delete the app, or its data goes with it.
- 10 App IDs per 7 days and 3 apps per device. Screen Time extensions are only embedded in the `paid` tier so they don't use these up; the Live Activity extension (`.widgets`) is embedded in both, so the free tier uses two App IDs.
