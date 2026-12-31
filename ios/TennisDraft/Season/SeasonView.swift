import SwiftUI

/// How the season works: pages opened from the Season tab and from Settings, and from one another.
enum SeasonPage: Hashable { case points, rules }

extension View {
    func seasonPages() -> some View {
        navigationDestination(for: SeasonPage.self) { page in
            switch page {
            case .points: PointsView().trackScreen("points")
            case .rules: RulesView().trackScreen("rules")
            }
        }
    }
}

/// The Season tab (src/pages/Season.tsx): every player's points of the year, my rank first.
struct SeasonView: View {
    @Environment(BlockedPlayers.self) private var blocked
    let store: SeasonStore
    /// The league the ranking is cut to, as on the website; empty is everyone. The leaderboards use the same.
    @AppStorage("league-scope") private var scopeID = ""
    @State private var chosen: Int?
    @State private var query = ""
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        ScrollViewReader { proxy in
            CourtPage {
                if let data = store.season {
                    header(data, proxy: proxy)
                } else {
                    PageHeader(title: String(localized: .shellNavSeason))
                }
            } tabs: {
                if let data = store.season {
                    HStack(spacing: 0) {
                        TextTabs(
                            tabs: data.seasons.map { ($0, LocalizedStringResource(stringLiteral: String($0))) },
                            selection: Binding(get: { season }, set: { chosen = $0 })
                        )
                        if !typeSize.isAccessibilitySize { leagueMenu.frame(maxWidth: 230, alignment: .trailing).layoutPriority(1) }
                    }
                }
            } content: {
                if let data = store.season {
                    content(data)
                } else {
                    if let error = store.seasonError { ErrorRow(message: error) { await store.loadSeason(refresh: true) } } else { LoadingView() }
                }
            }
            .animation(.arrive, value: store.season == nil)
        }
        .barTitle(String(localized: store.season == nil ? .shellNavSeason : .seasonTitle(year: String(season))))
        .refreshable { await store.refresh() }
        .task { await store.loadSeason() }
        .task { await store.loadLeagues() }
        .seasonPages()
    }

    private var season: Int { chosen ?? store.season?.current ?? 0 }
    private var league: League? { store.leagues?.first { $0.id.uuidString == scopeID } }

    @ViewBuilder private func content(_ data: SeasonData) -> some View {
        let ranked = data.ranking(of: season, among: league?.memberIDs)
        let preSeason = data.isPreSeason(season)
        OfflineNote(since: store.seasonOffline)
        if let error = store.seasonError { ErrorRow(message: error) { await store.loadSeason(refresh: true) } }
        notes(data, empty: ranked.isEmpty)
        if typeSize.isAccessibilitySize { leagueMenu.onCourtRow() } // no room beside the years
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
                    points: preSeason ? nil : entry.row.points, mine: entry.id == store.userID, place: String(localized: .seasonTitle(year: String(season)))
                )
                .myRow(entry.id == store.userID)
            }
        }
    }

    // MARK: The top of the page

    /// My rank and my points; before the season, the time left until it starts.
    private func header(_ data: SeasonData, proxy: ScrollViewProxy) -> some View {
        let ranked = data.ranking(of: season, among: league?.memberIDs)
        let preSeason = data.isPreSeason(season)
        let me = preSeason ? nil : ranked.first { $0.id == store.userID }
        let starts = opening(data, preSeason: preSeason)
        return PageHeader(title: me == nil && starts == nil ? String(localized: .seasonTitle(year: String(season))) : nil) {
            if let me {
                // Tapping it scrolls to my row.
                Button { query = ""; withAnimation(.move) { proxy.scrollTo(me.id, anchor: .center) } } label: { MyFigures(me: me, count: ranked.count) }
                    .buttonStyle(.pressable)
            } else if let starts {
                VStack(spacing: 0) {
                    TimelineView(.periodic(from: .now, by: 30)) { context in
                        let left = formatLeft(starts.timeIntervalSince(context.date))
                        Text(left).font(.display(80)).textCase(.uppercase).rolling(left, down: true).lineLimit(1).minimumScaleFactor(0.5)
                    }
                    Text(.seasonStartsOn(year: String(season), date: formatDate(starts)))
                        .font(.subheadline).foregroundStyle(.quiet).multilineTextAlignment(.center)
                }
                .accessibilityElement(children: .combine)
            }
        }
    }

    /// When the season to come starts.
    private func opening(_ data: SeasonData, preSeason: Bool) -> Date? {
        guard preSeason, let latest = data.latest, latest.season == season, latest.opensAt > .now else { return nil }
        return latest.opensAt
    }

    /// The league the ranking is cut to, when there is a choice.
    @ViewBuilder private var leagueMenu: some View {
        if let leagues = store.leagues, !leagues.isEmpty {
            Menu {
                Picker(selection: Binding(get: { league?.id.uuidString ?? "" }, set: { scopeID = $0 })) {
                    Text(.leaguesScopeAll).tag("")
                    ForEach(leagues) { Text($0.name).tag($0.id.uuidString) }
                } label: { Text(.leaguesScopeLabel) }
                .pickerStyle(.inline)
            } label: {
                HStack(spacing: 7) {
                    Text(league?.name ?? String(localized: .leaguesScopeAll))
                    Image(systemName: "chevron.down").font(.caption.weight(.semibold))
                }
                .chip()
                .contentShape(.rect.inset(by: -7))
            }
            .buttonStyle(.pressable)
        }
    }

    /// Small notes under the title, not cards of their own.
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

/// My place in a ranking and my points, side by side: the top of the season, of a league and of the profile.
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
