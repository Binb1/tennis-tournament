import SwiftUI

/// The Tournaments tab: what there is to do, the first thing big, else what comes next; what is on this week; my season; then the
/// months: this one, and the later ones closed. Past tournaments are one tap away.
struct TournamentsView: View {
    /// The way to the past tournaments. (A link that holds its view would close the tournament opened from there.)
    private enum Past { case all }

    let userID: UUID
    /// The tournament of a link of the website, to open once the list is there.
    @Binding var linked: UUID?
    @State private var opened: Tournament?
    /// Goes up with each link: its page starts afresh on My picks, even when it was already open.
    @State private var links = 0
    @State private var list: TournamentList?
    @State private var openMonths: Set<Date> = []
    @State private var error: String?
    @State private var offlineSince: Date?
    @Namespace private var zoom
    @Environment(SeasonStore.self) private var seasons
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        TimelineView(.periodic(from: .now, by: 30)) { context in
            CourtList {
                OfflineNote(since: offlineSince)
                if let error { ErrorRow(message: error, retry: load) }
                if let list {
                    content(list, now: context.date)
                } else if error == nil {
                    LoadingView(cards: [2, 1, 1, 1])
                }
            }
        }
        .pageTitle(.tournamentsTitle, large: true)
        .navigationDestination(for: Past.self) { _ in if let list { PastTournamentsView(list: list, zoom: zoom) } }
        .opensTournaments(userID: userID, zoom: zoom)
        .navigationDestination(item: $opened) { TournamentView(opened: OpenedTournament(tournament: $0, mood: list?.mood(of: $0)), userID: userID).id(links) }
        .refreshable {
            await load()
            Task { await seasons.loadSeason(refresh: true) }
        }
        // It is long: once the page is there.
        .task(id: list == nil) { if list != nil { await seasons.loadSeason() } }
        // On opening, and on coming back to the app: a round may have locked and the next one opened.
        .task(id: scenePhase) { if scenePhase == .active { await load() } }
        .onChange(of: linked) { openLinked() }
    }

    private func openLinked() {
        guard let linked, let tournament = list?.tournaments.first(where: { $0.id == linked }) else { return }
        opened = tournament
        links += 1
        self.linked = nil
    }

    @ViewBuilder private func content(_ list: TournamentList, now: Date) -> some View {
        if list.tournaments.isEmpty { Section { Text(.tournamentsEmpty) } }
        // First what there is to do, the most urgent one big; else what comes next.
        let toPick = roundsToPick(list, now: now)
        let joinable = byStart(list.tournaments.filter { $0.status == .registration && $0.hasDraw && list.mine[$0.id] == nil && !list.isLive($0) })
        let next = toPick.isEmpty && joinable.isEmpty ? list.next(after: now).first : nil
        if !toPick.isEmpty || !joinable.isEmpty {
            Section {
                ForEach(toPick, id: \.round.id) { TournamentLink(tournament: $0.tournament, list: list, now: now, toPick: $0.round, hero: $0.round.id == toPick[0].round.id, zoom: zoom) }
                ForEach(joinable) { TournamentLink(tournament: $0, list: list, now: now, hero: toPick.isEmpty && $0.id == joinable[0].id, zoom: zoom) }
            } header: { CourtHeader(.tournamentsToDo) }
        } else if let next {
            Section { TournamentLink(tournament: next, list: list, now: now, hero: true, zoom: zoom) } header: { CourtHeader(.liveNext) }
        }

        // Then what is on now, and what starts within seven days.
        let big = Set(toPick.map(\.tournament.id) + joinable.map(\.id) + [next?.id].compactMap { $0 })
        let others = byStart(list.tournaments.filter { !big.contains($0.id) && $0.status != .finished })
        let inAWeek = Calendar.current.date(byAdding: .day, value: 8, to: Calendar.current.startOfDay(for: now)) ?? now
        let week = others.filter(list.isLive) + others.filter { !list.isLive($0) && $0.startsAt.map { $0 < inAWeek } == true }
        if !week.isEmpty {
            Section { cards(week, list, now: now) } header: { CourtHeader(.tournamentsThisWeek) }
        }

        SeasonCard(list: list, now: now)

        // This month as cards. The later ones are rows, which open into their cards.
        let months = groupByMonth(others.filter { other in !week.contains { $0.id == other.id } })
        ForEach(months.filter { $0.start <= now }, id: \.start) { month in
            Section { cards(month.list, list, now: now) } header: { CourtHeader(month.title) }
        }
        let later = months.filter { $0.start > now }
        if !later.isEmpty {
            // One row of the page: a month that opens moves the others, and never remakes them.
            Section { VStack(spacing: Space.header) { ForEach(later, id: \.start) { row($0, list, now: now) } }.onCourtRow() }
        }
        if list.tournaments.contains(where: { $0.status == .finished }) {
            Section { NavigationLink(value: Past.all) { Text(.tournamentsPast).chevron() } }
        }
    }

    private func cards(_ tournaments: [Tournament], _ list: TournamentList, now: Date) -> some View {
        ForEach(tournaments) { TournamentLink(tournament: $0, list: list, now: now, zoom: zoom) }
    }

    private func byStart(_ tournaments: [Tournament]) -> [Tournament] {
        tournaments.sorted { ($0.startsAt ?? .distantFuture) < ($1.startsAt ?? .distantFuture) }
    }

    /// A later month, which opens into its cards.
    private func row(_ month: Month, _ list: TournamentList, now: Date) -> some View {
        MonthRow(title: month.title, tournaments: month.list, joined: month.list.count { list.mine[$0.id] != nil }, open: Binding { openMonths.contains(month.start) } set: { open in
            if open { openMonths.insert(month.start) } else { openMonths.remove(month.start) }
        }) { cards(month.list, list, now: now) }
    }

    /// Rounds I still have to pick for, soonest lock first. Before the draw is out there is nobody to pick yet.
    private func roundsToPick(_ list: TournamentList, now: Date) -> [(tournament: Tournament, round: Round)] {
        list.tournaments.compactMap { tournament in
            list.roundToPick(in: tournament, now: now).map { (tournament, $0) }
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
                    ForEach(seasons[year]!) { TournamentLink(tournament: $0, list: list, now: .now, zoom: zoom) }
                } header: {
                    CourtHeader(year == 0 ? String(localized: .commonDateTbd) : String(year))
                }
            }
        }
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
