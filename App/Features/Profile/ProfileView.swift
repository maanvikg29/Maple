import SwiftUI
import MapleCore
import MapleDesign
import MapleServices

/// The pages the Profile sheet pushes. Challenges and "Export and delete" join once they ship (spec §8.3).
enum ProfileRoute: Hashable {
    case settings
    case privacy
    case about
    #if DEBUG
    case designSystem
    case ledgerInspector
    #endif
}

/// The Profile sheet (spec §8.3), presented `.large` from Home's avatar: the featured leaf, the maple's stage and
/// age, totals for the categories that exist, and the rows to Settings, Privacy, About and (DEBUG) the design
/// system. It brings its own navigation stack and sheet styling, so presenters only write
/// `.sheet(isPresented: $showsProfile) { ProfileView() }`.
struct ProfileView: View {
    @Environment(\.theme) private var theme
    @State private var path: [ProfileRoute]

    /// - Parameter path: Pages to open on arrival, e.g. `[.privacy]` from the rarity explainer's "Privacy settings".
    init(path: [ProfileRoute]? = nil) {
        _path = State(initialValue: path ?? ProfileRoute.launchPath)
    }

    var body: some View {
        NavigationStack(path: $path) {
            ProfileHome()
                .navigationDestination(for: ProfileRoute.self) { route in
                    switch route {
                    case .settings: SettingsView()
                    case .privacy: PrivacyView()
                    case .about: AboutView()
                    #if DEBUG
                    case .designSystem: DesignSystemView()
                    case .ledgerInspector: LedgerInspector()
                    #endif
                    }
                }
        }
        // With the van, its sky behind the drawn cream cards, as its other sheets.
        .environment(\.profilePageBackground, theme.look == .van ? VanPalette.sky : theme.colors.surface2)
        .presentationDetents([.large])
        .presentationBackground(theme.look == .van ? VanPalette.sky : theme.colors.surface2)
    }
}

private struct ProfileHome: View {
    @Environment(\.theme) private var theme
    @Environment(\.dismiss) private var dismiss
    @Environment(CollectionStore.self) private var collection

    var body: some View {
        let totals = collection.totals
        let van = collection.context.features.syrupVan
        ScrollView {
            VStack(spacing: 0) {
                let items = ProfileTotalItem.items(totals)
                if van {
                    // The van's way out: a drawn Done plate where the system's close button was.
                    HStack {
                        Spacer()
                        Button("Done") { dismiss() }
                            .font(.system(.subheadline, design: .rounded).weight(.bold))
                            .foregroundStyle(VanPalette.outline)
                            .modifier(VanPlate())
                            .buttonStyle(.plain)
                    }
                    .padding(.top, theme.spacing.md)
                    VanProfileHeader(days: ProfileSummary.days(totals), items: items)
                } else {
                    FeaturedLeaf()
                        .padding(.top, theme.spacing.xs)

                    VStack(spacing: theme.spacing.xxs) {
                        Text("Your maple")
                            .font(MapleFont.screenTitle)
                            .tracking(-0.3)
                            .foregroundStyle(theme.colors.textPrimary)
                            .accessibilityAddTraits(.isHeader)
                        Text(ProfileSummary.line(totals))
                            .font(MapleFont.callout)
                            .monospacedDigit()
                            .foregroundStyle(theme.colors.textSecondary)
                            .accessibilityLabel(ProfileSummary.spoken(totals))
                    }
                    .multilineTextAlignment(.center)
                    .padding(.top, theme.spacing.lg)

                    if !items.isEmpty {
                        ProfileTotalsRow(items: items)
                            .padding(.top, theme.spacing.xl)
                    }
                }

                ProfileListGroup {
                    NavigationLink(value: ProfileRoute.settings) { ProfileNavigationRow("Settings") }
                    NavigationLink(value: ProfileRoute.privacy) { ProfileNavigationRow("Privacy") }
                    NavigationLink(value: ProfileRoute.about) { ProfileNavigationRow("About") }
                }
                .buttonStyle(.profileRow)
                .padding(.top, theme.spacing.xxl)

                #if DEBUG
                ProfileListGroup {
                    NavigationLink(value: ProfileRoute.designSystem) { ProfileNavigationRow("Design system") }
                }
                .buttonStyle(.profileRow)
                .padding(.top, theme.spacing.groupGap)
                #endif
            }
            .padding(.horizontal, theme.spacing.listMargin)
            .padding(.bottom, theme.spacing.xxxl)
        }
        .scrollBounceBehavior(.basedOnSize)
        .scrollEdgeEffectStyle(.soft, for: .top)
        .background(van ? VanPalette.sky : theme.colors.surface2)
        .navigationTitle("Profile")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(removing: .title)
        .toolbar {
            if !van {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(role: .close) { dismiss() }
                }
            }
        }
        .toolbar(van ? .hidden : .automatic, for: .navigationBar)
    }
}

/// The featured leaf as a 96pt specimen: the member's choice from leaf detail, else the newest leaf, in the
/// colourway it was pressed in. Before the first leaf (never seen after onboarding) a closed neutral bud.
private struct FeaturedLeaf: View {
    @Environment(CollectionStore.self) private var collection

    var body: some View {
        let id = collection.featuredLeaf
        let species = id.flatMap { LeafCatalog.shared.species(id: $0) }
        let unlock = id.flatMap { collection.unlock(for: $0) }
        Group {
            if let species, let unlock {
                SpecimenView(species: species, colourway: unlock.colourway, size: 96)
            } else {
                BudGlyph(waiting: false, progress: 1)
                    .frame(width: 96, height: 96 * 1.12)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(species.map { "Featured leaf: \($0.displayName)" } ?? "Your maple's first bud")
        .accessibilityAddTraits(.isImage)
    }
}

/// The top of the profile with the van: Pip's drawn face in a big round frame, "Pip's van" and the days under it,
/// and the totals on small drawn cards with their pictures (the owner, 28 Nov 2026, of the whole-body picture and the
/// plain numbers: "this isnt looking any good add pip's headshot here").
private struct VanProfileHeader: View {
    let days: String?
    let items: [ProfileTotalItem]

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        VStack(spacing: 0) {
            VanMedallion(name: "VanIconPip", size: 118, fill: VanPalette.goldLight)
                .padding(.top, 6)
            Text("Pip's van")
                .font(.system(.title, design: .rounded).weight(.heavy))
                .foregroundStyle(VanPalette.outline)
                .accessibilityAddTraits(.isHeader)
                .padding(.top, 14)
            if let days {
                Text("\(days) with Pip")
                    .font(.system(.subheadline, design: .rounded).weight(.semibold))
                    .monospacedDigit()
                    .foregroundStyle(VanPalette.outline.opacity(0.65))
                    .padding(.top, 2)
            }
            if !items.isEmpty {
                let layout = dynamicTypeSize.isAccessibilitySize
                    ? AnyLayout(VStackLayout(spacing: 10)) : AnyLayout(HStackLayout(alignment: .top, spacing: 12))
                layout {
                    ForEach(items) { item in
                        card(item)
                    }
                }
                .padding(.top, 22)
            }
        }
        .frame(maxWidth: .infinity)
    }

    private func card(_ item: ProfileTotalItem) -> some View {
        VStack(spacing: 4) {
            HStack(spacing: 6) {
                VanIcon(name: Self.icon(for: item.kind), size: 34)
                Text(item.value)
                    .font(.system(.title2, design: .rounded).weight(.heavy))
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
            }
            Text(item.caption)
                .font(.system(.footnote, design: .rounded).weight(.semibold))
                .opacity(0.7)
                .lineLimit(2)
                .multilineTextAlignment(.center)
        }
        .foregroundStyle(VanPalette.outline)
        .padding(.vertical, 12)
        .padding(.horizontal, 10)
        .frame(maxWidth: .infinity)
        .vanInked(.roundedRect(radius: 18), fill: VanPalette.cream)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(item.spoken)
    }

    /// Time saved is the timer's clock, sessions the study record's notebook.
    private static func icon(for kind: ProfileTotalItem.Kind) -> String {
        switch kind {
        case .hoursSaved: "VanIconClock"
        case .sessions: "VanIconRecord"
        case .phoneFreeMornings: "VanIconBasket"
        }
    }
}

/// "Young maple · 23 leaves · 41 days", and its spoken form. `totals.leaves` counts opened leaves only (spec §5.2).
/// Without `stage` it starts at the leaves. With the van (no growing tree, no leaf types) only the days show (`days`).
enum ProfileSummary {
    /// "41 days", or nil before the first.
    static func days(_ totals: ProfileTotals) -> String? {
        guard totals.tendedDays > 0 else { return nil }
        return totals.tendedDays == 1 ? "1 day" : "\(totals.tendedDays.formatted()) days"
    }

    static func line(_ totals: ProfileTotals, stage: Bool = true) -> String {
        var parts = stage ? [totals.stage.displayName] : []
        parts.append(totals.leaves == 1 ? "1 leaf" : "\(totals.leaves.formatted()) leaves")
        if totals.tendedDays > 0 {
            parts.append(totals.tendedDays == 1 ? "1 day" : "\(totals.tendedDays.formatted()) days")
        }
        return parts.joined(separator: " · ")
    }

    static func spoken(_ totals: ProfileTotals, stage: Bool = true) -> String {
        let leaves = LeafCount(opened: totals.leaves, total: LeafCatalog.shared.species.count).spoken
        var sentence = stage ? "\(totals.stage.displayName), \(leaves)" : leaves.prefix(1).uppercased() + leaves.dropFirst()
        if totals.tendedDays > 0 {
            let over = stage ? "grown over" : "over"
            sentence += totals.tendedDays == 1 ? ", \(over) 1 day" : ", \(over) \(totals.tendedDays) days"
        }
        return sentence + "."
    }
}

/// One number in the totals row. Only categories that exist for the member appear (spec §8.3).
struct ProfileTotalItem: Identifiable, Equatable {
    /// Which total it is, for its picture.
    enum Kind: Equatable {
        case hoursSaved, sessions, phoneFreeMornings
    }

    var id: String { caption }
    let kind: Kind
    let value: String
    let caption: String
    let spoken: String

    static func items(_ totals: ProfileTotals) -> [ProfileTotalItem] {
        var items: [ProfileTotalItem] = []
        if let hours = totals.hoursSaved {
            let value = hours.formatted(.number.precision(.fractionLength(0...1)))
            items.append(ProfileTotalItem(kind: .hoursSaved, value: value, caption: hours == 1 ? "hour saved" : "hours saved",
                                          spoken: "\(value) \(hours == 1 ? "hour" : "hours") saved"))
        }
        if let sessions = totals.sessionsFinished {
            items.append(count(sessions, kind: .sessions, one: "session", many: "sessions"))
        }
        if let mornings = totals.phoneFreeMornings {
            items.append(count(mornings, kind: .phoneFreeMornings, one: "phone-free morning", many: "phone-free mornings"))
        }
        return items
    }

    private static func count(_ value: Int, kind: Kind, one: String, many: String) -> ProfileTotalItem {
        let caption = value == 1 ? one : many
        return ProfileTotalItem(kind: kind, value: value.formatted(), caption: caption, spoken: "\(value.formatted()) \(caption)")
    }
}

/// Up to four totals in 28pt numerals over 13pt captions, sharing the width. At accessibility text sizes they
/// become left-aligned lines.
private struct ProfileTotalsRow: View {
    @Environment(\.theme) private var theme
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    let items: [ProfileTotalItem]

    var body: some View {
        if dynamicTypeSize.isAccessibilitySize {
            VStack(alignment: .leading, spacing: theme.spacing.sm) {
                ForEach(items) { item in
                    HStack(alignment: .firstTextBaseline, spacing: theme.spacing.xs) {
                        StatNumber(item.value, size: .total)
                        Text(item.caption)
                            .font(MapleFont.footnote)
                            .foregroundStyle(theme.colors.textSecondary)
                    }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(item.spoken)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        } else {
            HStack(alignment: .top, spacing: theme.spacing.xs) {
                ForEach(items) { item in
                    VStack(spacing: theme.spacing.xxs) {
                        StatNumber(item.value, size: .total)
                        Text(item.caption)
                            .font(MapleFont.footnote)
                            .foregroundStyle(theme.colors.textSecondary)
                            .multilineTextAlignment(.center)
                            .lineLimit(2)
                    }
                    .frame(maxWidth: .infinity)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(item.spoken)
                }
            }
        }
    }
}

#if DEBUG
extension ProfileRoute {
    /// `-MapleDemoProfile settings|privacy|rarity|about|design|ledger` opens the sheet on that page (with
    /// `-MapleDemoPresent profile`); docs/debug-launch-arguments.md.
    static var launchPath: [ProfileRoute] {
        switch UserDefaults.standard.string(forKey: "MapleDemoProfile") {
        case "settings": [.settings]
        case "privacy", "rarity": [.privacy]
        case "about": [.about]
        case "design": [.designSystem]
        case "ledger": [.settings, .ledgerInspector]
        default: []
        }
    }
}
#else
extension ProfileRoute {
    static var launchPath: [ProfileRoute] { [] }
}
#endif
