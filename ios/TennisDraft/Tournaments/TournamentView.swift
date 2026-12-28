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
            .tint(theme.accent)
    }
}

private struct TournamentPage: View {
    enum Tab { case pick, board, draw }

    let userID: UUID
    @State private var tournament: Tournament
    @State private var detail: TournamentDetail?
    @State private var error: String?
    @State private var now = Date.now
    @State private var tab = Tab.pick
    @State private var joining = false
    @State private var joinError: String?
    @Environment(\.dynamicTypeSize) private var typeSize

    init(tournament: Tournament, userID: UUID) {
        _tournament = State(initialValue: tournament)
        self.userID = userID
    }

    /// The next lock: when it passes the page reads the tournament again, so the current round flips by itself.
    private var nextLock: Date? { detail?.rounds.first { $0.locksAt > now }?.locksAt }

    var body: some View {
        CourtList {
            VStack(alignment: .leading, spacing: 4) {
                Text(tournament.title).font(.title.bold()).accessibilityAddTraits(.isHeader)
                Text(verbatim: "\(tournament.statusLabel) · \(formatDate(tournament.startsAt))").font(.headline)
            }
            .foregroundStyle(.white)
            .listRowBackground(Color.clear)
            .listRowInsets(EdgeInsets(top: 0, leading: 4, bottom: 8, trailing: 4))
            if let error { ErrorRow(message: error, retry: reload) }
            if let detail {
                if !tournament.test, !detail.rounds.isEmpty { StakeCard(detail: detail) }
                join(detail)
                Section {
                    Picker(selection: $tab) {
                        Text(.tournamentTabPick).tag(Tab.pick)
                        Text(.tournamentTabBoard).tag(Tab.board)
                        Text(.tournamentTabDraw).tag(Tab.draw)
                    } label: {
                        Text(.tournamentTabPick)
                    }
                    .segmentedOrMenu(typeSize)
                    .labelsHidden()
                    .environment(\.colorScheme, .dark) // it sits on the court
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets())
                    .listRowSeparator(.hidden)
                }
                switch tab {
                case .pick: MyPickView(detail: detail)
                case .board: LeaderboardView(detail: detail)
                case .draw: DrawView(detail: detail)
                }
            } else if error == nil {
                LoadingView()
            }
        }
        .contentMargins(.top, 0, for: .scrollContent)
        .navigationTitle("") // the heading row is the title
        .navigationBarTitleDisplayMode(.inline)
        .refreshable { await reload() }
        .task { await reload() }
        .task(id: nextLock) {
            guard let nextLock else { return }
            try? await Task.sleep(until: .now + .seconds(max(0, nextLock.timeIntervalSinceNow) + 0.05), clock: .continuous)
            if Task.isCancelled { return }
            now = .now
            await reload()
        }
        .trackScreen("tournament")
    }

    @ViewBuilder private func join(_ detail: TournamentDetail) -> some View {
        if tournament.canJoin(rounds: detail.rounds, now: now), detail.me == nil {
            Section {
                PrimaryButton(title: joining ? .tournamentJoining : .tournamentJoin, busy: joining) { Task { await join() } }
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
            }
            if tournament.status == .live, let round = detail.rounds.first(where: { $0.locksAt > now }) {
                Section { Text(.tournamentLateJoin(round: roundName(round.name))).foregroundStyle(.quiet) }
            }
            if let joinError { Section { Text(joinError).foregroundStyle(.danger) } }
        }
    }

    private func reload() async {
        do {
            let fresh = try await TournamentDetail.load(id: tournament.id, userID: userID)
            detail = fresh
            tournament = fresh.tournament
            error = nil
            now = .now
        } catch {
            if !wasCancelled(error) { self.error = error.localizedDescription }
        }
    }

    private func join() async {
        joining = true
        joinError = nil
        do {
            try await TournamentDetail.join(tournament.id)
            Analytics.track(.tournamentJoined(tournament))
            await reload()
        } catch {
            joinError = dbError((error as? PostgrestError)?.message ?? error.localizedDescription)
        }
        joining = false
    }
}
