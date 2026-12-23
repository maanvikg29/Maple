#if DEBUG
import MapleCore
import MapleDesign
import SwiftUI

/// DEBUG only: opens the app-level screens named by `-MapleDemoPresent` on launch, so each can be screenshotted
/// in the simulator without tapping (docs/debug-launch-arguments.md). `schedule` and its `schedule:…` forms open
/// Settings in the Profile sheet, which then opens the schedule editor (`SleepDemo`). `-MapleDemoFilm` plays one of
/// Pip's films, and `-MapleDemoPipPose` opens the bench of his limit poses (`VanPipPoseBench`). Feature-level routes
/// are handled by the features themselves, and `onboarding` by `RootView`'s first-run gate (`MapleApp.needsOnboarding`).
private enum DemoPresentation: String, Identifiable {
    case reveal, profile, schedule, tumble, walk, film, pipPose

    var id: String { rawValue }

    /// The Profile sheet (on Settings, for the schedule editor); the others are full-screen covers.
    var isSheet: Bool { self == .profile || self == .schedule }

    static var requested: DemoPresentation? {
        if UserDefaults.standard.string(forKey: "MapleDemoFilm") != nil { return .film }
        if UserDefaults.standard.string(forKey: "MapleDemoPipPose") != nil { return .pipPose }
        guard let value = UserDefaults.standard.string(forKey: "MapleDemoPresent") else { return nil }
        if value.hasPrefix("schedule:") { return .schedule }
        return DemoPresentation(rawValue: value)
    }
}

private struct DemoPresenter: ViewModifier {
    @State private var cover: DemoPresentation? = DemoPresentation.requested.flatMap { $0.isSheet ? nil : $0 }
    @State private var sheet: DemoPresentation? = DemoPresentation.requested.flatMap { $0.isSheet ? $0 : nil }

    func body(content: Content) -> some View {
        content
            // Home holds its frame under a cover, as under its own (`HomeView`), so a film here costs what a real one does.
            .environment(\.treeScenesPaused, cover != nil)
            .fullScreenCover(item: $cover) { presentation in
                switch presentation {
                case .reveal: RevealFlow()
                // Pip's films (`-MapleDemoFilm start|end|endEarly[:seconds]`), played or held over the app; the old
                // names for the two at a session's end play their films.
                case .tumble: VanFilmPlayer(film: .endEarly, onDone: {})
                case .walk: VanFilmPlayer(film: .end, leaves: (60, 72), onDone: {})
                case .film: Self.film()
                case .pipPose: VanPipPoseBench(index: VanPipDemo.pose)
                case .profile, .schedule: EmptyView()
                }
            }
            .sheet(item: $sheet) { presentation in
                ProfileView(path: presentation == .schedule ? [.settings] : nil)
            }
    }
}

extension DemoPresenter {
    /// `-MapleDemoFilm <film>` plays it; `<film>:<seconds>` holds that frame.
    @ViewBuilder
    fileprivate static func film() -> some View {
        let parts = (UserDefaults.standard.string(forKey: "MapleDemoFilm") ?? "").split(separator: ":").map(String.init)
        let film: VanFilm = switch parts.first {
        case "end": .end
        case "endEarly": .endEarly
        default: .start
        }
        VanFilmPlayer(film: film, leaves: film == .end ? (60, 72) : nil, onDone: {}, heldAt: parts.count > 1 ? Double(parts[1]) : nil)
    }
}

extension View {
    func demoPresenter() -> some View {
        modifier(DemoPresenter())
    }
}
#endif
