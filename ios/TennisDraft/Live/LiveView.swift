import SwiftUI

/// The Live tab: each tournament being played as a big card of its court, over its matches of the day; then those that start within
/// 4 days, the first one big when nothing is live. With none of them, the next tournament, and in how many days.
struct LiveView: View {
    @State private var store: LiveStore
    @State private var bracket: Bracket?
    /// The tournaments whose matches of the day are all shown.
    @State private var unfolded: Set<UUID> = []
    @Namespace private var zoom
    @Namespace private var brackets
    @Environment(\.scenePhase) private var scenePhase

    private struct Bracket: Identifiable {
        let store: TournamentStore
        var id: UUID { store.tournament.id }
    }

    init(userID: UUID) { _store = State(initialValue: LiveStore(userID: userID)) }

    var body: some View {
        TimelineView(.periodic(from: .now, by: 30)) { context in
            if let list = store.list, store.pages.isEmpty {
                quiet(list, now: context.date)
            } else {
                live(now: context.date)
            }
        }
        .opensTournaments(userID: store.userID, zoom: zoom)
        .fullScreenCover(item: $bracket) { BracketView(store: $0.store).environment(\.theme, $0.store.tournament.court).grows(from: $0.id, brackets) }
        .refreshable { await store.load() }
        // On opening, and on coming back to the app: results and locks may have moved.
        .task(id: scenePhase) { if scenePhase == .active { await store.loadIfOld() } }
        // When a round locks it closes here at once, then everything is read again: two seconds later, for a phone whose
        // clock is a little ahead of the database's.
        .task(id: store.nextLock) {
            guard let lock = store.nextLock else { return }
            try? await Task.sleep(until: .now + .seconds(max(0, lock.timeIntervalSinceNow) + 0.05), clock: .continuous)
            if Task.isCancelled { return }
            store.lockPassed()
            try? await Task.sleep(for: .seconds(2))
            if Task.isCancelled { return }
            Task { await store.load() } // on its own: what it reads moves the next lock, which ends this task
        }
    }

    // MARK: Tournaments being played

    private func live(now: Date) -> some View {
        CourtList {
            OfflineNote(since: store.offlineSince)
            if let error = store.error { ErrorRow(message: error, retry: store.load) }
            if store.list == nil, store.error == nil {
                LoadingView(cards: [4, 3])
            }
            ForEach(store.pages, id: \.tournament.id) { page in
                Section {
                    link(page.tournament, .live) { LiveCard(store: page, now: now) }
                }
                if let error = page.error { ErrorRow(message: error) { await page.reload() } }
                if let detail = page.detail { matches(detail, page: page, now: now) }
            }
            if let list = store.list { soon(list.startingSoon(now: now), list, now: now) }
        }
        .pageTitle(.shellNavLive, large: true)
    }

    /// A few matches, mine first, then those being played. The others of the day, and the whole draw, are one tap away.
    @ViewBuilder private func matches(_ detail: TournamentDetail, page: TournamentStore, now: Date) -> some View {
        let matches = detail.matchesOfTheDay(now: now)
        let few = max(3, matches.count(where: \.isMine)), all = unfolded.contains(page.tournament.id)
        if !matches.isEmpty {
            Section {
                ForEach(all ? matches : Array(matches.prefix(few))) { match in
                    MatchRow(match: match)
                        .overlay(alignment: .topTrailing) { if match.match?.status == .live { LiveDot() } }
                        .myRow(match.isMine)
                }
                if matches.count > few {
                    Button { withAnimation(.move) { unfolded.formSymmetricDifference([page.tournament.id]) } } label: {
                        Text(all ? .tourShowLess : .tourShowAll(count: matches.count)).fontWeight(.semibold)
                    }
                }
                Button { bracket = Bracket(store: page) } label: { Text(.drawFull).fontWeight(.semibold).chevron() }.growsInto(page.tournament.id, brackets)
            }
        }
    }

    private func link(_ tournament: Tournament, _ size: ArenaPlace.Size, @ViewBuilder card: () -> some View) -> some View {
        CardLink(opened: OpenedTournament(tournament: tournament, card: size, mood: store.list?.mood(of: tournament)), zoom: zoom, card: card).onCourtRow()
    }

    // MARK: About to start

    @ViewBuilder private func soon(_ tournaments: [Tournament], _ list: TournamentList, now: Date, hero: Bool = false) -> some View {
        if !tournaments.isEmpty {
            Section {
                ForEach(tournaments) { TournamentLink(tournament: $0, list: list, now: now, toPick: list.roundToPick(in: $0, now: now), size: hero && $0.id == tournaments.first?.id ? .hero : .regular, zoom: zoom) }
            } header: { CourtHeader(.liveSoon) }
        }
    }

    // MARK: Nothing live

    private func quiet(_ list: TournamentList, now: Date) -> some View {
        let soon = list.startingSoon(now: now), next = soon.isEmpty ? list.next(after: now) : []
        return CourtPage {
            PageHeader(title: String(localized: .shellNavLive)) {
                Text(.liveNone).font(.subheadline).foregroundStyle(.quiet).multilineTextAlignment(.center)
            }
        } content: {
            OfflineNote(since: store.offlineSince)
            if let error = store.error { ErrorRow(message: error, retry: store.load) }
            self.soon(soon, list, now: now, hero: true)
            if !next.isEmpty {
                Section {
                    ForEach(next) { TournamentLink(tournament: $0, list: list, now: now, size: $0.id == next.first?.id ? .hero : .regular, zoom: zoom) }
                } header: {
                    CourtHeader(.liveNext)
                }
            }
        }
        .barTitle(String(localized: .shellNavLive))
    }
}

/// A tournament being played, big: its whole stadium, as wide as the card, over its name, where I stand in it, and the next lock.
private struct LiveCard: View {
    let store: TournamentStore
    let now: Date

    private var tournament: Tournament { store.tournament }

    var body: some View {
        let playing = store.detail?.matches.contains { $0.status == .live } == true
        let isOut = store.detail.map { $0.me != nil && !$0.alive } == true
        let place = ArenaPlace.live(tournament)
        VStack(alignment: .leading, spacing: 3) {
            if let round = store.detail?.roundInPlay {
                HStack(spacing: 7) {
                    if playing { LiveDot() }
                    Text(roundName(round.name)).font(.subheadline.weight(.semibold))
                }
            }
            CardName(tournament.shortName, 40)
            Spacer(minLength: 14)
            if let detail = store.detail {
                standing(detail)
            } else {
                RoundedRectangle.card.fill(.white.opacity(0.1)).frame(height: 66).skeleton()
            }
        }
        .padding(.top, place.wordsBelow - Space.card + 3) // the stadium
        .padding(Space.card)
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .background {
            ZStack {
                CardSurface(shape: .card, light: Color(white: isOut ? 0.56 : 1))
                ArenaView(place: place, mood: ArenaMood(night: true, dark: isOut))
            }
        }
        .padding(.top, place.over)
        .foregroundStyle(.white)
        .multilineTextAlignment(.leading)
        .environment(\.theme, tournament.court)
        .animation(.arrive, value: store.detail == nil)
        .contentShape(.card)
        .accessibilityElement(children: .combine)
    }

    // MARK: Where I stand

    @ViewBuilder private func standing(_ detail: TournamentDetail) -> some View {
        VStack(alignment: .leading, spacing: Space.item) {
            if detail.me != nil, let step = step(detail) {
                StepRow(step: step, detail: detail).padding(.horizontal, Space.item).padding(.vertical, Space.header).background(.black.opacity(0.24), in: .rect(cornerRadius: 18, style: .continuous))
            }
            // One under the other when they are too long for a line.
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 8) { chips(detail) }
                VStack(alignment: .leading, spacing: 8) { chips(detail) }
            }
        }
    }

    @ViewBuilder private func chips(_ detail: TournamentDetail) -> some View {
        // Said once: the row of my player has it when it is for this round.
        let open = store.openRounds.first, said = detail.me != nil && step(detail)?.round.id == open?.id
        if detail.me == nil {
            if tournament.canJoin(rounds: detail.rounds, now: store.now) {
                Text(.tournamentJoin).chip(tint: .ball)
            } else {
                Text(.tournamentNotJoined).chip()
            }
        } else if !detail.alive {
            Text(.tournamentsStateOut).chip()
        } else if let open, detail.pick(in: open) == nil {
            Text(.pickPlayer).chip(tint: .ball)
        }
        if let open, !said {
            let left = formatLeft(open.locksAt.timeIntervalSince(now))
            Text("\(roundName(open.name)) · \(left)").rolling(left, down: true).chip()
        }
    }

    /// The round of mine to follow: the one being played, else my pick for the next one, else my last result. Once I am out,
    /// the round where my run ended.
    private func step(_ detail: TournamentDetail) -> TournamentDetail.Step? {
        let steps = detail.run(now: store.now)
        if !detail.alive { return steps.last { $0.state != .open } }
        return steps.last { $0.state == .inPlay } ?? steps.first { $0.state == .open && $0.player != nil } ?? steps.last { $0.state != .open }
    }
}
