import SwiftUI

/// The Profile tab (src/pages/Profile.tsx): who I am, my seasons, my tournaments. Settings are one tap away.
struct ProfileView: View {
    /// The way to the settings. (A link that holds its view would lose them when a page opens from there.)
    private enum Page { case settings }

    let profile: Profile
    let seasons: SeasonStore
    @State private var store: ProfileStore

    init(profile: Profile, seasons: SeasonStore) {
        self.profile = profile
        self.seasons = seasons
        _store = State(initialValue: ProfileStore(userID: profile.id))
    }

    var body: some View {
        TimelineView(.periodic(from: .now, by: 30)) { context in
            CourtList {
                OfflineNote(since: [store.offlineSince, seasons.seasonOffline].compactMap { $0 }.min())
                if let error = store.error { ErrorRow(message: error) { await store.load() } }
                socials
                season
                if let list = store.list { tournaments(list, now: context.date) } else if store.error == nil { LoadingView() }
            }
        }
        .navigationTitle(profile.username)
        .toolbar {
            ToolbarItem(placement: .largeSubtitle) {
                Text(supabase.auth.currentUser?.email ?? "").font(.subheadline).foregroundStyle(.white).lineLimit(1).truncationMode(.middle)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            ToolbarItem(placement: .topBarTrailing) {
                NavigationLink(value: Page.settings) { Label(.settingsTitle, systemImage: "gearshape") }
            }
        }
        .navigationDestination(for: Page.self) { _ in SettingsView(store: store) }
        .seasonPages()
        .refreshable { await store.load(); await seasons.loadSeason(refresh: true) }
        .task { await seasons.loadSeason() }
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

    /// My place in each season already started, newest first: the current one in full, the past ones as a line each.
    @ViewBuilder private var season: some View {
        if let data = seasons.season {
            let mine = data.seasons.filter { !data.isPreSeason($0) }.compactMap { season in
                data.everyone[season]?.first { $0.id == profile.id }.map { (season, $0, data.everyone[season]!.count) }
            }
            if let (year, me, players) = mine.first {
                Section {
                    RowLabel(title: String(localized: .profileRanking), value: place(me, of: players))
                    RowLabel(title: String(localized: .profilePoints), value: "\(me.row.points)")
                    RowLabel(title: String(localized: .profilePlayed), value: "\(me.row.tournamentsPlayed)")
                    RowLabel(title: String(localized: .profileRoundsWon), value: "\(me.row.roundsWon)")
                    RowLabel(title: String(localized: .profileWon), value: "\(me.row.tournamentsWon)")
                    RowLabel(title: String(localized: .profileChampions), value: "\(me.row.championsPredicted)")
                    ForEach(mine.dropFirst(), id: \.0) { year, me, players in
                        Text(.profilePastSeason(year: "\(year)", rank: rankOrdinal(me.rank), count: "\(players)", points: "\(me.row.points)"))
                            .font(.subheadline).foregroundStyle(.quiet).wholeHeight()
                    }
                } header: {
                    CourtHeader(String(localized: .profileMySeason(year: "\(year)")))
                }
            }
        }
    }

    /// "3rd out of 120", with "tied" when others share the rank.
    private func place(_ me: Ranked, of players: Int) -> String {
        let text = "\(rankOrdinal(me.rank)) \(String(localized: .profileOutOf(count: "\(players)")))"
        return me.tied ? text + String(localized: .tournamentTied) : text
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
