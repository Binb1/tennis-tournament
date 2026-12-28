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
        let found: [Tournament] = try await supabase.from("tournaments").select(Tournament.select).eq("id", value: id).execute().value
        guard let tournament = found.first else { throw Missing() }
        let rounds: [Round] = try await supabase.from("rounds").select().eq("tournament_id", value: id).order("idx").execute().value
        let roundIDs = rounds.map(\.id)

        nonisolated struct Points: Decodable, Sendable { let points: Int }
        async let points: [Points] = supabase.from("season_entry_points").select("points")
            .eq("tournament_id", value: id).eq("user_id", value: userID).limit(1).execute().value
        async let players: [Player] = fetchAll {
            supabase.from("players").select("id, name, seed, country, ranking").eq("tournament_id", value: id)
                .order("name").order("id").range(from: $0, to: $1)
        }
        async let results: [PlayerResult] = fetchAll {
            supabase.from("player_results").select("player_id, round_id, result").in("round_id", values: roundIDs)
                .order("player_id").order("round_id").range(from: $0, to: $1)
        }
        async let matches: [Match] = fetchAll {
            supabase.from("matches").select().eq("tournament_id", value: id).order("id").range(from: $0, to: $1)
        }
        async let me = loadMe(tournamentID: id, userID: userID)
        return try await TournamentDetail(
            tournament: tournament, rounds: rounds, players: players, results: results, matches: matches, me: me,
            myPoints: points.first?.points ?? 0
        )
    }

    struct Missing: LocalizedError {
        var errorDescription: String? { String(localized: .tournamentNotFound) }
    }

    private static func loadMe(tournamentID: UUID, userID: UUID) async throws -> Me? {
        nonisolated struct Entry: Decodable, Sendable { let id: UUID }
        nonisolated struct Pick: Decodable, Sendable { let round_id: UUID; let player_id: UUID }
        nonisolated struct Waiver: Decodable, Sendable { let round_id: UUID }
        nonisolated struct Champion: Decodable, Sendable { let player_id: UUID }

        let entries: [Entry] = try await supabase.from("entries").select("id")
            .eq("tournament_id", value: tournamentID).eq("user_id", value: userID).limit(1).execute().value
        guard let entry = entries.first else { return nil }
        async let status: [EntryStatus] = supabase.from("entry_status").select().eq("entry_id", value: entry.id).execute().value
        async let picks: [Pick] = supabase.from("picks").select("round_id, player_id").eq("entry_id", value: entry.id).execute().value
        async let waivers: [Waiver] = supabase.from("pick_waivers").select("round_id").eq("entry_id", value: entry.id).execute().value
        async let champion: [Champion] = supabase.from("champion_picks").select("player_id").eq("entry_id", value: entry.id).execute().value
        return try await Me(
            entryID: entry.id, status: status.first,
            picks: Dictionary(picks.map { ($0.round_id, $0.player_id) }, uniquingKeysWith: { a, _ in a }),
            waived: Set(waivers.map(\.round_id)), champion: champion.first?.player_id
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
