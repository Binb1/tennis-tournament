import SwiftUI

/// Signed in: the four tabs, one navigation stack each.
struct MainTabs: View {
    let profile: Profile
    @State private var seasonStore: SeasonStore
    @Environment(\.colorScheme) private var scheme
    @Environment(\.scenePhase) private var scenePhase

    init(profile: Profile) {
        self.profile = profile
        _seasonStore = State(initialValue: SeasonStore(userID: profile.id))
    }

    var body: some View {
        TabView {
            Tab(.shellNavTournaments, systemImage: "trophy") {
                CourtStack {
                    TournamentsView(userID: profile.id)
                        .navigationDestination(for: Tournament.self) { TournamentView(tournament: $0, userID: profile.id) }
                        .trackScreen("tournaments")
                }
            }
            Tab(.shellNavSeason, systemImage: "list.number") {
                CourtStack { SeasonView(store: seasonStore).trackScreen("season") }
            }
            Tab(.shellNavLeagues, systemImage: "person.2") {
                CourtStack { LeaguesView(store: seasonStore).trackScreen("leagues") }
            }
            Tab(.shellNavProfile, systemImage: "person") {
                CourtStack {
                    ProfileView(profile: profile, seasons: seasonStore)
                        .navigationDestination(for: Tournament.self) { TournamentView(tournament: $0, userID: profile.id) }
                        .trackScreen("profile")
                }
            }
        }
        .tint(.white)
        .environment(\.playerScheme, scheme)
        .environment(\.colorScheme, .dark) // neutral dark glass for the tab bar; the court keeps the player's mode
        .environment(seasonStore)
        .onChange(of: scenePhase) { if scenePhase == .active { Task { await seasonStore.refresh() } } }
    }
}
