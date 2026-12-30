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
    @State private var openMonths: Set<Date> = []
    @State private var error: String?
    @State private var offlineSince: Date?
    @Namespace private var zoom
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        TimelineView(.periodic(from: .now, by: 30)) { context in
            CourtList {
                OfflineNote(since: offlineSince)
                if let error { ErrorRow(message: error, retry: load) }
                if let list {
                    content(list, now: context.date)
                } else if error == nil {
                    ForEach(0..<4, id: \.self) { _ in
                        RoundedRectangle.card.fill(.white.opacity(0.1)).frame(height: 110).skeleton().onCourtRow()
                    }
                }
            }
            .animation(.arrive, value: list == nil)
        }
        .environment(\.longPage, true)
        .pageTitle(.tournamentsTitle, large: true)
        .navigationDestination(for: Past.self) { _ in if let list { PastTournamentsView(list: list, zoom: zoom) } }
        .opensTournaments(userID: userID, zoom: zoom)
        .navigationDestination(item: $opened) { TournamentView(opened: OpenedTournament(tournament: $0, mood: list?.mood(of: $0)), userID: userID) }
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
        cards(.tournamentsToDo, toPick.map(\.tournament), list, now: now, toPick: toPick.map(\.round))
        let joinable = list.tournaments.filter { $0.status == .registration && $0.hasDraw && list.mine[$0.id] == nil }
        cards(.tournamentsJoinOpen, joinable, list, now: now)
        let shown = Set(toPick.map(\.tournament.id) + joinable.map(\.id))
        let others = list.tournaments.filter { !shown.contains($0.id) && $0.status != .finished }
        cards(.commonStatusLive, others.filter { $0.status == .live }, list, now: now)

        // This month and the next one as cards. The later ones are rows, which open into their cards.
        let months = groupByMonth(others.filter { $0.status != .live })
        let nextMonth = Calendar.current.date(byAdding: .month, value: 1, to: now) ?? now
        ForEach(months.filter { $0.start <= nextMonth }, id: \.start) { month in
            Section { monthCards(month, list, now: now) } header: { CourtHeader(month.title) }
        }
        ForEach(folded(months.filter { $0.start > nextMonth }), id: \.first?.start) { group in
            if let month = group.first, openMonths.contains(month.start) {
                Section { monthCards(month, list, now: now) } header: { fold(month).font(.title3.bold()).padding(.bottom, -Space.row) }
            } else {
                Section { ForEach(group, id: \.start) { fold($0) } }
            }
        }
        if list.tournaments.contains(where: { $0.status == .finished }) {
            Section { NavigationLink(value: Past.all) { Text(.tournamentsPast).chevron() } }
        }
    }

    private func monthCards(_ month: Month, _ list: TournamentList, now: Date) -> some View {
        ForEach(month.list) { card($0, list, now: now).onCourtRow() }
    }

    /// The name of a later month, which opens and closes it.
    private func fold(_ month: Month) -> some View {
        DisclosureGroup(isExpanded: Binding { openMonths.contains(month.start) } set: { open in
            if open { openMonths.insert(month.start) } else { openMonths.remove(month.start) }
        }) {} label: {
            LabeledContent { Text(month.list.count, format: .number).foregroundStyle(.quiet) } label: { Text(month.title) }
        }
    }

    /// An open month alone, the closed ones between two of them together: they share a card.
    private func folded(_ months: [Month]) -> [[Month]] {
        months.reduce(into: []) { groups, month in
            if !openMonths.contains(month.start), let last = groups.last?.last, !openMonths.contains(last.start) {
                groups[groups.count - 1].append(month)
            } else {
                groups.append([month])
            }
        }
    }

    @ViewBuilder private func cards(
        _ title: LocalizedStringResource, _ tournaments: [Tournament], _ list: TournamentList, now: Date, toPick: [Round] = []
    ) -> some View {
        if !tournaments.isEmpty {
            Section {
                ForEach(tournaments) { tournament in
                    let next = !toPick.isEmpty && tournament.id == tournaments.first?.id
                    card(tournament, list, now: now, toPick: toPick.first { $0.tournamentID == tournament.id }, hero: next)
                        .onCourtRow()
                }
            } header: {
                CourtHeader(title)
            }
        }
    }

    private func card(_ tournament: Tournament, _ list: TournamentList, now: Date, toPick: Round? = nil, hero: Bool = false) -> some View {
        CardLink(opened: OpenedTournament(tournament: tournament, card: hero ? .hero : .regular, mood: list.mood(of: tournament)), zoom: zoom) {
            TournamentCard(tournament: tournament, list: list, now: now, toPick: toPick, hero: hero)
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
    let zoom: Namespace.ID

    var body: some View {
        let finished = list.tournaments.filter { $0.status == .finished }
        let seasons = Dictionary(grouping: finished) { $0.startsAt.map { Calendar.current.component(.year, from: $0) } ?? 0 }
        CourtList {
            ForEach(seasons.keys.sorted(by: >), id: \.self) { year in
                Section {
                    ForEach(seasons[year]!) { tournament in
                        CardLink(opened: OpenedTournament(tournament: tournament, card: .regular, mood: list.mood(of: tournament)), zoom: zoom) {
                            TournamentCard(tournament: tournament, list: list, now: .now)
                        }
                        .onCourtRow()
                    }
                } header: {
                    CourtHeader(year == 0 ? String(localized: .commonDateTbd) : String(year))
                }
            }
        }
        .environment(\.longPage, true)
        .pageTitle(.tournamentsPast)
    }
}

private typealias Month = (start: Date, title: String, list: [Tournament])

/// Tournaments by month of start, soonest first; no start date goes last.
private func groupByMonth(_ rows: [Tournament]) -> [Month] {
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
