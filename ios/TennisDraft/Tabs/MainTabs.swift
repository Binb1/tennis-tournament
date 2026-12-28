import SwiftUI

/// Signed in: the four tabs, one navigation stack each.
struct MainTabs: View {
    let profile: Profile
    @Environment(\.colorScheme) private var scheme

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
                CourtStack { PlaceholderView(title: .shellNavSeason).trackScreen("season") }
            }
            Tab(.shellNavLeagues, systemImage: "person.2") {
                CourtStack { PlaceholderView(title: .shellNavLeagues).trackScreen("leagues") }
            }
            Tab(.shellNavProfile, systemImage: "person") {
                CourtStack {
                    ProfileView(profile: profile)
                        .navigationDestination(for: Tournament.self) { TournamentView(tournament: $0, userID: profile.id) }
                        .trackScreen("profile")
                }
            }
        }
        .tint(.white)
        .environment(\.playerScheme, scheme)
        .environment(\.colorScheme, .dark) // neutral dark glass for the tab bar; the court keeps the player's mode
    }
}

/// A tab whose screen is not built yet.
private struct PlaceholderView: View {
    let title: LocalizedStringResource

    var body: some View {
        CourtList {}.navigationTitle(title)
    }
}
