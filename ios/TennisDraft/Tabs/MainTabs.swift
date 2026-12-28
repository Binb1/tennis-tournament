import SwiftUI

/// Signed in: the four tabs, one navigation stack each.
struct MainTabs: View {
    let profile: Profile

    var body: some View {
        TabView {
            Tab(.shellNavTournaments, systemImage: "trophy") {
                NavigationStack {
                    TournamentsView(userID: profile.id)
                        .navigationDestination(for: Tournament.self) { TournamentView(tournament: $0, userID: profile.id) }
                        .trackScreen("tournaments")
                }
            }
            Tab(.shellNavSeason, systemImage: "list.number") {
                NavigationStack { PlaceholderView(title: .shellNavSeason).trackScreen("season") }
            }
            Tab(.shellNavLeagues, systemImage: "person.2") {
                NavigationStack { PlaceholderView(title: .shellNavLeagues).trackScreen("leagues") }
            }
            Tab(.shellNavProfile, systemImage: "person") {
                NavigationStack { ProfileView(profile: profile).trackScreen("profile") }
            }
        }
    }
}

/// A tab whose screen is not built yet.
private struct PlaceholderView: View {
    let title: LocalizedStringResource

    var body: some View {
        List {}
            .courtWash()
            .overlay { ContentUnavailableView { Label(title, systemImage: "hammer") } }
            .navigationTitle(title)
    }
}
