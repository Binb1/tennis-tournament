import SwiftUI

/// The Tournaments tab: the picks to make, what is being played, then the season to come. Past tournaments are one tap away.
struct TournamentsView: View {
    /// The way to the past tournaments. (A link that holds its view would close the tournament opened from there.)
    private enum Past { case all }

    let userID: UUID
    /// The tournament of a link of the website, to open once the list is there.
    @Binding var linked: UUID?
    @State private var opened: Tournament?
    @State private var list: TournamentList?
    @State private var error: String?
    @State private var offlineSince: Date?
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        TimelineView(.periodic(from: .now, by: 30)) { context in
            CourtList {
                OfflineNote(since: offlineSince)
                if let error { ErrorRow(message: error, retry: load) }
                if let list {
                    content(list, now: context.date)
                } else if error == nil {
                    LoadingView()
                }
            }
        }
        .navigationTitle(.tournamentsTitle)
        .navigationDestination(for: Past.self) { _ in if let list { PastTournamentsView(list: list) } }
        .navigationDestination(item: $opened) { TournamentView(tournament: $0, userID: userID) }
        .refreshable { await load() }
        // On opening, and on coming back to the app: a round may have locked and the next one opened.
        .task(id: scenePhase) { if scenePhase == .active { await load() } }
        .onChange(of: linked) { openLinked() }
    }

    private func openLinked() {
        guard let linked, let tournament = list?.tournaments.first(where: { $0.id == linked }) else { return }
        opened = tournament
        self.linked = nil
    }

    @ViewBuilder private func content(_ list: TournamentList, now: Date) -> some View {
        if list.tournaments.isEmpty { Section { Text(.tournamentsEmpty) } }
        let toPick = roundsToPick(list, now: now)
        toDo(toPick, now: now)
        let live = list.tournaments.filter { $0.status == .live }
        section(.commonStatusLive, live, list, now: now)
        let joinable = list.tournaments.filter { $0.status == .registration && $0.hasDraw && list.mine[$0.id] == nil }
        section(.tournamentsJoinOpen, joinable, list, now: now)

        // This month and the next one in full, the later ones folded.
        let coming = list.tournaments.filter { tournament in
            tournament.status != .live && tournament.status != .finished && !joinable.contains(tournament)
                && !toPick.contains { $0.tournament == tournament }
        }
        let months = groupByMonth(coming)
        let nextMonth = Calendar.current.date(byAdding: .month, value: 1, to: now) ?? now
        ForEach(months.filter { $0.start <= nextMonth }, id: \.start) { month in
            Section {
                ForEach(month.list) { TournamentRow(tournament: $0, list: list, now: now) }
            } header: {
                CourtHeader(month.title)
            }
        }
        Section {
            ForEach(months.filter { $0.start > nextMonth }, id: \.start) { month in
                DisclosureGroup {
                    ForEach(month.list) { TournamentRow(tournament: $0, list: list, now: now) }
                } label: {
                    LabeledContent { Text(month.list.count, format: .number).foregroundStyle(.quiet) } label: { Text(month.title).font(.headline) }
                }
            }
        }
        if list.tournaments.contains(where: { $0.status == .finished }) {
            Section { NavigationLink(.tournamentsPast, value: Past.all) }
        }
    }

    /// Rounds I still have to pick for, soonest lock first. Before the draw is out there is nobody to pick yet.
    private func roundsToPick(_ list: TournamentList, now: Date) -> [(tournament: Tournament, round: Round)] {
        list.tournaments.compactMap { tournament -> (tournament: Tournament, round: Round)? in
            guard list.picksKnown, tournament.hasDraw, let me = list.mine[tournament.id], me.alive,
                  let round = tournament.canPick(list.openRound[tournament.id]), round.locksAt > now,
                  list.lastPicks[me.entryID]?.picked.contains(round.id) != true else { return nil }
            return (tournament, round)
        }
        .sorted { $0.round.locksAt < $1.round.locksAt }
    }

    @ViewBuilder private func toDo(_ rounds: [(tournament: Tournament, round: Round)], now: Date) -> some View {
        if !rounds.isEmpty {
            Section {
                ForEach(rounds, id: \.tournament.id) { tournament, round in
                    NavigationLink(value: tournament) {
                        RowLabel(
                            title: String(localized: .tournamentsPickPlayer(round: roundName(round.name))),
                            subtitle: tournament.title, value: formatLeft(round.locksAt.timeIntervalSince(now))
                        )
                    }
                }
            } header: {
                CourtHeader(.tournamentsToDo)
            }
        }
    }

    @ViewBuilder private func section(
        _ title: LocalizedStringResource, _ rows: [Tournament], _ list: TournamentList, now: Date
    ) -> some View {
        if !rows.isEmpty {
            Section {
                ForEach(rows) { TournamentRow(tournament: $0, list: list, now: now) }
            } header: {
                CourtHeader(title)
            }
        }
    }

    private func load() async {
        do {
            let (loaded, since) = try await Offline.read { try await TournamentList.load(userID: userID) }
            list = loaded
            offlineSince = since
            error = nil
            openLinked()
            linked = nil
        } catch {
            if !wasCancelled(error) { self.error = errorText(error) }
        }
    }
}

/// Finished tournaments, latest first, one section per season.
private struct PastTournamentsView: View {
    let list: TournamentList

    var body: some View {
        let finished = list.tournaments.filter { $0.status == .finished }
        let seasons = Dictionary(grouping: finished) { $0.startsAt.map { Calendar.current.component(.year, from: $0) } ?? 0 }
        CourtList {
            ForEach(seasons.keys.sorted(by: >), id: \.self) { year in
                Section {
                    ForEach(seasons[year]!) { TournamentRow(tournament: $0, list: list, now: .now) }
                } header: {
                    CourtHeader(year == 0 ? String(localized: .commonDateTbd) : String(year))
                }
            }
        }
        .navigationTitle(.tournamentsPast)
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// Tournaments by month of start, soonest first; no start date goes last.
private func groupByMonth(_ rows: [Tournament]) -> [(start: Date, title: String, list: [Tournament])] {
    let groups = Dictionary(grouping: rows) {
        $0.startsAt.flatMap { Calendar.current.dateInterval(of: .month, for: $0)?.start } ?? .distantFuture
    }
    return groups.keys.sorted().map { start in
        let title = start == .distantFuture
            ? String(localized: .commonDateTbd) : start.formatted(.dateTime.month(.wide).year()).firstCapitalized
        return (start, title, groups[start]!.sorted { ($0.startsAt ?? .distantFuture) < ($1.startsAt ?? .distantFuture) })
    }
}

extension String {
    /// "mayo de 2026" becomes "Mayo de 2026": only the first letter.
    var firstCapitalized: String { prefix(1).uppercased() + dropFirst() }
}
