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
                .tint(themes.current.chalk)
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
            LoadingView()
                .frame(maxHeight: .infinity)
                .background { CourtBackground() }
        case .signedOut:
            NavigationStack { LandingView() }
        case .onboarding(let user):
            NavigationStack { OnboardingView(user: user) }
        case .signedIn(let profile):
            MainTabs(profile: profile)
        case .deleted:
            CourtPage {
                ErrorBanner(message: String(localized: .authAccountDeleted))
                SignOutButton()
            }
        case .failed(let error):
            CourtPage {
                ErrorBanner(message: String(localized: .authProfileUnavailable(error: error)), retry: session.reload)
            }
        }
    }
}

struct SignOutButton: View {
    @Environment(Session.self) private var session

    var body: some View {
        Button { Task { await session.signOut() } } label: {
            Text(.authSignOut).bold().frame(maxWidth: .infinity)
        }
        .buttonStyle(.glass)
        .controlSize(.extraLarge)
    }
}
