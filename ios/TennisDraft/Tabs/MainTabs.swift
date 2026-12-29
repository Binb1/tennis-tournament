import SwiftUI

/// Signed in: the five tabs, one navigation stack each.
struct MainTabs: View {
    private enum Page { case tournaments, live, season, leagues, profile }

    let profile: Profile
    @State private var seasonStore: SeasonStore
    @State private var page = Page.tournaments
    @State private var leagueForm: LeagueForm?
    @State private var linkedTournament: UUID?
    @AppStorage(WebLink.pendingKey) private var pendingLink: URL?
    @Environment(\.colorScheme) private var scheme
    @Environment(\.scenePhase) private var scenePhase

    init(profile: Profile) {
        self.profile = profile
        _seasonStore = State(initialValue: SeasonStore(userID: profile.id))
    }

    var body: some View {
        TabView(selection: $page) {
            Tab(.shellNavTournaments, systemImage: "trophy", value: .tournaments) {
                CourtStack {
                    tournaments
                        .navigationDestination(for: Tournament.self) { TournamentView(tournament: $0, userID: profile.id) }
                        .trackScreen("tournaments")
                }
            }
            Tab(.shellNavLive, systemImage: "dot.radiowaves.left.and.right", value: .live) {
                CourtStack { LiveView(userID: profile.id).trackScreen("live") }
            }
            Tab(.shellNavSeason, systemImage: "list.number", value: .season) {
                CourtStack { SeasonView(store: seasonStore).trackScreen("season") }
            }
            Tab(.shellNavLeagues, systemImage: "person.2", value: .leagues) {
                CourtStack { LeaguesView(store: seasonStore, form: $leagueForm).trackScreen("leagues") }
            }
            Tab(.shellNavProfile, systemImage: "person", value: .profile) {
                CourtStack {
                    ProfileView(profile: profile, seasons: seasonStore)
                        .navigationDestination(for: Tournament.self) { TournamentView(tournament: $0, userID: profile.id) }
                        .trackScreen("profile")
                }
            }
        }
        .tint(.ball)
        .environment(\.playerScheme, scheme)
        .environment(\.colorScheme, .dark) // neutral dark glass for the tab bar; the court keeps the player's mode
        .environment(seasonStore)
        .onChange(of: scenePhase) { if scenePhase == .active { Task { await seasonStore.refresh() } } }
        .onChange(of: pendingLink, initial: true) { openLink() }
    }

    @ViewBuilder private var tournaments: some View {
        #if DEBUG
        if CardVariant.samplesPage > 0 { CardSamplesView() } else { TournamentsView(userID: profile.id, linked: $linkedTournament) }
        #else
        TournamentsView(userID: profile.id, linked: $linkedTournament)
        #endif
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
        }
    }
}
