import SwiftUI

/// Results: my place in the season, my year point by point, what I played, then what comes next.
struct ResultsView: View {
    /// The tournaments of the year, in order.
    let stops: [Stop]
    let list: TournamentList
    let ranked: [Ranked]
    let userID: UUID
    let now: Date
    /// Shows a stop on the globe.
    let choose: (UUID, String) -> Void
    @State private var best = false
    @State private var all = false
    @Environment(\.openTab) private var openTab
    @Environment(BlockedPlayers.self) private var blocked
    /// How many lines a list shows before "Show all".
    private static let short = 4

    var body: some View {
        place(stops.filter { $0.entry != nil })
        YearLine(stops: stops, now: now) { choose($0, "year") }
        results(stops.filter { $0.entry != nil && $0.isOver })
        ahead(stops.filter { $0.tournament.status == .registration })
    }

    // MARK: My place

    /// With number 1, the one to catch and the one after me. Before my first match: how far it is.
    @ViewBuilder private func place(_ mine: [Stop]) -> some View {
        if let at = ranked.firstIndex(where: { $0.id == userID }), ranked[at].row.tournamentsPlayed > 0 {
            let me = ranked[at], next = ranked[..<at].last { $0.row.points > me.row.points }
            Section {
                MyFigures(me: me, count: ranked.count)
                if let next {
                    if ranked[0].id != next.id { row(ranked[0], detail: String(localized: .tourPointsToCatch(count: ranked[0].row.points - me.row.points))) }
                    row(next, detail: String(localized: .tourPointsToCatch(count: next.row.points - me.row.points)))
                } else {
                    let ahead = ranked.first { $0.id != userID }.map { me.row.points - $0.row.points } ?? 0
                    RowLabel(title: String(localized: .tourLeader), subtitle: ahead > 0 ? String(localized: .tourPointsAhead(count: ahead)) : nil)
                }
                if ranked.indices.contains(at + 1) { row(ranked[at + 1]) }
                PointsDetail(row: me.row)
            }
        } else {
            let when = mine.first { $0.tournament.status == .registration }?.tournament.startsAt.flatMap { whenWords($0, now: now) }
            Section {
                if let when {
                    VStack(alignment: .leading, spacing: 0) {
                        AdaptiveStack(spacing: Space.item) {
                            Text(.tourFirstMatch).frame(maxWidth: .infinity, alignment: .leading)
                            if !ranked.isEmpty { Text(.tournamentEntries(count: ranked.count)) }
                        }
                        .font(.subheadline).foregroundStyle(.quiet)
                        Text(when).font(.display(40, relativeTo: .title)).textCase(.uppercase)
                    }
                    .accessibilityElement(children: .combine)
                }
                Text(mine.isEmpty ? .tourNoneJoined : .tourJoined(count: mine.count)).font(.subheadline)
            }
        }
    }

    private func row(_ entry: Ranked, detail: String? = nil) -> some View {
        StandingRow(
            rank: String(entry.rank), digits: String(ranked.last?.rank ?? 1).count, id: entry.id, name: entry.row.name, detail: detail,
            points: entry.row.points, mine: false, deleted: entry.row.deletedAt != nil, place: String(localized: .seasonTitle(year: String(entry.row.season)))
        )
    }

    // MARK: The lists

    /// What I played, the latest first.
    @ViewBuilder private func results(_ stops: [Stop]) -> some View {
        let latest = Array(stops.reversed())
        let sorted = best ? latest.sorted { ($0.run?.points ?? 0) > ($1.run?.points ?? 0) } : latest
        Section {
            if stops.isEmpty { Text(.tourNoResults) }
            ForEach(all ? sorted : Array(sorted.prefix(Self.short))) { stop in
                NavigationLink(value: OpenedTournament(tournament: stop.tournament, mood: list.mood(of: stop.tournament))) {
                    HStack(spacing: Space.item) {
                        StadiumPicture(tournament: stop.tournament, size: CGSize(width: 62, height: 52))
                        line(stop) { Text(StopCard.state(of: stop)).lineLimit(2).minimumScaleFactor(0.8) }
                        Text("\(Text(stop.run?.points ?? 0, format: .number).font(.headline).foregroundStyle(.white)) \(Text(.seasonPts))")
                            .font(.subheadline).monospacedDigit().foregroundStyle(.quiet).layoutPriority(1)
                    }
                    .accessibilityElement(children: .combine)
                }
            }
            if stops.count > Self.short {
                Button { withAnimation(.move) { all.toggle() } } label: { Text(all ? .tourShowLess : .tourShowAll(count: stops.count)).font(.headline) }
            }
        } header: {
            AsideHeader(title: String(localized: .tourResults)) {
                if stops.count > 1 { ChipMenu(.tourOrder, selection: $best, options: [(false, String(localized: .tourLatest)), (true, String(localized: .tourBest))]) }
            }
        }
    }

    /// What comes next, mine or not. The place shows it on the globe; I join on its page.
    @ViewBuilder private func ahead(_ stops: [Stop]) -> some View {
        if !stops.isEmpty {
            Section {
                ForEach(stops.prefix(Self.short)) { stop in
                    HStack(spacing: Space.item) {
                        Button { choose(stop.id, "next") } label: {
                            line(stop) { Text(stop.tournament.startsAt.flatMap { whenWords($0, now: now) } ?? formatDate(stop.tournament.startsAt)) }
                        }
                        if stop.entry != nil {
                            Text(.tournamentsStateJoined).font(.subheadline).foregroundStyle(.quiet)
                        } else if list.canJoin(stop.tournament) {
                            JoinChip(tournament: stop.tournament)
                        }
                    }
                }
                Button { openTab(.tournaments) } label: { Text(.tourWholeCalendar).font(.headline).chevron() }
            } header: { CourtHeader(.tourAhead) }
        }
    }

    /// A place, its category and a few words.
    private func line(_ stop: Stop, @ViewBuilder words: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(stop.place).font(.display(22, relativeTo: .headline)).textCase(.uppercase).lineLimit(1).minimumScaleFactor(0.7)
            AdaptiveStack(spacing: 8) {
                CategoryChip(tournament: stop.tournament)
                words().font(.subheadline).foregroundStyle(.quiet)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
