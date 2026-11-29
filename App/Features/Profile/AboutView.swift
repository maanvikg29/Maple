import SwiftUI
import MapleCore
import MapleDesign
import MapleServices

/// About Maple: what it is in one paragraph, the version, where the species list comes from, and the privacy line.
struct AboutView: View {
    @Environment(\.theme) private var theme
    @Environment(CollectionStore.self) private var collection

    /// What Maple is: the syrup van's game, or the night's tree.
    private var what: String {
        let count = LeafCatalog.shared.species.count
        if collection.context.features.syrupVan {
            return "Maple is a focus timer with a syrup van. Set the timer and put your phone down: while you focus, Pip gathers maple leaves in the tree, and back at the van they cook into syrup."
        }
        return "Maple grows a tree from your focus. Put your phone down for a session, and you earn leaves: \(count) real maple species, each one a milestone you keep. Every leaf grows on your maple, pressed in the season you earned it."
    }

    var body: some View {
        ProfilePage("About") {
            VStack(alignment: .leading, spacing: 0) {
                Text(what)
                    .font(MapleFont.body)
                    .foregroundStyle(theme.colors.textPrimary)
                    .lineSpacing(3)
                    .fixedSize(horizontal: false, vertical: true)
                    // With the van, on a drawn cream card.
                    .modifier(AboutCard(isVan: collection.context.features.syrupVan))

                ProfileListGroup {
                    ProfileFactRow("Version", value: Self.version)
                    // The van has no leaf types (the owner, 28 Nov 2026).
                    if !collection.context.features.syrupVan {
                        ProfileFactRow("Species", value: "\(LeafCatalog.shared.species.count) maples")
                    }
                }
                .padding(.top, theme.spacing.xl)

                VStack(alignment: .leading, spacing: theme.spacing.xs) {
                    Text("Your focus and screen data never leave your iPhone.")
                    if !collection.context.features.syrupVan {
                        Text("Species list: Plants of the World Online, Royal Botanic Gardens, Kew.")
                    }
                }
                .font(MapleFont.footnote)
                .foregroundStyle(theme.colors.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, theme.spacing.listMargin)
                .padding(.top, theme.spacing.sm)
            }
        }
    }

    /// "1.0 (1)" from the bundle.
    static var version: String {
        let info = Bundle.main.infoDictionary
        let short = info?["CFBundleShortVersionString"] as? String ?? "1.0"
        guard let build = info?["CFBundleVersion"] as? String, !build.isEmpty else { return short }
        return "\(short) (\(build))"
    }
}

/// About's paragraph on a drawn cream card, with the van.
private struct AboutCard: ViewModifier {
    let isVan: Bool

    @ViewBuilder
    func body(content: Content) -> some View {
        if isVan {
            content
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.vertical, 10)
                .vanCard(padding: 16)
        } else {
            content
        }
    }
}
