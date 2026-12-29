import Supabase
import SwiftUI

/// A tournament's page (TournamentView in src/pages/Tournament.tsx), painted in the tournament's own court.
struct TournamentView: View {
    let tournament: Tournament
    let userID: UUID
    @Environment(\.theme) private var playerTheme

    var body: some View {
        TournamentPage(tournament: tournament, userID: userID)
            .environment(\.theme, tournament.court ?? playerTheme)
    }
}

private struct TournamentPage: View {
    enum Tab { case pick, board, draw }

    @State private var store: TournamentStore
    @State private var board = BoardStore()
    @State private var query = ""
    @State private var sheet: TournamentSheet?
    @State private var tab = Tab.pick
    @State private var showBracket = false
    @State private var titleInBar = false
    /// The button of the round to pick for is on screen; the floating one takes over once it is not.
    @State private var pickInView = true
    /// The changes saved when the last sheet closed: the page then shows them settling in.
    @State private var settled = 0
    @State private var joining = false
    @State private var joinError: String?
    @Environment(SeasonStore.self) private var seasons
    @Environment(\.scenePhase) private var scenePhase

    init(tournament: Tournament, userID: UUID) {
        _store = State(initialValue: TournamentStore(tournament: tournament, userID: userID))
    }

    private var tournament: Tournament { store.tournament }

    var body: some View {
        CourtPage {
            header
        } tabs: {
            TextTabs(tabs: [(.pick, .tournamentTabPick), (.board, .tournamentTabBoard), (.draw, .tournamentTabDraw)], selection: $tab)
        } content: {
            OfflineNote(since: store.offlineSince)
            if store.outdated != nil { Section { OutdatedNote(store: store).onCourtRow() } }
            if let error = store.error { ErrorRow(message: error) { await store.reload() } }
            if let detail = store.detail {
                joinNotes(detail)
                switch tab {
                case .pick: MyPickView(store: store, detail: detail, settled: settled, sheet: $sheet, pickInView: $pickInView)
                case .board: LeaderboardView(store: store, detail: detail, board: board, query: query)
                case .draw: DrawView(detail: detail, showBracket: $showBracket)
                }
            } else if store.error == nil {
                LoadingView()
            }
        }
        .animation(.arrive, value: store.detail == nil)
        .safeAreaInset(edge: .bottom) { nextAction.padding(.bottom, 12).animation(.snappy, value: store.saved).animation(.snappy, value: pickInView) }
        .boardSearch($query, active: tab == .board && board.board?.entries.isEmpty == false)
        .navigationTitle(tournament.name)
        .navigationBarTitleDisplayMode(.inline)
        // The bar takes the name once the big one has gone under it.
        .onScrollGeometryChange(for: Bool.self) { $0.contentOffset.y + $0.contentInsets.top > 80 } action: { _, under in
            withAnimation(.arrive) { titleInBar = under }
        }
        .toolbar {
            ToolbarItem(placement: .principal) { PageTitle(title: tournament.name).opacity(titleInBar ? 1 : 0) }
        }
        .sheet(item: $sheet, onDismiss: { settled = store.saved }) { sheet in
            switch sheet {
            case .round(let round): PlayerPicker(store: store, round: round)
            case .fill: FillRounds(store: store)
            case .champion: ChampionPicker(store: store)
            }
        }
        .fullScreenCover(isPresented: $showBracket) { BracketView(store: store) }
        .saveFailure(store, active: sheet == nil)
        .sensoryFeedback(.success, trigger: store.saved)
        .sensoryFeedback(.error, trigger: store.refused)
        .refreshable { await store.reload() }
        // On opening, not each time a page above this one closes.
        .task {
            guard store.detail == nil else { return }
            Analytics.screen("tournament")
            await store.reload()
            // Nothing of mine in it, and too late to join: the ranking is what there is to see, or the draw if nobody played.
            guard let detail = store.detail, detail.me == nil, !canJoin(detail), tab == .pick else { return }
            tab = .board
            await board.load(detail: detail, userID: store.userID, now: store.readAt ?? store.now)
            if board.board?.entries.isEmpty == true, !detail.matches.isEmpty { tab = .draw }
        }
        // On coming back to the app: results and locks may have moved. (`scenePhase` does not reach a page under another.)
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.didBecomeActiveNotification)) { _ in Task { await store.reload() } }
        // When a round locks it closes here at once, then the page is read again: two seconds later, for a phone whose
        // clock is a little ahead of the database's, and until it could be read.
        .task(id: store.detail?.rounds) {
            while let nextLock = store.nextLock {
                try? await Task.sleep(until: .now + .seconds(max(0, nextLock.timeIntervalSinceNow) + 0.05), clock: .continuous)
                if Task.isCancelled { return }
                store.lockPassed()
                try? await Task.sleep(for: .seconds(2))
                if Task.isCancelled { return }
                if !(await store.reload()) { try? await Task.sleep(for: .seconds(10)) }
            }
        }
        // Until the page is read live again, it tries again every few seconds.
        .task(id: store.outdated != nil) {
            while store.outdated != nil {
                try? await Task.sleep(for: .seconds(10))
                if Task.isCancelled { return }
                if scenePhase == .active { await store.reload() }
            }
        }
        .onChange(of: tab) { _, tab in if tab == .board { Analytics.screen("leaderboard") } }
        // The leaderboard is read when its tab opens, and again after each time the page is.
        .task(id: tab == .board ? store.readAt : nil) {
            guard tab == .board, let detail = store.detail, let readAt = store.readAt, board.readAt != readAt else { return }
            await board.load(detail: detail, userID: store.userID, now: readAt)
        }
        .task(id: tab) { if tab == .board { await seasons.loadLeagues() } }
    }

    // MARK: The top of the page

    private var header: some View {
        VStack(spacing: 10) {
            Text(tournament.shortName)
                .font(.display(46))
                .textCase(.uppercase)
                .multilineTextAlignment(.center)
                .lineLimit(2)
                .minimumScaleFactor(0.6)
                .accessibilityAddTraits(.isHeader)
            HStack(spacing: 7) {
                if isLive { LiveDot() }
                Text("\(isLive ? String(localized: .commonStatusLive) : tournament.statusLabel) · \(formatDate(tournament.startsAt))")
            }
            .chip()
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 34) // the court
        .padding(.bottom, 8)
    }

    /// The server sets a tournament live a little after its first round locks.
    private var isLive: Bool {
        tournament.status == .live || tournament.status == .registration && tournament.hasDraw
            && store.detail?.rounds.contains { $0.idx == 1 && $0.locksAt <= store.now } == true
    }

    // MARK: The next thing to do

    /// Floats over the page: join, or pick for the round that locks next.
    @ViewBuilder private var nextAction: some View {
        if let detail = store.detail {
            if canJoin(detail) {
                PrimaryButton(title: joining ? .tournamentJoining : .tournamentJoin, busy: joining, style: .floating) { Task { await join() } }
            } else if tab == .pick, !pickInView, !detail.players.isEmpty, let round = store.openRounds.first, detail.pick(in: round) == nil {
                PrimaryButton(title: .pickPlayer, style: .floating) { sheet = .round(round) }.transition(.scale(0.9).combined(with: .opacity))
            }
        }
    }

    private func canJoin(_ detail: TournamentDetail) -> Bool { detail.me == nil && tournament.canJoin(rounds: detail.rounds, now: store.now) }

    @ViewBuilder private func joinNotes(_ detail: TournamentDetail) -> some View {
        if canJoin(detail), tournament.status == .live, let round = detail.rounds.first(where: { $0.locksAt > store.now }) {
            Section { Text(.tournamentLateJoin(round: roundName(round.name))).courtNote() }
        }
        if let joinError { Section { Text(joinError).foregroundStyle(.danger) } }
    }

    private func join() async {
        joining = true
        joinError = nil
        do {
            try await TournamentDetail.join(tournament.id)
            Analytics.track(.tournamentJoined(tournament))
            await store.reload()
        } catch {
            joinError = dbError((error as? PostgrestError)?.message ?? errorText(error))
        }
        joining = false
    }
}

private extension View {
    /// The ranking's search, a button of the bar, there only while the Leaderboard tab shows a ranking.
    @ViewBuilder func boardSearch(_ query: Binding<String>, active: Bool) -> some View {
        if active {
            searchable(text: query, placement: .toolbar, prompt: Text(.tournamentSearchBoard))
                .searchToolbarBehavior(.minimize)
                .autocorrectionDisabled()
                .textInputAutocapitalization(.never)
        } else {
            self
        }
    }
}
