import Foundation
import Supabase

/// The tour and someone in it, me or another player (src/components/season/tour.ts): what the Season and Profile tabs are made of.
struct Tour {
    /// The same tournaments as the Tournaments tab, with their next round and last pick in each.
    let list: TournamentList
    /// The tournaments of every year that count, in order: no test, no draft, none without a date.
    let stops: [Stop]
    /// The season to show.
    let current: Int
    /// The current year and those they played in, newest first.
    let years: [Int]

    func stops(of year: Int) -> [Stop] { stops.filter { $0.year == year } }

    /// The season of this year, or the next one as soon as this one is over. A past year never comes back, even if one of its
    /// tournaments was left open. Nothing to come: the last one.
    nonisolated static func current(_ tournaments: [(year: Int, over: Bool)], today: Int) -> Int {
        tournaments.filter { !$0.over && $0.year >= today }.map(\.year).min() ?? tournaments.map(\.year).max() ?? today
    }
}

/// A tournament of the year, as someone plays it.
struct Stop: Identifiable {
    let tournament: Tournament
    /// nil: not joined.
    let entry: EntryStatus?
    /// "Rome"; its name when it is not in the table.
    let place: String
    /// Where it is on the globe.
    let point: Place?
    /// The part of the season it belongs to.
    let part: CourtPart
    /// What it is played on: the same, but for the clay of July. The colour of its card.
    let ground: CourtPart
    /// What they did in it; nil until it starts.
    let run: Run?

    var id: UUID { tournament.id }
    /// Seasons are cut by the UTC year, as in the database.
    var year: Int { tournament.startsAt.map { Calendar.utc.component(.year, from: $0) } ?? 0 }
    var isOn: Bool { tournament.status == .live }
    var isOver: Bool { tournament.status == .finished }
    /// Started, and not out.
    var stillIn: Bool { run != nil && isOn && entry?.alive == true }
}

extension Stop {
    /// What someone did in a tournament.
    struct Run {
        let steps: [Step]
        let points: Int
        let roundsWon: Int
        /// Still in after the final.
        let won: Bool
        /// The champion was called.
        let champion: Bool

        /// A round played. Without a player: nobody was picked in time.
        struct Step: Identifiable {
            nonisolated enum Result: String, Decodable, Sendable { case won, lost }

            let idx: Int
            /// As stored: see `roundName` and `roundShort`.
            let round: String
            let player: String?
            let country: String?
            /// nil: not played yet.
            let result: Result?
            let points: Int

            var id: Int { idx }
        }
    }
}

extension CourtPart {
    /// What a tournament is played on: the surface of its stadium, and for a hard court the part of the season.
    init(groundOf tournament: Tournament) {
        let part = CourtPart(tournament)
        self = switch Arena(tournament).court.surface {
        case .clay: .clay
        case .grass: .grass
        case .hard: part == .clay || part == .grass ? .summer : part
        }
    }
}

// MARK: - Reading it

extension Tour {
    static func load(userID: UUID) async throws -> Tour {
        async let list = TournamentList.load(userID: userID)
        async let points: [EntryPoints] = fetchAll {
            supabase.from("season_entry_points").select("entry_id, points, rounds_won, champion_correct").eq("user_id", value: userID)
                .order("entry_id").range(from: $0, to: $1)
        }
        async let picks: [PickRow] = fetchAll {
            supabase.from("picks")
                .select("entry_id, round_id, entries!inner(user_id), players(name, country, player_results(round_id, result)), rounds(idx, name, locks_at)")
                .eq("entries.user_id", value: userID).order("entry_id").order("round_id").range(from: $0, to: $1)
        }
        async let resetAt = SeasonData.lastReset()
        return try await Tour(list: list, points: points, picks: picks, resetAt: resetAt, now: .now)
    }

    private init(list: TournamentList, points: [EntryPoints], picks: [PickRow], resetAt: Date?, now: Date) {
        let pointsOf = Dictionary(points.map { ($0.entry_id, $0) }, uniquingKeysWith: { a, _ in a })
        let picksOf = Dictionary(grouping: picks, by: \.entry_id)
        self.list = list
        stops = list.tournaments.filter { !$0.test && $0.status != .draft && $0.startsAt != nil }
            .sorted { ($0.startsAt!, $0.name) < ($1.startsAt!, $1.name) }
            .map { tournament in
                let me = list.mine[tournament.id], name = tournament.shortName, place = Place.of(tournament, name: name)
                var run: Stop.Run?
                if let me, tournament.status == .live || tournament.status == .finished {
                    let score = pointsOf[me.entryID]
                    run = Stop.Run(
                        steps: Self.steps(of: me, in: tournament, picks: picksOf[me.entryID] ?? [], resetAt: resetAt, now: now),
                        points: score?.points ?? 0, roundsWon: score?.rounds_won ?? 0,
                        won: me.alive && tournament.status == .finished, champion: score?.champion_correct == true
                    )
                }
                return Stop(
                    tournament: tournament, entry: me, place: place?.name ?? name, point: place,
                    part: CourtPart(tournament), ground: CourtPart(groundOf: tournament), run: run
                )
            }
        let current = Self.current(stops.map { ($0.year, $0.isOver) }, today: Calendar.utc.component(.year, from: now))
        self.current = current
        years = Set(stops.filter { $0.entry != nil }.map(\.year) + [current]).sorted(by: >)
    }

    /// The rounds played, as far as they are locked: the same rules as the view `entry_status`.
    private static func steps(of me: EntryStatus, in tournament: Tournament, picks: [PickRow], resetAt: Date?, now: Date) -> [Stop.Run.Step] {
        let count = Category.rounds(ofDraw: tournament.drawSize), out = me.eliminatedRound
        var steps = picks.compactMap { pick -> Stop.Run.Step? in
            guard let round = pick.rounds, round.locks_at <= now, round.idx <= out ?? .max else { return nil }
            let result = round.idx == out ? .lost : pick.players?.player_results.first { $0.round_id == pick.round_id }?.result
            let counts = result == .won && round.locks_at > resetAt ?? .distantPast
            return Stop.Run.Step(
                idx: round.idx, round: round.name, player: pick.players?.name, country: pick.players?.country, result: result,
                points: counts ? tournament.category.roundPoints(idx: round.idx, lastIdx: count) : 0
            )
        }
        if let out, !steps.contains(where: { $0.idx == out }) {
            let names = Category.roundNames(count)
            steps.append(Stop.Run.Step(idx: out, round: names.indices.contains(out - 1) ? names[out - 1] : "", player: nil, country: nil, result: .lost, points: 0))
        }
        return steps.sorted { $0.idx < $1.idx }
    }
}

private nonisolated struct EntryPoints: Decodable, Sendable {
    let entry_id: UUID
    let points: Int
    let rounds_won: Int
    let champion_correct: Bool?
}

private nonisolated struct PickRow: Decodable, Sendable {
    nonisolated struct Result: Decodable, Sendable { let round_id: UUID; let result: Stop.Run.Step.Result? }
    nonisolated struct Who: Decodable, Sendable { let name: String; let country: String?; let player_results: [Result] }
    nonisolated struct When: Decodable, Sendable { let idx: Int; let name: String; let locks_at: Date }
    let entry_id: UUID
    let round_id: UUID
    let players: Who?
    let rounds: When?
}
