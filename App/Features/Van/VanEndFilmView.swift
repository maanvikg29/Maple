import MapleCore
import MapleServices
import SwiftUI

/// Pip's film as a session ends, before its receipt (spec `2026-11-29-pip-films-design.md` §2.3, §2.4): after a
/// finished session he climbs down with his full basket, runs home, tips its leaves into the big basket as the counter
/// ticks up, and puts it back on the bench; after one ended early he tumbles, picks up the empty basket and walks home.
///
/// The session has already ended (the apps are back); this only shows it. It plays once, and a tap skips it.
struct VanEndFilmView: View {
    let session: SessionRecord
    let film: VanFilm
    let onDone: () -> Void

    @Environment(FocusSessionStore.self) private var sessions
    @Environment(WorkshopStore.self) private var workshop
    @Environment(FocusTabState.self) private var tab
    /// The counter: the van's leaves before this session's, and with them.
    @State private var leaves: (before: Int, after: Int)?

    var body: some View {
        // His basket is as full as the session's was, and he goes on from where its screen had him.
        VanFilmPlayer(film: film, leaves: leaves, settledFraction: session.fractionAtEnd, catchesFrom: tab.pipCatches, onDone: onDone)
            .task {
                // The van's leaves come from the whole ledger; looking again at the same ledger adds nothing, so this
                // is safe whether or not home has already counted this session.
                await sessions.loadHistory()
                let arrived = workshop.collect(from: sessions.history)
                // Without the van's leaves, home shows no counter, and nor does the film.
                guard workshop.isAvailable else { return }
                // The leaves that just came in, or (when home counted them already) this session's own.
                let earned = film == .end ? (arrived > 0 ? arrived : LeafEarnings.leaves(of: session, tuning: workshop.tuning)) : 0
                leaves = (max(0, workshop.leaves - earned), workshop.leaves)
            }
    }
}
