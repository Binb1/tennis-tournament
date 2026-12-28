import SwiftUI

/// The Profile tab (src/pages/Profile.tsx): who I am, my seasons, my tournaments. Settings are one tap away.
struct ProfileView: View {
    let profile: Profile
    @State private var store: ProfileStore

    init(profile: Profile) {
        self.profile = profile
        _store = State(initialValue: ProfileStore(userID: profile.id))
    }

    var body: some View {
        TimelineView(.periodic(from: .now, by: 30)) { context in
            CourtList {
                if let email = supabase.auth.currentUser?.email {
                    Text(email).foregroundStyle(.quiet)
                        .listRowBackground(Color.clear)
                        .listRowInsets(EdgeInsets(top: 0, leading: 4, bottom: 8, trailing: 4))
                }
                if let error = store.error { ErrorRow(message: error) { await store.load() } }
                socials
                if let current = store.seasons.first { season(current) }
                if let list = store.list { tournaments(list, now: context.date) } else if store.error == nil { LoadingView() }
            }
        }
        .navigationTitle(profile.username)
        .toolbar {
            NavigationLink {
                SettingsView(store: store)
            } label: {
                Label(.settingsTitle, systemImage: "gearshape")
            }
        }
        .refreshable { await store.load() }
        .task { await store.load() }
    }

    // MARK: Socials

    @ViewBuilder private var socials: some View {
        if store.xHandle != nil || store.instagramHandle != nil {
            Section {
                if let x = store.xHandle, let url = URL(string: "https://x.com/\(x)") {
                    Link(destination: url) { RowLabel(title: "X", value: "@\(x)") }
                }
                if let instagram = store.instagramHandle, let url = URL(string: "https://instagram.com/\(instagram)") {
                    Link(destination: url) { RowLabel(title: "Instagram", value: "@\(instagram)") }
                }
            }
        }
    }

    // MARK: Seasons

    /// The current season in full, the past ones as a line each.
    @ViewBuilder private func season(_ current: SeasonSummary) -> some View {
        Section {
            RowLabel(title: String(localized: .profileRanking), value: place(current))
            RowLabel(title: String(localized: .profilePoints), value: "\(current.points)")
            RowLabel(title: String(localized: .profilePlayed), value: "\(current.tournamentsPlayed)")
            RowLabel(title: String(localized: .profileRoundsWon), value: "\(current.roundsWon)")
            RowLabel(title: String(localized: .profileWon), value: "\(current.tournamentsWon)")
            RowLabel(title: String(localized: .profileChampions), value: "\(current.championsPredicted)")
            ForEach(store.seasons.dropFirst()) { past in
                Text(.profilePastSeason(year: "\(past.season)", rank: ordinal(past.rank), count: "\(past.players)", points: "\(past.points)"))
                    .font(.subheadline).foregroundStyle(.quiet).rowPadding()
            }
        } header: {
            CourtHeader(String(localized: .profileMySeason(year: "\(current.season)")))
        }
    }

    /// "3rd out of 120", with "tied" when others share the rank.
    private func place(_ season: SeasonSummary) -> String {
        let text = "\(ordinal(season.rank)) \(String(localized: .profileOutOf(count: "\(season.players)")))"
        return season.tied ? text + String(localized: .tournamentTied) : text
    }

    // MARK: Tournaments

    @ViewBuilder private func tournaments(_ list: TournamentList, now: Date) -> some View {
        let mine = list.tournaments.filter { list.mine[$0.id] != nil }
        Section {
            if mine.isEmpty { Text(.profileEmpty) }
            ForEach(mine) { TournamentRow(tournament: $0, list: list, now: now, points: store.points[$0.id]) }
        } header: {
            CourtHeader(.profileMyTournaments)
        }
    }
}

/// "1er", "2nd", "3.º": the rank with its suffix, by the language's own rule.
private func ordinal(_ rank: Int) -> String {
    let format = NumberFormatter()
    format.numberStyle = .ordinal
    format.locale = Locale(identifier: Bundle.main.preferredLocalizations.first ?? "en")
    return format.string(from: rank as NSNumber) ?? "\(rank)"
}
