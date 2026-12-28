import Foundation
import Supabase

nonisolated struct Player: Decodable, Hashable, Identifiable, Sendable {
    let id: UUID
    let name: String
    let seed: Int?
    let country: String?
    let ranking: Int?

    var flag: String? { Flag.emoji(country) }
}

/// A slot of the bracket. Slot p of round k+1 is fed by slots 2p-1 and 2p of round k.
nonisolated struct Match: Decodable, Hashable, Identifiable, Sendable {
    enum Status: String, Decodable, Sendable { case scheduled, live, done }

    let id: UUID
    let roundID: UUID
    let player1ID: UUID?
    let player2ID: UUID?
    let winnerID: UUID?
    let scheduledAt: Date?
    /// The winner's score first; "bye" when the other side is empty.
    let score: String?
    let status: Status
    let position: Int?

    enum CodingKeys: String, CodingKey {
        case id, score, status, position
        case roundID = "round_id"
        case player1ID = "player1_id"
        case player2ID = "player2_id"
        case winnerID = "winner_id"
        case scheduledAt = "scheduled_at"
    }

    var playerIDs: [UUID] { [player1ID, player2ID].compactMap { $0 } }
    var isBye: Bool { score?.lowercased() == "bye" }
}

/// What a tournament page reads: the tournament, its draw, and my own entry. The rules built on it are in PickRules.
/// (The leaderboard loads its own data.)
struct TournamentDetail {
    let tournament: Tournament
    let rounds: [Round]
    let players: [Player]
    let results: [PlayerResult]
    let matches: [Match]
    /// nil when I have not joined.
    let me: Me?
    /// My season points here so far (0 when not joined).
    let myPoints: Int
    /// What the rules look up, worked out once.
    let draw: Draw

    struct Me {
        let entryID: UUID
        let status: EntryStatus?
        /// Round id to player id.
        let picks: [UUID: UUID]
        let waived: Set<UUID>
        let champion: UUID?
    }

    init(
        tournament: Tournament, rounds: [Round], players: [Player], results: [PlayerResult], matches: [Match], me: Me?,
        myPoints: Int = 0
    ) {
        self.tournament = tournament
        self.rounds = rounds
        self.players = players
        self.results = results
        self.matches = matches
        self.me = me
        self.myPoints = myPoints
        draw = Draw(rounds: rounds, players: players, results: results, matches: matches)
    }

    static func load(id: UUID, userID: UUID) async throws -> TournamentDetail {
        nonisolated struct Points: Decodable, Sendable { let points: Int }
        async let found: [Tournament] = supabase.from("tournaments").select(Tournament.select).eq("id", value: id).execute().value
        async let rounds: [Round] = supabase.from("rounds").select().eq("tournament_id", value: id).order("idx").execute().value
        async let points: [Points] = supabase.from("season_entry_points").select("points")
            .eq("tournament_id", value: id).eq("user_id", value: userID).limit(1).execute().value
        async let players: [Player] = fetchAll {
            supabase.from("players").select("id, name, seed, country, ranking").eq("tournament_id", value: id)
                .order("name").order("id").range(from: $0, to: $1)
        }
        async let results: [PlayerResult] = fetchAll {
            supabase.from("player_results").select("player_id, round_id, result, rounds!inner()").eq("rounds.tournament_id", value: id)
                .order("player_id").order("round_id").range(from: $0, to: $1)
        }
        async let matches: [Match] = fetchAll {
            supabase.from("matches").select().eq("tournament_id", value: id).order("id").range(from: $0, to: $1)
        }
        async let me = loadMe(tournamentID: id, userID: userID)
        guard let tournament = try await found.first else { throw Missing() }
        return try await TournamentDetail(
            tournament: tournament, rounds: rounds, players: players, results: results, matches: matches, me: me,
            myPoints: points.first?.points ?? 0
        )
    }

    struct Missing: LocalizedError {
        var errorDescription: String? { String(localized: .tournamentNotFound) }
    }

    private static func loadMe(tournamentID: UUID, userID: UUID) async throws -> Me? {
        nonisolated struct Entry: Decodable, Sendable {
            nonisolated struct Pick: Decodable, Sendable { let round_id: UUID; let player_id: UUID }
            nonisolated struct Waiver: Decodable, Sendable { let round_id: UUID }
            nonisolated struct Champion: Decodable, Sendable { let player_id: UUID }
            let id: UUID
            let picks: [Pick]
            let pick_waivers: [Waiver]
            let champion_picks: Champion?
        }

        async let entries: [Entry] = supabase.from("entries")
            .select("id, picks(round_id, player_id), pick_waivers(round_id), champion_picks(player_id)")
            .eq("tournament_id", value: tournamentID).eq("user_id", value: userID).limit(1).execute().value
        async let status: [EntryStatus] = supabase.from("entry_status").select()
            .eq("tournament_id", value: tournamentID).eq("user_id", value: userID).limit(1).execute().value
        guard let entry = try await entries.first else { return nil }
        return try await Me(
            entryID: entry.id, status: status.first,
            picks: Dictionary(entry.picks.map { ($0.round_id, $0.player_id) }, uniquingKeysWith: { a, _ in a }),
            waived: Set(entry.pick_waivers.map(\.round_id)), champion: entry.champion_picks?.player_id
        )
    }

    /// Joins the tournament (RPC `join_tournament`). The database may refuse: its message is thrown.
    static func join(_ id: UUID) async throws {
        try await supabase.rpc("join_tournament", params: ["p_tournament_id": id.uuidString]).execute()
    }

    // The three ways to write a pick. The database judges, and throws its reason when it refuses.

    static func makePick(_ player: UUID, in round: UUID) async throws {
        try await supabase.rpc("make_pick", params: ["p_round_id": round.uuidString, "p_player_id": player.uuidString]).execute()
    }

    static func clearPick(in round: UUID) async throws {
        try await supabase.rpc("clear_pick", params: ["p_round_id": round.uuidString]).execute()
    }

    /// nil removes the prediction. Sent as an explicit null: the database needs both arguments.
    static func setChampion(_ player: UUID?, in tournament: UUID) async throws {
        try await supabase.rpc("set_champion_pick", params: [
            "p_tournament_id": AnyJSON.string(tournament.uuidString),
            "p_player_id": player.map { .string($0.uuidString) } ?? .null,
        ]).execute()
    }
}
