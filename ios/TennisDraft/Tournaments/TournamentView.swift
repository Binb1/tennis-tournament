import Supabase
import SwiftUI

/// A tournament's page (TournamentView in src/pages/Tournament.tsx), painted in the tournament's own court.
struct TournamentView: View {
    let tournament: Tournament
    let userID: UUID
    @Environment(\.theme) private var playerTheme

    var body: some View {
        let theme = tournament.theme.flatMap(Theme.ID.init).map { Theme[$0] } ?? playerTheme
        TournamentPage(tournament: tournament, userID: userID)
            .environment(\.theme, theme)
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
    @State private var joining = false
    @State private var joinError: String?
    @Environment(SeasonStore.self) private var seasons
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.scenePhase) private var scenePhase

    init(tournament: Tournament, userID: UUID) {
        _store = State(initialValue: TournamentStore(tournament: tournament, userID: userID))
    }

    private var tournament: Tournament { store.tournament }

    var body: some View {
        CourtList {
            VStack(alignment: .leading, spacing: 4) {
                Text(tournament.title).font(.display(40)).textCase(.uppercase).accessibilityAddTraits(.isHeader)
                Text(verbatim: "\(tournament.statusLabel) · \(formatDate(tournament.startsAt))").font(.headline)
            }
            .foregroundStyle(.white)
            .listRowBackground(Color.clear)
            .listRowInsets(EdgeInsets(top: 0, leading: 4, bottom: 8, trailing: 4))
            OfflineNote(since: store.offlineSince)
            if store.outdated != nil {
                Section { OutdatedNote(store: store) }
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets(top: 0, leading: 4, bottom: 0, trailing: 4))
            }
            if let error = store.error { ErrorRow(message: error) { await store.reload() } }
            if let detail = store.detail {
                if tab == .pick, !tournament.test, !detail.rounds.isEmpty { StakeCard(detail: detail) }
                join(detail)
                Section {
                    Picker(selection: $tab) {
                        Text(.tournamentTabPick).tag(Tab.pick)
                        Text(.tournamentTabBoard).tag(Tab.board)
                        Text(.tournamentTabDraw).tag(Tab.draw)
                    } label: {
                        Text(.tournamentTabPick)
                    }
                    .segmentedOrMenu(typeSize, current: tab == .pick ? .tournamentTabPick : tab == .board ? .tournamentTabBoard : .tournamentTabDraw)
                    .labelsHidden()
                    .environment(\.colorScheme, .dark) // it sits on the court
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets())
                    .listRowSeparator(.hidden)
                }
                switch tab {
                case .pick: MyPickView(store: store, detail: detail, sheet: $sheet)
                case .board: LeaderboardView(store: store, detail: detail, board: board, query: query)
                case .draw: DrawView(detail: detail, showBracket: $showBracket)
                }
            } else if store.error == nil {
                LoadingView()
            }
        }
        .contentMargins(.top, 0, for: .scrollContent)
        .boardSearch($query, active: tab == .board && board.board?.entries.isEmpty == false)
        .navigationTitle("") // the heading row is the title
        .navigationBarTitleDisplayMode(.inline)
        .sheet(item: $sheet) { sheet in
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

    @ViewBuilder private func join(_ detail: TournamentDetail) -> some View {
        if tournament.canJoin(rounds: detail.rounds, now: store.now), detail.me == nil {
            Section {
                PrimaryButton(title: joining ? .tournamentJoining : .tournamentJoin, busy: joining) { Task { await join() } }
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
            }
            if tournament.status == .live, let round = detail.rounds.first(where: { $0.locksAt > store.now }) {
                Section { Text(.tournamentLateJoin(round: roundName(round.name))).foregroundStyle(.quiet) }
            }
            if let joinError { Section { Text(joinError).foregroundStyle(.danger) } }
        }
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
    /// The ranking's search bar, there only while the Leaderboard tab shows a ranking.
    @ViewBuilder func boardSearch(_ query: Binding<String>, active: Bool) -> some View {
        if active {
            searchable(text: query, placement: .navigationBarDrawer(displayMode: .automatic), prompt: Text(.tournamentSearchBoard))
                .autocorrectionDisabled()
                .textInputAutocapitalization(.never)
        } else {
            self
        }
    }
}
