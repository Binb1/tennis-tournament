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
    @Environment(SeasonStore.self) private var seasons
    /// The board shows the rounds as they were when it was read: until then a round that just locked has no picks to show.
    private var now: Date { board.readAt ?? store.now }

    var body: some View {
        OfflineNote(since: board.offlineSince)
        if let error = board.error {
            ErrorRow(message: error) { await board.load(detail: detail, userID: store.userID, now: store.readAt ?? store.now) }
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
        let leagues = seasons.leagues ?? []
        let ranked = data.ranking(among: leagues.first { $0.id.uuidString == scope }?.memberIDs)
        let alive = ranked.count { $0.entry.alive }
        let winners = detail.tournament.status == .finished ? alive : 0
        Section {
            if let me = ranked.first(where: { $0.entry.userID == store.userID }) {
                NavigationLink { entryPage(me, of: ranked.count, winners: winners) } label: {
                    Place(title: .tournamentMyRanking, row: me, count: ranked.count, status: detail.status(of: me.entry, winners: winners)).chevron()
                }
            }
            RowLabel(title: String(localized: .tournamentStillAlive), value: "\(alive) / \(ranked.count)")
            if !leagues.isEmpty {
                MenuRow(.shellNavLeagues, selection: $scope) {
                    Text(.leaguesScopeAll).tag("")
                    ForEach(leagues) { Text($0.name).tag($0.id.uuidString) }
                }
            }
        }
        .navigationDestination(isPresented: $showGrid) { GridPage(ranked: ranked, detail: detail, now: now, myID: store.userID).environment(\.theme, theme) }
        .navigationDestination(isPresented: $showStats) { StatsPage(ranked: ranked, detail: detail, now: now).environment(\.theme, theme) }
        list(ranked, winners: winners)
    }

    // MARK: The ranking

    @ViewBuilder private func list(_ ranked: [Leaderboard.Ranked], winners: Int) -> some View {
        Section {
            GlassEffectContainer {
                HStack(spacing: Space.item) {
                    Button(.tournamentViewGrid) { showGrid = true }
                    Button(.tournamentViewStats) { showStats = true }
                }
                .buttonStyle(.secondary)
            }
            .onCourtRow()
        }
        let shown = ranked.filter { $0.entry.matches(query, as: blocked.name(of: $0.entry.userID, $0.entry.name), in: detail) }
        Section {
            ForEach(shown) { row in
                NavigationLink { entryPage(row, of: ranked.count, winners: winners) } label: {
                    let me = row.entry.userID == store.userID
                    AdaptiveStack(spacing: Space.item) {
                        HStack(spacing: Space.header) {
                            Rank(text: "\(row.rank)")
                            Text(blocked.name(of: row.entry.userID, row.entry.name)).font(.headline).lineLimit(typeSize.isAccessibilitySize ? nil : 1)
                            if me { Text(.tournamentMe).font(.subheadline).foregroundStyle(.quiet).fixedSize(horizontal: !typeSize.isAccessibilitySize, vertical: true) }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        Text(detail.status(of: row.entry, winners: winners)).font(.subheadline.weight(row.entry.alive ? .semibold : .regular))
                            .foregroundStyle(row.entry.alive ? .white : .quiet).fixedSize(horizontal: !typeSize.isAccessibilitySize, vertical: true)
                    }
                    .accessibilityElement(children: .combine)
                }
                .myRow(row.entry.userID == store.userID)
            }
            if shown.isEmpty { Text(.tournamentNoResults) }
        }
    }

    private func entryPage(_ row: Leaderboard.Ranked, of count: Int, winners: Int) -> some View {
        EntryPicksView(row: row, count: count, detail: detail, status: detail.status(of: row.entry, winners: winners), now: now, myID: store.userID)
            .environment(\.theme, theme)
    }
}

/// Where a player stands: his place in big figures, out of how many, and whether he is still in.
private struct Place: View {
    let title: LocalizedStringResource
    let row: Leaderboard.Ranked
    let count: Int
    let status: String

    var body: some View {
        AdaptiveStack(spacing: Space.item) {
            VStack(alignment: .leading, spacing: Space.line) {
                Text(title).font(.subheadline).foregroundStyle(.quiet)
                Text(verbatim: rankOrdinal(row.rank)).font(.display(48)).rolling(row.rank)
                Text("\(Text(.profileOutOf(count: String(count))))\(row.tied ? String(localized: .tournamentTied) : "")").font(.subheadline).foregroundStyle(.quiet)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            HStack(spacing: 7) {
                if row.entry.alive { LiveDot() }
                Text(status)
            }
            .chip()
        }
        .accessibilityElement(children: .combine)
    }
}

/// A player's result, or his prediction's, in a word.
private func resultWord(_ result: String?) -> LocalizedStringResource {
    result == "won" ? .shellResultWon : result == "lost" ? .shellResultLost : .shellResultPending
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
    let myID: UUID
    @State private var roundID: UUID?
    @State private var query = ""
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(BlockedPlayers.self) private var blocked

    var body: some View {
        let locked = detail.rounds.filter { $0.locksAt <= now }
        CourtList {
            if let round = locked.first(where: { $0.id == roundID }) ?? (detail.tournament.status == .finished ? locked.first : locked.last) {
                Section {
                    MenuRow(.drawRound, selection: Binding(get: { round.id }, set: { roundID = $0 })) {
                        ForEach(locked) { Text(roundName($0.name)).tag($0.id) }
                    }
                }
                // Out before this round: not in it.
                let shown = ranked.map(\.entry).filter { ($0.eliminatedRound.map { round.idx <= $0 } ?? true) && $0.matches(query, as: blocked.name(of: $0.userID, $0.name), in: detail) }
                Section {
                    ForEach(shown) { row($0, in: round).myRow($0.userID == myID) }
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
        let name = blocked.name(of: entry.userID, entry.name)
        return AdaptiveStack(spacing: Space.item) {
            Text(name).font(.headline).lineLimit(typeSize.isAccessibilitySize ? nil : 1).frame(maxWidth: .infinity, alignment: .leading)
            if let step {
                if let player = step.player {
                    HStack(spacing: Space.header) {
                        Text(player.shortName).strikethrough(step.state == .lost).fontWeight(step.state == .won ? .bold : .regular)
                            .foregroundStyle(step.state == .lost ? .quiet : .white).fixedSize(horizontal: !typeSize.isAccessibilitySize, vertical: true)
                        FlagDisc(player: player, size: 30).opacity(step.state == .lost ? 0.6 : 1)
                    }
                } else {
                    Text(step.word).foregroundStyle(.quiet).fixedSize(horizontal: !typeSize.isAccessibilitySize, vertical: true)
                }
            }
        }
        .font(.subheadline)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: [name, step?.player?.name, step?.word].compactMap { $0 }.joined(separator: ", ")))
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
                        if round.pending {
                            RowLabel(title: String(localized: .tournamentSurvival), value: String(localized: .tournamentChipPending))
                        } else {
                            Share(count: round.survived, total: round.entering, shown: "\(round.survived)/\(round.entering)") { Text(.tournamentSurvival).font(.headline) }
                        }
                        ForEach(round.top) { pick in
                            HStack(spacing: Space.item) {
                                FlagDisc(player: pick.player)
                                Share(count: pick.count, total: round.picks, shown: "\(pick.count)") {
                                    Text("\(Text(pick.player.name).font(.headline))  \(Text(resultWord(pick.result)).font(.subheadline).foregroundStyle(.quiet))")
                                }
                            }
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
                HStack(spacing: Space.item) {
                    FlagDisc(player: pick.player)
                    RowLabel(title: pick.player.name, subtitle: roundName(pick.round.name))
                    Text(pick.count, format: .number).font(.display(32)).accessibilityLabel(Text(verbatim: "\(pick.count)"))
                }
            } else {
                Text(empty)
            }
        } header: {
            CourtHeader(title)
        }
    }
}

/// A part of the entries: its name, how many, and a bar as long as its share.
private struct Share<Title: View>: View {
    let count: Int
    let total: Int
    let shown: String
    @ViewBuilder let title: Title

    var body: some View {
        let share = total == 0 ? 0 : Double(count) / Double(total)
        VStack(spacing: 7) {
            AdaptiveStack(spacing: Space.item) {
                title.frame(maxWidth: .infinity, alignment: .leading)
                Text(verbatim: "\(shown) · \(share.formatted(.percent.precision(.fractionLength(0))))").font(.subheadline).monospacedDigit().foregroundStyle(.quiet)
            }
            Capsule().fill(.white.opacity(0.14)).frame(height: 5)
                .overlay { Capsule().fill(.white.opacity(0.85)).scaleEffect(x: share, anchor: .leading) }
                .clipShape(.capsule)
                .accessibilityHidden(true)
        }
        .accessibilityElement(children: .combine)
    }
}

extension TournamentDetail.Step {
    /// "Through", "Out", "No pick", "Reprieved"; "Pending" for a pick of mine whose round is still open, as on the website.
    var word: String {
        let word: LocalizedStringResource = switch state {
        case .won: .shellResultWon
        case .lost: .shellResultLost
        case .inPlay: .tournamentRunInPlay
        case .missed: .tournamentChipMissing
        case .waived: .tournamentChipWaived
        case .open: player == nil ? .tournamentChipOpen : .tournamentChipPending
        }
        return String(localized: word).firstCapitalized
    }
}

// MARK: - One player's picks

/// A player's picks, round by round, and who he predicts to win.
private struct EntryPicksView: View {
    let row: Leaderboard.Ranked
    let count: Int
    let detail: TournamentDetail
    let status: String
    let now: Date
    let myID: UUID
    @Environment(BlockedPlayers.self) private var blocked

    var body: some View {
        let entry = row.entry
        let name = blocked.name(of: entry.userID, entry.name)
        CourtList {
            Section { Place(title: .profileRanking, row: row, count: count, status: status) }
            Section { ForEach(detail.run(of: entry, now: now)) { StepRow(step: $0) } }
            // As on the website, predictions show once round 1 locks.
            if let champion = entry.champion.flatMap({ detail.draw.players[$0] }),
               detail.rounds.first(where: { $0.idx == 1 })?.locksAt ?? .distantFuture <= now {
                Section {
                    AdaptiveStack(spacing: Space.item) {
                        FlagDisc(player: champion)
                        RowLabel(title: champion.name, subtitle: String(localized: .tournamentChampion))
                        Text(resultWord(detail.championResult(champion))).chip()
                    }
                }
            }
        }
        .navigationTitle(name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if let id = entry.userID, id != myID {
                PlayerMenu(id: id, name: entry.name, place: detail.tournament.title) { Label(.playerMore, systemImage: "ellipsis") }
            }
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
