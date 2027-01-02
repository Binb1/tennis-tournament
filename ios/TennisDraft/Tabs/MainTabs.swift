import SwiftUI

extension EnvironmentValues {
    /// Goes to another tab: the season from the profile, the profile from my row in a ranking.
    @Entry var openTab: (MainTabs.Page) -> Void = { _ in }
}

/// Signed in: the five tabs, one navigation stack each.
struct MainTabs: View {
    enum Page { case tournaments, live, season, leagues, profile }

    let profile: Profile
    @State private var seasonStore: SeasonStore
    @State private var page = Page.tournaments
    @State private var leagueForm: LeagueForm?
    @State private var linkedTournament: UUID?
    /// Goes up to come back to the list of tournaments, whatever page was open over it.
    @State private var listOpened = 0
    @AppStorage(WebLink.pendingKey) private var pendingLink: URL?
    @Environment(Reminders.self) private var reminders
    @Environment(\.scenePhase) private var scenePhase

    init(profile: Profile) {
        self.profile = profile
        _seasonStore = State(initialValue: SeasonStore(userID: profile.id))
    }

    var body: some View {
        TabView(selection: Binding { page } set: { if $0 == page { showLargeTitle() }; page = $0 }) {
            Tab(.shellNavTournaments, systemImage: "trophy", value: .tournaments) {
                CourtStack {
                    TournamentsView(userID: profile.id, linked: $linkedTournament).trackScreen("tournaments").opensPlayers()
                }
                .id(listOpened)
            }
            Tab(.shellNavLive, systemImage: "dot.radiowaves.left.and.right", value: .live) {
                CourtStack { LiveView(userID: profile.id).trackScreen("live").opensPlayers() }
            }
            Tab(.shellNavSeason, systemImage: "list.number", value: .season) {
                CourtStack { SeasonView(store: seasonStore).trackScreen("season").opensPlayers() }
            }
            Tab(.shellNavLeagues, systemImage: "person.2", value: .leagues) {
                CourtStack { LeaguesView(store: seasonStore, form: $leagueForm).trackScreen("leagues").opensPlayers() }
            }
            Tab(.shellNavProfile, systemImage: "person", value: .profile) {
                CourtStack { ProfileView(profile: profile, seasons: seasonStore).trackScreen("profile").opensPlayers() }
            }
        }
        .tint(.ball)
        .environment(seasonStore)
        .environment(\.openTab) { page = $0 }
        .onChange(of: scenePhase) { if scenePhase == .active { Task { await seasonStore.refresh() } } }
        .task(id: scenePhase) { if scenePhase == .active { await reminders.refresh() } }
        .onChange(of: pendingLink, initial: true) { openLink() }
    }

    /// The tab again: the system goes to the top of the page, but leaves its large title small. A little higher, it is back.
    private func showLargeTitle() {
        func stack(in page: UIViewController?) -> UINavigationController? {
            if let tabs = page as? UITabBarController { return stack(in: tabs.selectedViewController) }
            return page as? UINavigationController ?? page?.children.lazy.compactMap(stack).first
        }
        let window = (UIApplication.shared.connectedScenes.first as? UIWindowScene)?.keyWindow
        guard let stack = stack(in: window?.rootViewController), stack.viewControllers.count == 1, stack.navigationBar.prefersLargeTitles,
              stack.navigationBar.frame.height < 60, let page = stack.topViewController?.contentScrollView(for: .top) else { return }
        page.setContentOffset(CGPoint(x: 0, y: -page.adjustedContentInset.top - 50), animated: true)
    }

    private func openLink() {
        guard let link = pendingLink.flatMap(WebLink.init) else { return }
        pendingLink = nil
        switch link {
        case .invite(let code):
            page = .leagues
            leagueForm = .join(code: code)
        case .tournament(let id):
            page = .tournaments
            linkedTournament = id
        case .tournamentList:
            page = .tournaments
            listOpened += 1
        }
    }
}
