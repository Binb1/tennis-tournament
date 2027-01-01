import SwiftUI

/// My season: the tour on a globe with my route and the card of a stop, my place, then my year, my results and what comes next.
struct MySeasonView: View {
    /// The tournaments of the year, in order.
    let stops: [Stop]
    let list: TournamentList
    let ranked: [Ranked]
    let userID: UUID
    let now: Date
    let zoom: Namespace.ID
    @State private var picked: UUID?
    @State private var best = false
    @State private var all = false
    @Environment(\.pageScroll) private var page
    @Environment(\.openTab) private var openTab
    @Environment(BlockedPlayers.self) private var blocked
    /// How many lines a list shows before "Show all".
    private static let short = 6

    var body: some View {
        let mine = stops.filter { $0.entry != nil }, today = today(mine)
        let chosen = stops.first { $0.id == picked } ?? today
        VStack(spacing: Space.item) {
            globe(chosen)
            SurfaceLegend()
            // Under the globe, which turns as they are tapped.
            if !mine.isEmpty { steps(mine, chosen, today: today).sensoryFeedback(.selection, trigger: picked) }
        }
        .id("globe").onCourtRow()
        StopCard(stop: chosen, list: list, now: now, zoom: zoom).id(chosen.id).transition(.arrive).onCourtRow()
        place(mine)
        YearLine(stops: stops, now: now, chosen: chosen) { choose($0, from: "year") }
        results(mine.filter(\.isOver))
        ahead(stops.filter { $0.tournament.status == .registration })
    }

    /// Where I am now: what waits for me, else what I still play, else what comes next; then the same with the tournaments of others.
    private func today(_ mine: [Stop]) -> Stop {
        func next(_ stops: [Stop]) -> Stop? { stops.first(where: \.isOn) ?? stops.first { !$0.isOver } }
        return mine.first { list.roundToPick(in: $0.tournament, now: now) != nil } ?? next(mine.filter { $0.entry?.alive == true }) ?? next(stops) ?? mine.last ?? stops.last!
    }

    private func choose(_ id: UUID, from: String) {
        guard id != picked else { return }
        Analytics.track(.seasonStopChosen(via: from))
        withAnimation(.arrive) { picked = id }
    }

    // MARK: The globe

    /// From edge to edge: a close globe is as wide as the cards.
    private func globe(_ chosen: Stop) -> some View {
        let waiting = stops.first { $0.entry != nil && list.roundToPick(in: $0.tournament, now: now) != nil }?.id
        let pins = stops.compactMap { stop in
            stop.point.map { point in
                let kind: GlobePin.Kind = stop.entry == nil ? .other : stop.id == waiting || stop.stillIn ? .now : stop.run?.won == true ? .won : stop.run != nil ? .done : .mine
                return GlobePin(id: stop.id, point: point, name: stop.place, tournament: stop.tournament, kind: kind)
            }
        }
        let legs = stops.filter { $0.entry != nil && $0.point != nil }
        // The whole globe first. Once I choose a stop the camera comes closer, and more where there are many, as in Europe.
        let crowd = chosen.point.map { from in pins.count { hypot(($0.point.longitude - from.longitude) * 0.7, $0.point.latitude - from.latitude) < 9 } } ?? 0
        let close: GlobeView.Closeness? = picked == nil ? nil : crowd > 5 ? .nearest : crowd > 2 ? .nearer : .near
        return GlobeView(pins: pins, route: legs.map(\.id), done: legs.count(where: \.isOver), chosen: chosen.id, close: close) { choose($0, from: "globe") }
            .aspectRatio(1 / 0.93, contentMode: .fit)
            .padding(.horizontal, -Space.card)
    }

    /// The arrows go through my tournaments.
    private func steps(_ mine: [Stop], _ chosen: Stop, today: Stop) -> some View {
        let at = stops.firstIndex { $0.id == chosen.id } ?? 0, mineIDs = Set(mine.map(\.id))
        let before = stops[..<at].last { mineIDs.contains($0.id) }, after = stops[(at + 1)...].first { mineIDs.contains($0.id) }
        return HStack(spacing: Space.item) {
            arrow("chevron.left", .tourPrevious, to: before)
            Group {
                if chosen.id != today.id {
                    Button { withAnimation(.arrive) { picked = nil } } label: { Text(.tourBackToNow).font(.headline).frame(maxWidth: .infinity, minHeight: 44).contentShape(.rect) }
                        .buttonStyle(.pressable)
                } else if let place = mine.firstIndex(where: { $0.id == chosen.id }) {
                    Text(.tourStop(n: "\(place + 1)", total: "\(mine.count)")).font(.subheadline)
                }
            }
            .frame(maxWidth: .infinity)
            arrow("chevron.right", .tourFollowing, to: after)
        }
        .padding(4)
        .pane(.capsule)
    }

    private func arrow(_ symbol: String, _ name: LocalizedStringResource, to stop: Stop?) -> some View {
        Button { if let stop { choose(stop.id, from: "arrows") } } label: {
            Image(systemName: symbol).font(.headline).frame(width: 48, height: 48).contentShape(.rect)
        }
        .buttonStyle(.pressable)
        .disabled(stop == nil)
        .opacity(stop == nil ? 0.35 : 1)
        .accessibilityLabel(Text(name))
    }

    // MARK: My place

    /// Between the one to catch and the one after me. Before my first match: how far it is.
    @ViewBuilder private func place(_ mine: [Stop]) -> some View {
        if let at = ranked.firstIndex(where: { $0.id == userID }), ranked[at].row.tournamentsPlayed > 0 {
            let me = ranked[at], next = ranked[..<at].last { $0.row.points > me.row.points }
            let around = ranked.enumerated().filter { $1.id == next?.id || abs($0 - at) <= 1 }.map(\.element)
            Section {
                MyFigures(me: me, count: ranked.count)
                ForEach(around) { entry in
                    StandingRow(
                        rank: String(entry.rank), digits: String(ranked.last?.rank ?? 1).count, id: entry.id, name: entry.row.name,
                        points: entry.row.points, mine: entry.id == userID, deleted: entry.row.deletedAt != nil, place: String(localized: .seasonTitle(year: String(entry.row.season)))
                    )
                    .myRow(entry.id == userID)
                }
                Text(next.map { .tourToCatch(count: $0.row.points - me.row.points, name: blocked.name(of: $0.id, $0.row.name)) } ?? .tourLeader).font(.headline)
                AdaptiveStack(alignment: .top, spacing: 8) {
                    BigFigure(value: me.row.tournamentsPlayed, label: String(localized: .profilePlayed), size: 40)
                    BigFigure(value: me.row.roundsWon, label: String(localized: .profileRoundsWon), size: 40)
                    BigFigure(value: me.row.tournamentsWon, label: String(localized: .profileWon), size: 40)
                }
            }
        } else {
            let when = mine.first { $0.tournament.status == .registration }?.tournament.startsAt.flatMap { whenWords($0, now: now) }
            Section {
                if let when {
                    VStack(alignment: .leading, spacing: 0) {
                        Text(.tourFirstMatch).font(.subheadline).foregroundStyle(.quiet)
                        Text(when).font(.display(40, relativeTo: .title)).textCase(.uppercase)
                    }
                    .accessibilityElement(children: .combine)
                }
                Text(mine.isEmpty ? .tourNoneJoined : .tourJoined(count: mine.count)).font(.subheadline)
            }
        }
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
                        Button { choose(stop.id, from: "next"); page?.show("globe") } label: {
                            line(stop) { Text(stop.tournament.startsAt.flatMap { whenWords($0, now: now) } ?? formatDate(stop.tournament.startsAt)) }
                        }
                        if stop.entry != nil {
                            Text(.tournamentsStateJoined).font(.subheadline).foregroundStyle(.quiet)
                        } else if list.canJoin(stop.tournament) {
                            NavigationLink(value: OpenedTournament(tournament: stop.tournament)) { Text(.tournamentsJoin).chip().contentShape(.rect.inset(by: -7)) }.buttonStyle(.pressable)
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

extension TournamentList {
    /// Sign-ups are open, or still are while it is played.
    func canJoin(_ tournament: Tournament) -> Bool {
        mine[tournament.id] == nil && (tournament.status == .registration || tournament.status == .live && tournament.lateJoin && openRound[tournament.id] != nil)
    }
}
