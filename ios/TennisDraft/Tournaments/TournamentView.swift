import Supabase
import SwiftUI

/// A tournament's page (TournamentView in src/pages/Tournament.tsx), painted in the tournament's own court.
struct TournamentView: View {
    let opened: OpenedTournament
    let userID: UUID

    var body: some View {
        TournamentPage(opened: opened, userID: userID)
            .environment(\.pageArena, ArenaScene(opened))
            .environment(\.theme, opened.tournament.court)
    }
}

private struct TournamentPage: View {
    enum Tab { case pick, board, draw }

    @State private var store: TournamentStore
    @State private var board = BoardStore()
    @State private var sheet: TournamentSheet?
    @State private var tab = Tab.pick
    @State private var showBracket = false
    /// The round to pick for is on screen; the floating button takes over once it is not.
    @State private var pickInView = true
    /// The changes saved when the last sheet closed: the page then shows them settling in.
    @State private var settled = 0
    @State private var joining = false
    @Namespace private var zoom
    @State private var joinError: String?
    @State private var offerReminders = false
    @Environment(SeasonStore.self) private var seasons
    @Environment(Reminders.self) private var reminders
    @Environment(\.scenePhase) private var scenePhase

    /// Opened to pick a player.
    private let picks: Bool

    init(opened: OpenedTournament, userID: UUID) {
        picks = opened.picks
        _store = State(initialValue: TournamentStore(tournament: opened.tournament, userID: userID))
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
                case .pick: MyPickView(store: store, detail: detail, settled: settled, sheet: $sheet, pickInView: $pickInView, zoom: zoom)
                case .board: LeaderboardView(store: store, detail: detail, board: board)
                case .draw: DrawView(detail: detail, showBracket: $showBracket, zoom: zoom)
                }
            } else if store.error == nil {
                LoadingView()
            }
        }
        .safeAreaBar(edge: .bottom) { nextAction.padding(.bottom, 12).animation(.move, value: store.saved).animation(.move, value: pickInView) }
        .barTitle(tournament.name)
        .sheet(item: $sheet, onDismiss: sheetClosed) { sheet in
            Group {
                switch sheet {
                case .round(let round): PlayerPicker(store: store, round: round)
                case .fill: FillRounds(store: store)
                case .champion: ChampionPicker(store: store)
                }
            }
            // From the button in the page, or from the one that floats while that one is out of sight.
            .grows(from: !pickInView && sheet == toPick.map(TournamentSheet.round) ? AnyHashable("floating") : AnyHashable(sheet), zoom)
        }
        .offersReminders($offerReminders)
        .fullScreenCover(isPresented: $showBracket) { BracketView(store: store).grows(from: BracketView.source, zoom) }
        .saveFailure(store, active: sheet == nil)
        .sensoryFeedback(.success, trigger: store.saved)
        .sensoryFeedback(.error, trigger: store.refused)
        .sensoryFeedback(trigger: joining) { was, _ in was ? joinError == nil ? .success : .error : nil }
        .refreshable { await store.reload() }
        // On opening, not each time a page above this one closes.
        .task {
            guard store.detail == nil else { return }
            Analytics.screen("tournament")
            await store.reload()
            if picks, let toPick { sheet = .round(toPick) }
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
        PageHeader(title: tournament.shortName) {
            HStack(spacing: 7) {
                if isLive { LiveDot() }
                Text("\(state) · \(day)").minimumScaleFactor(0.8)
            }
            .chip()
        }
    }

    /// Its first day, with the year when it is not this one.
    private var day: String {
        guard let start = tournament.startsAt, Calendar.current.isDate(start, equalTo: store.now, toGranularity: .year) else { return formatDate(tournament.startsAt) }
        return start.formatted(.dateTime.day().month(.wide))
    }

    /// "On now", or how far its first day is.
    private var state: String {
        if isLive { return String(localized: .tournamentsOnNow) }
        guard tournament.status == .registration, let when = tournament.startsAt.flatMap({ whenWords($0, now: store.now) }) else { return tournament.statusLabel }
        return String(localized: .tournamentsStarts(when: when))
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
            } else if tab == .pick, !pickInView, let toPick {
                PrimaryButton(title: .pickPlayer, style: .floating) { sheet = .round(toPick) }.growsInto("floating", zoom).transition(.arrive)
            }
        }
    }

    /// The round that locks next, when I have nobody for it.
    private var toPick: Round? {
        guard let detail = store.detail, !detail.players.isEmpty, let round = store.openRounds.first, detail.pick(in: round) == nil else { return nil }
        return round
    }

    private func canJoin(_ detail: TournamentDetail) -> Bool { detail.me == nil && tournament.canJoin(rounds: detail.rounds, now: store.now) }

    @ViewBuilder private func joinNotes(_ detail: TournamentDetail) -> some View {
        if canJoin(detail), tournament.status == .live, let round = detail.rounds.first(where: { $0.locksAt > store.now }) {
            Section { Text(.tournamentLateJoin(round: roundName(round.name))).courtNote() }
        }
        if let joinError { Section { Text(joinError).foregroundStyle(.danger) } }
    }

    private func sheetClosed() {
        if store.saved != settled { offerReminders = reminders.canOffer }
        settled = store.saved
    }

    private func join() async {
        joining = true
        joinError = nil
        do {
            try await TournamentDetail.join(tournament.id)
            Analytics.track(.tournamentJoined(tournament))
            await store.reload()
            offerReminders = reminders.canOffer
        } catch {
            joinError = dbError((error as? PostgrestError)?.message ?? errorText(error))
        }
        joining = false
    }
}
