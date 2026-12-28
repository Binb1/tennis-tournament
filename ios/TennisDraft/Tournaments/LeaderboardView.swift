import SwiftUI

/// "Leaderboard" tab: who is still alive, then three ways to read it: the ranking, a round's picks, the stats.
/// A row opens that player's picks round by round.
struct LeaderboardView: View {
    enum Mode { case list, grid, stats }

    let store: TournamentStore
    let detail: TournamentDetail
    let board: BoardStore
    @State private var mode = Mode.list
    @State private var query = ""
    @State private var gridRoundID: UUID?
    /// The league the ranking is limited to: its id, or empty for everyone. Kept on the device, as on the website.
    @AppStorage("league-scope") private var scope = ""
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        if let error = board.error {
            ErrorRow(message: error) { await board.load(detail: detail, userID: store.userID, now: store.now) }
        }
        if let data = board.board {
            if data.entries.isEmpty {
                Section { Text(.tournamentNoEntries) }
            } else {
                content(data)
            }
        } else if board.error == nil {
            LoadingView()
        }
    }

    // MARK: The page

    @ViewBuilder private func content(_ data: Leaderboard) -> some View {
        let league = data.leagues.first { $0.id.uuidString == scope }
        let ranked = data.ranking(in: league)
        let winners = detail.tournament.status == .finished ? ranked.count { $0.entry.alive } : 0
        let now = store.now
        if !data.leagues.isEmpty {
            Section {
                Picker(selection: $scope) {
                    Text(.leaguesScopeAll).tag("")
                    ForEach(data.leagues) { Text($0.name).tag($0.id.uuidString) }
                } label: {
                    Text(.leaguesScopeLabel)
                }
                .pickerStyle(.menu)
                .frame(minHeight: 44)
            }
        }
        Section {
            RowLabel(title: String(localized: .tournamentStillAlive), value: "\(ranked.count { $0.entry.alive }) / \(ranked.count)")
            if let me = ranked.first(where: { $0.entry.userID == store.userID }) {
                NavigationLink { entryPage(me, winners: winners) } label: {
                    RowLabel(
                        title: String(localized: .tournamentMyRanking),
                        subtitle: status(me.entry, winners: winners),
                        value: "\(me.rank)\(me.tied ? String(localized: .tournamentTied) : "") / \(ranked.count)"
                    )
                }
            }
        }
        Section {
            Picker(selection: $mode) {
                Text(.tournamentViewList).tag(Mode.list)
                Text(.tournamentViewGrid).tag(Mode.grid)
                Text(.tournamentViewStats).tag(Mode.stats)
            } label: {
                Text(.tournamentBoardView)
            }
            .segmentedOrMenu(typeSize)
            .labelsHidden()
            .listRowBackground(Color.clear)
            .listRowInsets(EdgeInsets())
            .listRowSeparator(.hidden)
        }
        switch mode {
        case .list: list(ranked, winners: winners)
        case .grid: grid(ranked)
        case .stats: stats(ranked, now: now)
        }
    }

    // MARK: The ranking

    @ViewBuilder private func list(_ ranked: [Leaderboard.Ranked], winners: Int) -> some View {
        let shown = ranked.filter(matches)
        searchRow
        Section {
            ForEach(shown) { row in
                NavigationLink { entryPage(row, winners: winners) } label: {
                    let me = row.entry.userID == store.userID
                    AdaptiveStack(spacing: 12) {
                        HStack(spacing: 12) {
                            Text(verbatim: "\(row.rank)").font(.headline).monospacedDigit().foregroundStyle(.quiet)
                                .frame(minWidth: 36, alignment: .leading)
                            Text("\(Text(row.entry.name).font(me ? .headline.bold() : .headline))\(Text(me ? "  \(String(localized: .tournamentMe))" : "").foregroundStyle(.quiet))")
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        Text(status(row.entry, winners: winners)).font(.subheadline).foregroundStyle(.quiet)
                    }
                    .rowPadding()
                    .accessibilityElement(children: .combine)
                }
                .listRowBackground(Frost(flat: true))
            }
            if shown.isEmpty { Text(.tournamentNoResults) }
        }
    }

    /// Won, alive, or out in a round.
    private func status(_ entry: Leaderboard.Entry, winners: Int) -> String {
        if detail.tournament.status == .finished, entry.alive {
            return String(localized: winners > 1 ? .tournamentCoWinner : .tournamentWinner)
        }
        if entry.alive { return String(localized: .tournamentAlive) }
        let round = detail.rounds.first { $0.idx == entry.eliminatedRound }
        return String(localized: .tournamentOutAt(round: roundName(round?.name ?? "")))
    }

    private var searchRow: some View {
        Section {
            TextField(text: $query, prompt: Text(.tournamentSearchBoard).foregroundStyle(.quiet)) { Text(.tournamentSearchBoard) }
                .autocorrectionDisabled()
                .textInputAutocapitalization(.never)
                .frame(minHeight: 44)
        }
    }

    /// A name, or a player the entry picked, as on the website.
    private func matches(_ row: Leaderboard.Ranked) -> Bool {
        guard let needle = query.trimmedOrNil else { return true }
        return row.entry.name.localizedStandardContains(needle)
            || row.entry.picks.values.contains { detail.draw.players[$0]?.name.localizedStandardContains(needle) ?? false }
    }

    private func entryPage(_ row: Leaderboard.Ranked, winners: Int) -> some View {
        EntryPicksView(row: row, detail: detail, status: status(row.entry, winners: winners), now: store.now)
            .environment(\.theme, theme)
    }

    @Environment(\.theme) private var theme

    // MARK: The picks of a round

    @ViewBuilder private func grid(_ ranked: [Leaderboard.Ranked]) -> some View {
        let locked = detail.rounds.filter { $0.locksAt <= store.now }
        if let selected = locked.first(where: { $0.id == gridRoundID }) ?? locked.last {
            searchRow
            Section {
                Picker(selection: Binding(get: { selected.id }, set: { gridRoundID = $0 })) {
                    ForEach(locked) { Text(roundName($0.name)).tag($0.id) }
                } label: {
                    Text(.drawRound)
                }
                .pickerStyle(.menu)
                .frame(minHeight: 44)
            }
            let shown = ranked.filter(matches)
            Section {
                ForEach(shown) { row in
                    gridRow(row.entry, in: selected).listRowBackground(Frost(flat: true))
                }
                if shown.isEmpty { Text(.tournamentNoResults) }
            }
        } else {
            Section { Text(.tournamentGridEmpty) }
        }
    }

    private func gridRow(_ entry: Leaderboard.Entry, in round: Round) -> some View {
        // After an elimination the entry stops picking: nothing to show.
        let step = entry.eliminatedRound.map { round.idx > $0 } ?? false ? nil : detail.run(of: entry, now: store.now).first { $0.round.id == round.id }
        let pick = step?.player.map { "\($0.flag.map { "\($0) " } ?? "")\($0.shortName)" }
        return AdaptiveStack(spacing: 12) {
            Text(entry.name).font(.headline).frame(maxWidth: .infinity, alignment: .leading)
            if let step {
                if let pick {
                    Text(pick).strikethrough(step.state == .lost).fontWeight(step.state == .won ? .bold : .regular)
                        .foregroundStyle(step.state == .lost ? .quiet : Color.primary)
                } else {
                    Text(step.state.label).foregroundStyle(.quiet)
                }
            }
        }
        .font(.subheadline)
        .rowPadding()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: [entry.name, pick, step.map { String(localized: $0.state.label) }].compactMap { $0 }.joined(separator: ", ")))
    }

    // MARK: Stats

    @ViewBuilder private func stats(_ ranked: [Leaderboard.Ranked], now: Date) -> some View {
        let stats = BoardStats(entries: ranked.map(\.entry), detail: detail, now: now)
        if stats.rounds.isEmpty {
            Section { Text(.tournamentStatsEmpty) }
        } else {
            highlight(.tournamentBoldest, stats.boldest, empty: .tournamentNoBold)
            highlight(.tournamentUpset, stats.upset, empty: .tournamentNoUpset)
            ForEach(stats.rounds.reversed()) { round in
                Section {
                    RowLabel(
                        title: String(localized: .tournamentSurvival),
                        value: round.pending
                            ? String(localized: .tournamentChipPending)
                            : "\(round.survived)/\(round.entering) · \(percent(round.survived, of: round.entering))"
                    )
                    ForEach(round.top) { pick in
                        RowLabel(
                            title: pick.player.title,
                            subtitle: pick.result.map { String(localized: $0 == "won" ? .tournamentChipWon : .tournamentChipLost) },
                            value: "\(pick.count) · \(percent(pick.count, of: round.picks))"
                        )
                    }
                } header: {
                    CourtHeader(roundName(round.round.name))
                }
            }
        }
    }

    @ViewBuilder private func highlight(_ title: LocalizedStringResource, _ pick: BoardStats.Pick?, empty: LocalizedStringResource) -> some View {
        Section {
            if let pick {
                RowLabel(title: pick.player.title, subtitle: roundName(pick.round.name), value: "\(pick.count)")
            } else {
                Text(empty)
            }
        } header: {
            CourtHeader(title)
        }
    }

    private func percent(_ n: Int, of total: Int) -> String {
        (total == 0 ? 0 : Double(n) / Double(total)).formatted(.percent.precision(.fractionLength(0)))
    }
}

extension TournamentDetail.Step.State {
    var label: LocalizedStringResource {
        switch self {
        case .won: .tournamentChipWon
        case .lost: .tournamentChipLost
        case .inPlay: .tournamentChipPending
        case .missed: .tournamentChipMissing
        case .waived: .tournamentChipWaived
        case .open: .tournamentChipOpen
        }
    }
}

// MARK: - One player's picks

/// A player's picks, round by round, and who he predicts to win.
private struct EntryPicksView: View {
    let row: Leaderboard.Ranked
    let detail: TournamentDetail
    let status: String
    let now: Date

    var body: some View {
        let entry = row.entry
        CourtList {
            Section {
                RowLabel(title: status, subtitle: entry.name, value: "\(row.rank)" + (row.tied ? String(localized: .tournamentTied) : ""))
            }
            Section {
                ForEach(detail.run(of: entry, now: now)) { step in
                    RowLabel(
                        title: step.player?.title ?? String(localized: step.state.label),
                        subtitle: roundName(step.round.name),
                        value: step.player == nil ? nil : String(localized: step.state.label)
                    )
                }
            }
            // As on the website, predictions show once round 1 locks.
            if let champion = entry.champion.flatMap({ detail.draw.players[$0] }),
               detail.rounds.first(where: { $0.idx == 1 })?.locksAt ?? .distantFuture <= now {
                Section {
                    RowLabel(
                        title: champion.title, subtitle: String(localized: .tournamentChampion),
                        value: detail.championResult(champion).map { String(localized: $0 == "won" ? .tournamentChipWon : .tournamentChipLost) }
                    )
                }
            }
        }
        .navigationTitle(entry.name)
        .navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: - Numbers

/// The stats of the locked rounds, over the entries shown (a league's, or everyone's).
private struct BoardStats {
    struct Pick: Identifiable {
        let round: Round
        let player: Player
        let count: Int
        /// "won", "lost", or nil while he has not played.
        let result: String?
        var id: UUID { player.id }
    }

    struct RoundStats: Identifiable {
        let round: Round
        /// The five most picked.
        let top: [Pick]
        let picks: Int
        let entering: Int
        let survived: Int
        let pending: Bool
        var id: UUID { round.id }
    }

    let rounds: [RoundStats]
    /// The most unlikely winner picked, and the most picked loser.
    let boldest: Pick?
    let upset: Pick?

    init(entries: [Leaderboard.Entry], detail: TournamentDetail, now: Date) {
        var all: [Pick] = []
        rounds = detail.rounds.filter { $0.locksAt <= now }.map { round in
            // Entries eliminated in an earlier round no longer pick.
            let playing = entries.filter { $0.eliminatedRound.map { round.idx <= $0 } ?? true }
            var counts: [UUID: Int] = [:]
            for entry in playing { entry.picks[round.id].map { counts[$0, default: 0] += 1 } }
            var picks: [Pick] = []
            for (id, count) in counts {
                guard let player = detail.draw.players[id] else { continue }
                picks.append(Pick(round: round, player: player, count: count, result: detail.result(of: player, in: round)))
            }
            picks.sort { $0.count != $1.count ? $0.count > $1.count : $0.player.name < $1.player.name }
            all += picks
            return RoundStats(
                round: round, top: Array(picks.prefix(5)), picks: picks.reduce(0) { $0 + $1.count }, entering: playing.count,
                survived: entries.count { $0.eliminatedRound.map { round.idx < $0 } ?? true }, pending: picks.contains { $0.result == nil }
            )
        }
        boldest = all.filter { $0.result == "won" }
            .min { $0.count != $1.count ? $0.count < $1.count : $0.round.idx > $1.round.idx }
        upset = all.filter { $0.result == "lost" }
            .max { $0.count != $1.count ? $0.count < $1.count : $0.round.idx < $1.round.idx }
    }
}
