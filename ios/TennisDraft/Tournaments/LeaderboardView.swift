import SwiftUI

/// "Leaderboard" tab: where I stand, two pages (the grid of a round's picks, the stats), then the ranking.
/// A row opens that player's picks round by round.
struct LeaderboardView: View {
    let store: TournamentStore
    let detail: TournamentDetail
    let board: BoardStore
    /// The search of the ranking, held by the page, which shows the search bar.
    let query: String
    /// The league the ranking is limited to: its id, or empty for everyone. Kept on the device, as on the website.
    @AppStorage("league-scope") private var scope = ""
    @State private var showGrid = false
    @State private var showStats = false
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.theme) private var theme
    @Environment(BlockedPlayers.self) private var blocked

    var body: some View {
        OfflineNote(since: board.offlineSince)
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
        let alive = ranked.count { $0.entry.alive }
        let winners = detail.tournament.status == .finished ? alive : 0
        Section {
            if let me = ranked.first(where: { $0.entry.userID == store.userID }) {
                NavigationLink { entryPage(me, winners: winners) } label: {
                    RowLabel(
                        title: String(localized: .tournamentMyRanking),
                        subtitle: "\(status(me.entry, winners: winners)) · \(alive) / \(ranked.count) \(String(localized: .tournamentStillAlive).lowercased())",
                        value: "\(me.rank)\(me.tied ? String(localized: .tournamentTied) : "") / \(ranked.count)"
                    )
                }
            } else {
                RowLabel(title: String(localized: .tournamentStillAlive), value: "\(alive) / \(ranked.count)")
            }
            if !data.leagues.isEmpty {
                Picker(selection: $scope) {
                    Text(.leaguesScopeAll).tag("")
                    ForEach(data.leagues) { Text($0.name).tag($0.id.uuidString) }
                } label: {
                    Text(.shellNavLeagues)
                }
                .pickerStyle(.menu)
                .frame(minHeight: 44)
            }
        }
        .navigationDestination(isPresented: $showGrid) { GridPage(ranked: ranked, detail: detail, now: store.now).environment(\.theme, theme) }
        .navigationDestination(isPresented: $showStats) { StatsPage(ranked: ranked, detail: detail, now: store.now).environment(\.theme, theme) }
        list(ranked, winners: winners)
    }

    // MARK: The ranking

    @ViewBuilder private func list(_ ranked: [Leaderboard.Ranked], winners: Int) -> some View {
        let shown = ranked.filter { $0.entry.matches(query, as: blocked.name(of: $0.entry.userID, $0.entry.name), in: detail) }
        Section {
            ForEach(shown) { row in
                NavigationLink { entryPage(row, winners: winners) } label: {
                    let me = row.entry.userID == store.userID
                    AdaptiveStack(spacing: 12) {
                        HStack(spacing: 12) {
                            Text(verbatim: "\(row.rank)").font(.headline).monospacedDigit().foregroundStyle(.quiet)
                                .frame(minWidth: 36, alignment: .leading)
                            Text(blocked.name(of: row.entry.userID, row.entry.name)).font(me ? .headline.bold() : .headline).lineLimit(typeSize.isAccessibilitySize ? nil : 1)
                            if me { Text(.tournamentMe).font(.subheadline).foregroundStyle(.quiet).fixedSize(horizontal: !typeSize.isAccessibilitySize, vertical: true) }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        Text(status(row.entry, winners: winners)).font(.subheadline).foregroundStyle(.quiet).fixedSize(horizontal: !typeSize.isAccessibilitySize, vertical: true)
                    }
                    .rowPadding()
                    .accessibilityElement(children: .combine)
                }
                .listRowBackground(Frost(flat: true))
            }
            if shown.isEmpty { Text(.tournamentNoResults) }
        } header: {
            AdaptiveStack(spacing: 20) {
                Spacer(minLength: 0)
                Button(.tournamentViewGrid) { showGrid = true }
                Button(.tournamentViewStats) { showStats = true }
            }
            .font(.headline).foregroundStyle(.white).textCase(nil).frame(minHeight: 44)
        }
    }

    /// Won, alive, or out in a round.
    private func status(_ entry: Leaderboard.Entry, winners: Int) -> String {
        detail.status(of: entry, winners: winners)
    }

    private func entryPage(_ row: Leaderboard.Ranked, winners: Int) -> some View {
        EntryPicksView(row: row, detail: detail, status: status(row.entry, winners: winners), now: store.now, myID: store.userID)
            .environment(\.theme, theme)
    }
}

extension TournamentDetail {
    /// Won, alive, or out in a round.
    func status(of entry: Leaderboard.Entry, winners: Int) -> String {
        if tournament.status == .finished, entry.alive {
            return String(localized: winners > 1 ? .tournamentCoWinner : .tournamentWinner)
        }
        if entry.alive { return String(localized: .tournamentAlive) }
        return String(localized: .tournamentOutAt(round: roundName(rounds.first { $0.idx == entry.eliminatedRound }?.name ?? "")))
    }
}

extension Leaderboard.Entry {
    /// A name (as shown: a blocked player's real name stays out of the search), or a player the entry picked, as on the website.
    func matches(_ query: String, as shownName: String, in detail: TournamentDetail) -> Bool {
        guard let needle = query.trimmedOrNil else { return true }
        return shownName.localizedStandardContains(needle)
            || picks.values.contains { detail.draw.players[$0]?.name.localizedStandardContains(needle) ?? false }
    }
}

// MARK: - The picks of a round

/// Who was still in at a round, and the player each one picked.
private struct GridPage: View {
    let ranked: [Leaderboard.Ranked]
    let detail: TournamentDetail
    let now: Date
    @State private var roundID: UUID?
    @State private var query = ""
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(BlockedPlayers.self) private var blocked

    var body: some View {
        let locked = detail.rounds.filter { $0.locksAt <= now }
        CourtList {
            if let round = locked.first(where: { $0.id == roundID }) ?? (detail.tournament.status == .finished ? locked.first : locked.last) {
                Section {
                    Picker(selection: Binding(get: { round.id }, set: { roundID = $0 })) {
                        ForEach(locked) { Text(roundName($0.name)).tag($0.id) }
                    } label: {
                        Text(.drawRound)
                    }
                    .pickerStyle(.menu)
                    .frame(minHeight: 44)
                }
                // Out before this round: not in it.
                let shown = ranked.map(\.entry).filter { ($0.eliminatedRound.map { round.idx <= $0 } ?? true) && $0.matches(query, as: blocked.name(of: $0.userID, $0.name), in: detail) }
                Section {
                    ForEach(shown) { row($0, in: round).listRowBackground(Frost(flat: true)) }
                    if shown.isEmpty { Text(.tournamentNoResults) }
                }
            } else {
                Section { Text(.tournamentGridEmpty) }
            }
        }
        .navigationTitle(.tournamentViewGrid)
        .navigationBarTitleDisplayMode(.inline)
        .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always), prompt: Text(.tournamentSearchBoard))
        .autocorrectionDisabled()
    }

    private func row(_ entry: Leaderboard.Entry, in round: Round) -> some View {
        let step = detail.run(of: entry, now: now).first { $0.round.id == round.id }
        let pick = step?.player.map { "\($0.flag.map { "\($0) " } ?? "")\($0.shortName)" }
        let name = blocked.name(of: entry.userID, entry.name)
        return AdaptiveStack(spacing: 12) {
            Text(name).font(.headline).lineLimit(typeSize.isAccessibilitySize ? nil : 1).frame(maxWidth: .infinity, alignment: .leading)
            if let step {
                if let pick {
                    Text(pick).strikethrough(step.state == .lost).fontWeight(step.state == .won ? .bold : .regular)
                        .foregroundStyle(step.state == .lost ? .quiet : Color.primary).fixedSize(horizontal: !typeSize.isAccessibilitySize, vertical: true)
                } else {
                    Text(step.state.word).foregroundStyle(.quiet).fixedSize(horizontal: !typeSize.isAccessibilitySize, vertical: true)
                }
            }
        }
        .font(.subheadline)
        .rowPadding()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: [name, pick, step.map { $0.state.word }].compactMap { $0 }.joined(separator: ", ")))
    }
}

// MARK: - Stats

private struct StatsPage: View {
    let ranked: [Leaderboard.Ranked]
    let detail: TournamentDetail
    let now: Date

    var body: some View {
        let stats = BoardStats(entries: ranked.map(\.entry), detail: detail, now: now)
        CourtList {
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
                                subtitle: pick.result.map { String(localized: $0 == "won" ? .shellResultWon : .shellResultLost) },
                                value: "\(pick.count) · \(percent(pick.count, of: round.picks))"
                            )
                        }
                    } header: {
                        CourtHeader(roundName(round.round.name))
                    }
                }
            }
        }
        .navigationTitle(.tournamentViewStats)
        .navigationBarTitleDisplayMode(.inline)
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
        case .won: .shellResultWon
        case .lost: .shellResultLost
        case .inPlay: .tournamentRunInPlay
        case .missed: .tournamentChipMissing
        case .waived: .tournamentChipWaived
        case .open: .tournamentChipOpen
        }
    }

    /// As in My picks: "Through", "Out", "No pick", "Reprieved".
    var word: String { String(localized: label).firstCapitalized }
}

// MARK: - One player's picks

/// A player's picks, round by round, and who he predicts to win.
private struct EntryPicksView: View {
    let row: Leaderboard.Ranked
    let detail: TournamentDetail
    let status: String
    let now: Date
    let myID: UUID
    @Environment(BlockedPlayers.self) private var blocked
    @State private var draft: MailDraft?
    @State private var confirmBlock = false

    var body: some View {
        let entry = row.entry
        let name = blocked.name(of: entry.userID, entry.name)
        CourtList {
            Section {
                RowLabel(title: status, subtitle: name, value: "\(row.rank)" + (row.tied ? String(localized: .tournamentTied) : ""))
            }
            Section {
                ForEach(detail.run(of: entry, now: now)) { step in
                    let round = roundName(step.round.name)
                    RowLabel(title: step.player?.title ?? round, subtitle: step.player == nil ? nil : round, value: step.state.word)
                }
            }
            // As on the website, predictions show once round 1 locks.
            if let champion = entry.champion.flatMap({ detail.draw.players[$0] }),
               detail.rounds.first(where: { $0.idx == 1 })?.locksAt ?? .distantFuture <= now {
                Section {
                    RowLabel(
                        title: champion.title, subtitle: String(localized: .tournamentChampion),
                        value: String(localized: detail.championResult(champion) == "won" ? .shellResultWon : detail.championResult(champion) == "lost" ? .shellResultLost : .shellResultPending)
                    )
                }
            }
        }
        .navigationTitle(name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { if let id = entry.userID, id != myID { moreMenu(id, entry: entry) } }
        .mailDraft($draft)
        .sheet(isPresented: $confirmBlock) {
            ConfirmSheet(
                title: String(localized: .playerBlockTitle), message: String(localized: .playerBlockText), confirm: .playerBlockButton, destructive: true
            ) { entry.userID.map { blocked.block($0, name: entry.name) } }
        }
    }

    /// Report (a draft e-mail to the website's contact address) and block (this phone only).
    private func moreMenu(_ id: UUID, entry: Leaderboard.Entry) -> some View {
        Menu {
            Button(.playerReport) {
                draft = MailDraft(
                    subject: String(localized: .reportSubject),
                    body: String(localized: .reportBody(player: entry.name, tournament: detail.tournament.name))
                )
            }
            if blocked.isBlocked(id) {
                Button(.settingsUnblock) { blocked.unblock(id.uuidString) }
            } else {
                Button(.playerBlock, role: .destructive) { confirmBlock = true }
            }
        } label: {
            Label(.playerMore, systemImage: "ellipsis")
        }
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
