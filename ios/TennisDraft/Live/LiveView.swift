import SwiftUI

/// The Live tab: each tournament being played as a big card of its court, over its matches of the day. With nothing live,
/// the time until the next tournament.
struct LiveView: View {
    /// A tournament opened from its card, which grows into the page.
    private struct Zoomed: Hashable { let tournament: Tournament }

    @State private var store: LiveStore
    @State private var bracket: Bracket?
    @Namespace private var zoom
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
        .navigationDestination(for: Zoomed.self) { opened in
            TournamentView(tournament: opened.tournament, userID: store.userID)
                .openedFrom(live: store.pages.contains { $0.tournament.id == opened.tournament.id }, over: store.list?.isOver(opened.tournament) == true)
                .navigationTransition(.zoom(sourceID: opened.tournament.id, in: zoom))
        }
        .fullScreenCover(item: $bracket) { BracketView(store: $0.store).environment(\.theme, $0.store.tournament.court ?? Theme[.clay]) }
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
                RoundedRectangle.card.fill(.white.opacity(0.1)).frame(height: 230).skeleton().onCourtRow()
                LoadingView()
            }
            ForEach(store.pages, id: \.tournament.id) { page in
                Section {
                    link(page.tournament) { LiveCard(store: page, now: now) }
                }
                if let error = page.error { ErrorRow(message: error) { await page.reload() } }
                if let detail = page.detail { matches(detail, page: page, now: now) }
            }
        }
        .animation(.arrive, value: store.pages.map(\.tournament.id))
        .animation(.arrive, value: store.pages.map { $0.detail == nil })
        .pageTitle(.shellNavLive, large: true)
    }

    /// A few matches, mine first: the whole draw is one tap away.
    @ViewBuilder private func matches(_ detail: TournamentDetail, page: TournamentStore, now: Date) -> some View {
        let matches = detail.matchesOfTheDay(now: now)
        if !matches.isEmpty {
            Section {
                ForEach(matches.prefix(max(6, matches.count { $0.isMine || $0.match?.status == .live }))) { match in
                    MatchRow(match: match)
                        .overlay(alignment: .topTrailing) { if match.match?.status == .live { LiveDot() } }
                        .myRow(match.isMine)
                }
                Button { bracket = Bracket(store: page) } label: { Text(.drawFull).fontWeight(.semibold).chevron() }
            }
        }
    }

    private func link(_ tournament: Tournament, @ViewBuilder card: () -> some View) -> some View {
        NavigationLink(value: Zoomed(tournament: tournament), label: card)
            .cardPress()
            .zoomSource(tournament.id, in: zoom)
            .onCourtRow()
    }

    // MARK: Nothing live

    private func quiet(_ list: TournamentList, now: Date) -> some View {
        let next = list.next(after: now)
        return CourtPage {
            PageHeader(title: next.isEmpty ? String(localized: .shellNavLive) : nil) {
                if let start = next.first?.startsAt {
                    let left = formatLeft(start.timeIntervalSince(now))
                    VStack(spacing: 0) {
                        Text(left).font(.display(80)).textCase(.uppercase).rolling(left, down: true).lineLimit(1).minimumScaleFactor(0.5)
                        Text(.liveNone).font(.subheadline).foregroundStyle(.quiet).multilineTextAlignment(.center)
                    }
                    .accessibilityElement(children: .combine)
                } else {
                    Text(.liveNone).font(.subheadline).foregroundStyle(.quiet).multilineTextAlignment(.center)
                }
            }
        } content: {
            OfflineNote(since: store.offlineSince)
            if let error = store.error { ErrorRow(message: error, retry: store.load) }
            if !next.isEmpty {
                Section {
                    ForEach(next) { tournament in link(tournament) { TournamentCard(tournament: tournament, list: list, now: now) } }
                } header: {
                    CourtHeader(.liveNext)
                }
            }
        }
        .barTitle(String(localized: .shellNavLive))
    }
}

/// A tournament being played, big: its court and its name, where I stand in it, and the next lock.
private struct LiveCard: View {
    let store: TournamentStore
    let now: Date
    @Environment(\.theme) private var playerTheme

    private var tournament: Tournament { store.tournament }

    var body: some View {
        #if DEBUG
        if let variant = CardVariant.current { arena(variant) } else { card }
        #else
        card
        #endif
    }

    #if DEBUG
    /// EXPERIMENT: its whole stadium, full, over where I stand.
    private func arena(_ variant: CardVariant) -> some View {
        let playing = store.detail?.matches.contains { $0.status == .live } == true
        let over = store.detail.map { $0.me != nil && !$0.alive } == true
        return ArenaLiveCard(tournament: tournament, variant: variant, over: over) {
            if let round = store.detail?.roundInPlay {
                HStack(spacing: 7) {
                    if playing { LiveDot() }
                    Text(roundName(round.name)).font(.subheadline.weight(.semibold))
                }
            }
            CardName(tournament.shortName, 40)
        } standing: {
            if let detail = store.detail {
                standing(detail)
            } else {
                RoundedRectangle.card.fill(.white.opacity(0.1)).frame(height: 66).skeleton()
            }
        }
        .environment(\.theme, tournament.court ?? playerTheme)
        .accessibilityElement(children: .combine)
    }
    #endif

    private var card: some View {
        let playing = store.detail?.matches.contains { $0.status == .live } == true
        return VStack(alignment: .leading, spacing: 3) {
            if let round = store.detail?.roundInPlay {
                HStack(spacing: 7) {
                    if playing { LiveDot() }
                    Text(roundName(round.name)).font(.subheadline.weight(.semibold))
                }
            }
            Text(tournament.shortName)
                .font(.display(40))
                .textCase(.uppercase)
                .lineSpacing(-6)
                .minimumScaleFactor(0.7)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 44)
            if let detail = store.detail {
                standing(detail)
            } else {
                RoundedRectangle.card.fill(.white.opacity(0.1)).frame(height: 66).skeleton()
            }
        }
        .foregroundStyle(.white)
        .multilineTextAlignment(.leading)
        .padding(Space.card)
        .frame(maxWidth: .infinity, minHeight: 250, alignment: .topLeading)
        .background { CourtPrint(crop: .card(0)) }
        .clipShape(.card)
        .glassEdge()
        .livePulse(playing)
        .environment(\.theme, tournament.court ?? playerTheme)
        .contentShape(.card)
        .accessibilityElement(children: .combine)
    }

    // MARK: Where I stand

    @ViewBuilder private func standing(_ detail: TournamentDetail) -> some View {
        VStack(alignment: .leading, spacing: Space.item) {
            if detail.me != nil, let step = step(detail) {
                StepRow(step: step).padding(.horizontal, Space.item).padding(.vertical, Space.header).liveCardPane()
            }
            // One under the other when they are too long for a line.
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 8) { chips(detail) }
                VStack(alignment: .leading, spacing: 8) { chips(detail) }
            }
        }
    }

    @ViewBuilder private func chips(_ detail: TournamentDetail) -> some View {
        let open = store.openRounds.first
        if detail.me == nil {
            if tournament.canJoin(rounds: detail.rounds, now: store.now) {
                Text(.tournamentJoin).liveCardChip(asked: true)
            } else {
                Text(.tournamentNotJoined).liveCardChip()
            }
        } else if !detail.alive {
            Text(.tournamentsStateOut).liveCardChip()
        } else if let open, detail.pick(in: open) == nil {
            Text(.pickPlayer).liveCardChip(asked: true)
        }
        if let open {
            let left = formatLeft(open.locksAt.timeIntervalSince(now))
            Text("\(roundName(open.name)) · \(left)").rolling(left, down: true).liveCardChip()
        }
    }

    /// The round of mine to follow: the one being played, else my pick for the next one, else my last result.
    private func step(_ detail: TournamentDetail) -> TournamentDetail.Step? {
        let steps = detail.run(now: store.now)
        return steps.last { $0.state == .inPlay } ?? steps.first { $0.state == .open && $0.player != nil } ?? steps.last { $0.state != .open }
    }
}

private extension View {
    @ViewBuilder func liveCardChip(asked: Bool = false) -> some View {
        #if DEBUG
        if CardVariant.current != nil { modifier(CardChip(asked: asked)) } else { chip(tint: asked ? .ball : nil) }
        #else
        chip(tint: asked ? .ball : nil)
        #endif
    }

    @ViewBuilder func liveCardPane() -> some View {
        let shape = RoundedRectangle(cornerRadius: 18, style: .continuous)
        #if DEBUG
        if CardVariant.current != nil { background(.black.opacity(0.24), in: shape) } else { pane(shape) }
        #else
        pane(shape)
        #endif
    }
}
