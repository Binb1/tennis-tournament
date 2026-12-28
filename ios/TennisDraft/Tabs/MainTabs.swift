import SwiftUI

/// Signed in: the four tabs, one navigation stack each.
struct MainTabs: View {
    let profile: Profile
    @Environment(\.theme) private var theme
    @Environment(\.accessibilityReduceTransparency) private var opaque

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
                CourtStack { ProfileView(profile: profile).trackScreen("profile") }
            }
        }
        .tint(opaque ? .white : theme.accent) // With Reduce Transparency the bar is black on a court.
    }
}

/// A tab whose screen is not built yet.
private struct PlaceholderView: View {
    let title: LocalizedStringResource

    var body: some View {
        CourtList {}.navigationTitle(title)
    }
}
