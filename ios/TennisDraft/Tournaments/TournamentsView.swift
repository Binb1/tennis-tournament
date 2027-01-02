import SwiftUI

/// The Tournaments tab: this week, what there is to do first and big; then the months, closed. Past tournaments are one tap away.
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
    @Environment(\.scenePhase) private var scenePhase
    @Environment(Opening.self) private var opening

    var body: some View {
        TimelineView(.periodic(from: .now, by: 30)) { context in
            CourtList {
                OfflineNote(since: offlineSince)
                if let error { ErrorRow(message: error, retry: load) }
                if let list {
                    content(list, now: context.date)
                } else if error == nil {
                    LoadingView(cards: [4, 1, 1, 1])
                }
            }
        }
        .pageTitle(.tournamentsTitle, large: true)
        .navigationDestination(for: Past.self) { _ in if let list { PastTournamentsView(list: list, zoom: zoom) } }
        .opensTournaments(userID: userID, zoom: zoom)
        .navigationDestination(item: $opened) { TournamentView(opened: OpenedTournament(tournament: $0, mood: list?.mood(of: $0)), userID: userID).id(links) }
        .refreshable { await load() }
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
        // First the rounds to pick for, then what is on now, and what starts within seven days; else what comes next. The first one is big,
        // unless it is being played and nothing is left to do in it.
        let toPick = tournamentsToPick(list, now: now)
        let others = byStart(list.tournaments.filter { other in other.status != .finished && !toPick.contains { $0.id == other.id } })
        let inAWeek = Calendar.current.date(byAdding: .day, value: 8, to: Calendar.current.startOfDay(for: now)) ?? now
        let week = toPick + others.filter(list.isLive) + others.filter { !list.isLive($0) && $0.startsAt.map { $0 < inAWeek } == true }
        let top = week.isEmpty ? Array(list.next(after: now).prefix(1)) : week
        if !top.isEmpty {
            Section {
                ForEach(top) {
                    let round = list.roundToPick(in: $0, now: now), big = $0.id == top[0].id && (round != nil || !list.isLive($0))
                    TournamentLink(tournament: $0, list: list, now: now, toPick: round, size: big ? .first : .regular, zoom: zoom)
                }
            } header: { CourtHeader(week.isEmpty ? .liveNext : .tournamentsThisWeek) }
        }

        // Then the months, closed. One row of the page: a month that opens moves the others, and never remakes them.
        let months = groupByMonth(others.filter { other in !top.contains { $0.id == other.id } })
        if !months.isEmpty {
            Section { VStack(spacing: Space.header) { ForEach(months, id: \.start) { row($0, list, now: now) } }.onCourtRow() }
        }
        if list.tournaments.contains(where: { $0.status == .finished }) {
            Section { NavigationLink(value: Past.all) { Text(.tournamentsPast).chevron() } }
        }
    }

    private func byStart(_ tournaments: [Tournament]) -> [Tournament] {
        tournaments.sorted { ($0.startsAt ?? .distantFuture) < ($1.startsAt ?? .distantFuture) }
    }

    /// A month, which opens into its cards.
    private func row(_ month: Month, _ list: TournamentList, now: Date) -> some View {
        MonthRow(title: month.title, tournaments: month.list, joined: month.list.count { list.mine[$0.id] != nil }, open: Binding { openMonths.contains(month.start) } set: { open in
            if open { openMonths.insert(month.start) } else { openMonths.remove(month.start) }
        }) { ForEach(month.list) { TournamentLink(tournament: $0, list: list, now: now, zoom: zoom) } }
    }

    /// Those with a round I still have to pick for, soonest lock first.
    private func tournamentsToPick(_ list: TournamentList, now: Date) -> [Tournament] {
        list.tournaments.compactMap { tournament in list.roundToPick(in: tournament, now: now).map { (tournament, $0.locksAt) } }
            .sorted { $0.1 < $1.1 }.map(\.0)
    }

    private func load() async {
        do {
            let (loaded, since) = try await Offline.read { try await TournamentList.load(userID: userID) }
            while opening.flying { try await Task.sleep(for: .milliseconds(20)) }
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
