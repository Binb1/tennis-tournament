import SwiftUI

@main
struct TennisDraftApp: App {
    @State private var session = Session()
    @State private var themes = ThemeStore()
    @Environment(\.scenePhase) private var scenePhase

    init() {
        Analytics.start()
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(session)
                .environment(themes)
                .environment(\.theme, themes.current)
                .tint(themes.current.color)
                .task { await session.listen() }
        }
        .onChange(of: scenePhase, initial: true) {
            if scenePhase == .active { Task { await themes.loadLiveMasters() } }
        }
    }
}

/// The screen for who is signed in.
private struct RootView: View {
    @Environment(Session.self) private var session

    var body: some View {
        switch session.state {
        case .loading:
            // The launch screen's mark stays up while the session is restored.
            Image(.ballMark).resizable().scaledToFit().frame(width: 96, height: 96)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Color(.systemGroupedBackground))
                .accessibilityLabel(Text(.shellLoading))
        case .signedOut:
            NavigationStack { LandingView() }
        case .onboarding(let user):
            NavigationStack { OnboardingView(user: user) }
        case .signedIn(let profile):
            MainTabs(profile: profile)
        case .deleted:
            ContentUnavailableView {
                Label(.authAccountDeleted, systemImage: "person.crop.circle.badge.xmark")
            } actions: {
                SignOutButton()
            }
        case .failed(let error):
            ErrorView(message: String(localized: .authProfileUnavailable(error: error)), retry: session.reload)
        }
    }
}
