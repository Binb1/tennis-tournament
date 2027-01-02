import SwiftUI

@main
struct TennisDraftApp: App {
    @UIApplicationDelegateAdaptor private var reminders: Reminders
    @State private var session = Session()
    @State private var themes = ThemeStore()
    @State private var blocked = BlockedPlayers()
    @State private var daylight = Daylight()
    @AppStorage(WebLink.pendingKey) private var pendingLink: URL?
    @Environment(\.scenePhase) private var scenePhase

    init() {
        Analytics.start()
        SystemText.useFonts()
        UprightPictures.prepare(themes.current.id)
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .opening(ready: session.state != .loading || IntroView.isDue)
                .environment(session)
                .environment(themes)
                .environment(blocked)
                .environment(\.theme, themes.current)
                .environment(\.cardScheme, daylight.scheme)
                .onAppear { daylight.follow() }
                .tint(.white)
                .font(.body)
                .environment(\.lineSpacing, 2) // Archivo's lines are closer than the system's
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
    @Environment(ThemeStore.self) private var themes
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var intro = IntroView.isDue

    var body: some View {
        ZStack {
            // Not before the end of the introduction: a link waiting for its screen opens there.
            if intro {
                IntroView(from: themes.slam ?? ThemeStore.nextSlam()) { withAnimation(.smooth(duration: 0.45)) { intro = false } }
                    .zIndex(1)
                    .transition(.opacity.combined(with: .scale(reduceMotion ? 1 : 1.1)))
            } else {
                screen.transition(.identity)
            }
        }
    }

    @ViewBuilder private var screen: some View {
        switch session.state {
        case .loading:
            Court()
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
