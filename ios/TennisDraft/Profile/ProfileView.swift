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
            CourtList(printed: true) {
                header
                OfflineNote(since: [store.offlineSince, seasons.seasonOffline].compactMap { $0 }.min())
                if let error = store.error { ErrorRow(message: error) { await store.load() } }
                season
                if let list = store.list { tournaments(list, now: context.date) } else if store.error == nil { LoadingView() }
            }
        }
        .animation(.arrive, value: store.list == nil)
        .animation(.arrive, value: seasons.season == nil)
        .barTitle(profile.username)
        .toolbar {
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

    // MARK: The top of the page

    /// My name and my links, then my place and my points in the season being played, or in the last one.
    private var header: some View {
        PageHeader(title: profile.username) {
            if store.xHandle != nil || store.instagramHandle != nil {
                AdaptiveStack(spacing: 8) {
                    if let x = store.xHandle { social("X", x, "https://x.com/\(x)") }
                    if let instagram = store.instagramHandle { social("Instagram", instagram, "https://instagram.com/\(instagram)") }
                }
            }
            if let last = mySeasons.first { MyFigures(me: last.me, count: last.players).padding(.top, 4) }
        }
    }

    @ViewBuilder private func social(_ network: String, _ handle: String, _ address: String) -> some View {
        if let url = URL(string: address) {
            Link(destination: url) { Text(verbatim: "\(network) @\(handle)").chip().contentShape(.rect.inset(by: -7)) }.buttonStyle(.pressable)
        }
    }

    // MARK: Seasons

    /// My place in each season already started, newest first.
    private var mySeasons: [(year: Int, me: Ranked, players: Int)] {
        guard let data = seasons.season else { return [] }
        return data.seasons.filter { !data.isPreSeason($0) }.compactMap { year in
            let everyone = data.everyone[year] ?? []
            return everyone.first { $0.id == profile.id }.map { (year, $0, everyone.count) }
        }
    }

    /// The rest of the season's figures, then a line for each season before it.
    @ViewBuilder private var season: some View {
        let mine = mySeasons
        if let (year, me, _) = mine.first {
            Section {
                AdaptiveStack(alignment: .top, spacing: 8) {
                    BigFigure(value: me.row.tournamentsPlayed, label: String(localized: .profilePlayed), size: 40)
                    BigFigure(value: me.row.roundsWon, label: String(localized: .profileRoundsWon), size: 40)
                    BigFigure(value: me.row.tournamentsWon, label: String(localized: .profileWon), size: 40)
                    BigFigure(value: me.row.championsPredicted, label: String(localized: .profileChampions), size: 40)
                }
                ForEach(mine.dropFirst(), id: \.year) { year, me, players in
                    Text(.profilePastSeason(year: "\(year)", rank: rankOrdinal(me.rank), count: "\(players)", points: "\(me.row.points)"))
                        .font(.subheadline).foregroundStyle(.quiet)
                }
            } header: {
                CourtHeader(String(localized: .profileMySeason(year: "\(year)")))
            }
        }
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
