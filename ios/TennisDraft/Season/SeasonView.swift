import SwiftUI

/// The pages reached from the Season tab.
enum SeasonPage: Hashable { case points, rules }

/// The Season tab (src/pages/Season.tsx): every player's points of the year, my rank first.
struct SeasonView: View {
    let store: SeasonStore
    /// The league the ranking is cut to, as on the website; empty is everyone.
    @AppStorage("leagueScope") private var scopeID = ""
    @State private var chosen: Int?
    @State private var query = ""

    var body: some View {
        ScrollViewReader { proxy in
            CourtList {
                if let error = store.seasonError { ErrorRow(message: error) { await store.loadSeason(refresh: true) } }
                if let data = store.season {
                    content(data)
                } else if store.seasonError == nil {
                    LoadingView()
                }
            }
            .toolbar {
                if let me = ranked.first(where: { $0.id == store.userID }) {
                    Button(.shellFindMe) { query = ""; withAnimation { proxy.scrollTo(me.id, anchor: .center) } }
                }
            }
        }
        .navigationTitle(store.season == nil ? .shellNavSeason : .seasonTitle(year: String(season)))
        .searchable(text: $query, prompt: Text(.seasonSearch))
        .refreshable { await store.loadSeason(refresh: true); await store.loadLeagues(refresh: true) }
        .task { await store.loadSeason(); await store.loadLeagues() }
        .navigationDestination(for: SeasonPage.self) { page in
            switch page {
            case .points: PointsView().trackScreen("points")
            case .rules: RulesView().trackScreen("rules")
            }
        }
    }

    private var season: Int { chosen ?? store.season?.current ?? 0 }
    private var league: League? { store.leagues?.first { $0.id.uuidString == scopeID } }

    private var ranked: [Ranked] { store.season?.ranking(of: season, among: league?.memberIDs) ?? [] }

    @ViewBuilder private func content(_ data: SeasonData) -> some View {
        let ranked = ranked
        let preSeason = data.isPreSeason(season)
        let me = ranked.first { $0.id == store.userID }
        notes(data, preSeason: preSeason, empty: ranked.isEmpty)
        if let me {
            Section { MyRank(me: me, preSeason: preSeason, count: ranked.count) }
        }
        filters(data)
        Section {
            NavigationLink(value: SeasonPage.points) { RowLabel(title: String(localized: .seasonHowToScore), subtitle: String(localized: .seasonIntro)) }
            NavigationLink(.pointsRules, value: SeasonPage.rules)
        }
        let shown = query.isEmpty ? ranked : ranked.filter { $0.row.name.localizedCaseInsensitiveContains(query.trimmingCharacters(in: .whitespaces)) }
        if !ranked.isEmpty && shown.isEmpty { Section { Text(.seasonNoneFound) } }
        // Before the first tournament everyone is at 0: no ranks yet.
        Section {
            ForEach(shown) { entry in
                StandingRow(
                    rank: preSeason ? "–" : String(entry.rank), name: entry.row.name, detail: detail(entry.row),
                    points: entry.row.points, mine: entry.id == store.userID
                )
                .id(entry.id)
                .standingBackground(mine: entry.id == store.userID)
            }
        }
    }

    @ViewBuilder private func notes(_ data: SeasonData, preSeason: Bool, empty: Bool) -> some View {
        let reset = data.resetAt.flatMap { Calendar.current.component(.year, from: $0) == season ? $0 : nil }
        let starts = preSeason && data.latest?.season == season && !empty ? data.latest?.opensAt : nil
        if starts != nil || reset != nil || empty {
            Section {
                if let starts { Text(.seasonStartsOn(year: String(season), date: formatDate(starts))) }
                if let reset { Text(.seasonResetNote(date: formatDate(reset))) }
                if empty { Text(.seasonNoPoints) }
            }
            .foregroundStyle(.quiet)
        }
    }

    /// The season to see and the league to see it in, when there is a choice.
    @ViewBuilder private func filters(_ data: SeasonData) -> some View {
        let leagues = store.leagues ?? []
        if data.seasons.count > 1 || !leagues.isEmpty {
            Section {
                if data.seasons.count > 1 {
                    Picker(selection: Binding(get: { season }, set: { chosen = $0 })) {
                        ForEach(data.seasons, id: \.self) { Text(String($0)).tag($0) }
                    } label: { Text(.shellNavSeason) }
                }
                if !leagues.isEmpty {
                    Picker(selection: Binding(get: { league?.id.uuidString ?? "" }, set: { scopeID = $0 })) {
                        Text(.leaguesScopeAll).tag("")
                        ForEach(leagues) { Text($0.name).tag($0.id.uuidString) }
                    } label: { Text(.leaguesScopeLabel) }
                }
            }
        }
    }

    /// "12 rounds won · 3 tournaments · 1 title"; nothing for someone who has not played.
    private func detail(_ row: SeasonRow) -> String? {
        guard row.tournamentsPlayed > 0 else { return nil }
        var parts = [String(localized: .seasonRoundsWon(count: row.roundsWon)), String(localized: .seasonTournaments(count: row.tournamentsPlayed))]
        if row.tournamentsWon > 0 { parts.append(String(localized: .seasonTitles(count: row.tournamentsWon))) }
        return parts.joined(separator: " · ")
    }
}

/// My place in the ranking, large.
private struct MyRank: View {
    let me: Ranked
    let preSeason: Bool
    let count: Int

    var body: some View {
        AdaptiveStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text(.seasonMyRank).font(.subheadline).foregroundStyle(.quiet)
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(verbatim: preSeason ? "–" : rankOrdinal(me.rank)).font(.largeTitle.bold())
                    if me.tied && !preSeason { Text(.seasonTied).font(.subheadline).foregroundStyle(.quiet) }
                }
                Text(.seasonOutOf(count: count)).font(.subheadline).foregroundStyle(.quiet)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            VStack(alignment: .trailing, spacing: 4) {
                Text(me.row.points, format: .number).font(.largeTitle.bold()).monospacedDigit()
                Text(.seasonPoints).font(.subheadline).foregroundStyle(.quiet)
            }
        }
        .rowPadding()
        .accessibilityElement(children: .combine)
    }
}
