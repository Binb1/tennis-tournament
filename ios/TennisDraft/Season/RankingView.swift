import SwiftUI

/// Every player's points of the year, my rank first: the other tab of the season.
struct RankingView: View {
    let store: SeasonStore
    let season: Int
    /// The league the ranking is cut to, as on the website; empty is everyone. The leaderboards use the same.
    @AppStorage("league-scope") private var scopeID = ""
    @State private var query = ""
    @Environment(BlockedPlayers.self) private var blocked
    @Environment(\.pageScroll) private var page

    private var league: League? { store.leagues?.first { $0.id.uuidString == scopeID } }

    var body: some View {
        OfflineNote(since: store.seasonOffline)
        if let error = store.seasonError { ErrorRow(message: error) { await store.loadSeason(refresh: true) } }
        if let data = store.season { content(data) } else if store.seasonError == nil { LoadingView() }
    }

    @ViewBuilder private func content(_ data: SeasonData) -> some View {
        let ranked = data.ranking(of: season, among: league?.memberIDs)
        let preSeason = data.isPreSeason(season)
        if let leagues = store.leagues, !leagues.isEmpty {
            ChipMenu(.leaguesScopeLabel, selection: Binding { league?.id.uuidString ?? "" } set: { scopeID = $0 },
                     options: [("", String(localized: .leaguesScopeAll))] + leagues.map { ($0.id.uuidString, $0.name) })
                .frame(maxWidth: .infinity).onCourtRow()
        }
        figures(data, ranked: ranked, preSeason: preSeason)
        notes(data, empty: ranked.isEmpty)
        Section {
            GlassEffectContainer {
                AdaptiveStack(spacing: Space.item) {
                    NavigationLink(value: SeasonPage.points) { Text(.pointsTitle) }
                    NavigationLink(value: SeasonPage.rules) { Text(.pointsRules) }
                }
                .buttonStyle(.secondary)
            }
            .onCourtRow()
        }
        let shown = query.isEmpty ? ranked : ranked.filter { blocked.name(of: $0.id, $0.row.name).localizedStandardContains(query.trimmingCharacters(in: .whitespaces)) }
        if !ranked.isEmpty { Section { SearchRow(prompt: .seasonSearch, query: $query) } }
        if !ranked.isEmpty && shown.isEmpty { Section { Text(.seasonNoneFound) } }
        Section {
            ForEach(shown) { entry in
                // Before the first tournament everyone is at 0: no ranks and no points yet.
                StandingRow(
                    rank: preSeason ? nil : String(entry.rank), digits: String(ranked.last?.rank ?? 1).count, id: entry.id, name: entry.row.name, detail: detail(entry.row),
                    points: preSeason ? nil : entry.row.points, mine: entry.id == store.userID, deleted: entry.row.deletedAt != nil, place: String(localized: .seasonTitle(year: String(season)))
                )
                .myRow(entry.id == store.userID)
            }
        }
    }

    // MARK: The top of the page

    /// My rank and my points; before the season, the time left until it starts.
    @ViewBuilder private func figures(_ data: SeasonData, ranked: [Ranked], preSeason: Bool) -> some View {
        if !preSeason, let me = ranked.first(where: { $0.id == store.userID }) {
            // Tapping it scrolls to my row.
            Button { query = ""; page?.show(me.id) } label: { MyFigures(me: me, count: ranked.count) }
                .buttonStyle(.pressable).onCourtRow()
        } else if let starts = opening(data, preSeason: preSeason) {
            VStack(spacing: 0) {
                TimelineView(.periodic(from: .now, by: 30)) { context in
                    let left = formatLeft(starts.timeIntervalSince(context.date))
                    Text(left).font(.display(80)).textCase(.uppercase).rolling(left, down: true).lineLimit(1).minimumScaleFactor(0.5)
                }
                Text(.seasonStartsOn(year: String(season), date: formatDate(starts)))
                    .font(.subheadline).foregroundStyle(.quiet).multilineTextAlignment(.center)
            }
            .frame(maxWidth: .infinity)
            .accessibilityElement(children: .combine)
            .onCourtRow()
        }
    }

    /// When the season to come starts.
    private func opening(_ data: SeasonData, preSeason: Bool) -> Date? {
        guard preSeason, let latest = data.latest, latest.season == season, latest.opensAt > .now else { return nil }
        return latest.opensAt
    }

    /// Small notes, not cards of their own.
    @ViewBuilder private func notes(_ data: SeasonData, empty: Bool) -> some View {
        let reset = data.resetAt.flatMap { Calendar.current.component(.year, from: $0) == season ? $0 : nil }
        if reset != nil || empty {
            VStack(alignment: .leading, spacing: 4) {
                if let reset { Text(.seasonResetNote(date: formatDate(reset))) }
                if empty { Text(.seasonNoPoints) }
            }
            .courtNote()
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

/// My place in a ranking and my points, side by side: the top of the season and of a league.
struct MyFigures: View {
    let me: Ranked
    /// The players in the ranking.
    let count: Int

    var body: some View {
        AdaptiveStack(alignment: .top, spacing: Space.card) {
            BigFigure(value: me.rank, label: String(localized: .seasonOutOf(count: count)) + (me.tied ? " · \(String(localized: .seasonTied))" : ""), format: rankOrdinal)
            BigFigure(value: me.row.points, label: String(localized: .seasonPoints))
        }
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
    }
}
