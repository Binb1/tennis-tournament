import SwiftUI

@main
struct TennisDraftApp: App {
    @State private var session = Session()
    @State private var themes = ThemeStore()
    @State private var blocked = BlockedPlayers()
    @AppStorage(WebLink.pendingKey) private var pendingLink: URL?
    @Environment(\.scenePhase) private var scenePhase

    init() {
        Analytics.start()
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(session)
                .environment(themes)
                .environment(blocked)
                .environment(\.theme, themes.current)
                .tint(themes.current.accent)
                .task { await session.listen() }
                .onOpenURL { if WebLink($0) != nil { pendingLink = $0 } } // MainTabs opens it, once signed in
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
            CourtStack { LandingView() }
        case .onboarding(let user):
            CourtStack { OnboardingView(user: user) }
        case .signedIn(let profile):
            MainTabs(profile: profile)
        case .deleted:
            CourtList {
                Section {
                    Text(.authAccountDeleted)
                    SignOutButton()
                }
            }
        case .failed(let error):
            CourtList { ErrorRow(message: String(localized: .authProfileUnavailable(error: error)), retry: session.reload) }
        }
    }
}
