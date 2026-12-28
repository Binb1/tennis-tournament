import Foundation
import Supabase

/// What a tournament page reads: the tournament, its rounds, and my own entry. Reads only what the frame needs.
/// (The leaderboard and the draw load their own data.)
struct TournamentDetail {
    let tournament: Tournament
    let rounds: [Round]
    /// nil when I have not joined.
    let me: Me?
    /// My season points here so far (0 when not joined).
    let myPoints: Int

    struct Me {
        let entryID: UUID
        let status: EntryStatus?
        /// Round id to player id.
        let picks: [UUID: UUID]
        let waived: Set<UUID>
        let names: [UUID: String]
        /// Result of a player in a round, "<player id>:<round id>".
        let results: [String: String?]
        /// The first round each picked player lost, 0 when he withdrew before round 1.
        let lostRound: [UUID: Int]
    }

    /// One round of my run, for the recap line.
    struct Step: Identifiable {
        enum State { case won, lost, pending, missing, waived, open }
        let round: Round
        /// nil: the round comes after my elimination.
        let state: State?
        let player: String?
        var id: UUID { round.id }
    }

    /// My run, one step per round: how each locked round went, then the ones still to come. Empty until a round has locked.
    func recap(now: Date) -> [Step] {
        guard let me, rounds.contains(where: { $0.locksAt <= now }) else { return [] }
        let out = me.status?.eliminatedRound
        return rounds.map { round in
            let player = me.picks[round.id]
            let name = player.flatMap { me.names[$0] }
            if round.locksAt > now {
                return Step(round: round, state: out == nil ? .open : nil, player: out == nil ? name : nil)
            }
            if let out, round.idx > out { return Step(round: round, state: nil, player: nil) }
            guard let player else {
                return Step(round: round, state: me.waived.contains(round.id) ? .waived : .missing, player: nil)
            }
            // A player who already lost in an earlier round never plays this one: the pick is lost.
            let result = me.results["\(player):\(round.id)"] ?? nil
                ?? ((me.lostRound[player] ?? .max) < round.idx ? "lost" : nil)
            return Step(round: round, state: result == "won" ? .won : result == "lost" ? .lost : .pending, player: name)
        }
    }

    static func load(id: UUID, userID: UUID) async throws -> TournamentDetail {
        let found: [Tournament] = try await supabase.from("tournaments").select(Tournament.select).eq("id", value: id).execute().value
        guard let tournament = found.first else { throw Missing() }
        let rounds: [Round] = try await supabase.from("rounds").select().eq("tournament_id", value: id).order("idx").execute().value

        nonisolated struct Points: Decodable, Sendable { let points: Int }
        async let points: [Points] = supabase.from("season_entry_points").select("points")
            .eq("tournament_id", value: id).eq("user_id", value: userID).limit(1).execute().value
        nonisolated struct EntryID: Decodable, Sendable { let id: UUID }
        let mine: [EntryID] = try await supabase.from("entries").select("id")
            .eq("tournament_id", value: id).eq("user_id", value: userID).limit(1).execute().value
        var me: Me?
        if let entry = mine.first { me = try await loadMe(entryID: entry.id, rounds: rounds, tournamentID: id) }
        return TournamentDetail(tournament: tournament, rounds: rounds, me: me, myPoints: try await points.first?.points ?? 0)
    }

    struct Missing: LocalizedError {
        var errorDescription: String? { String(localized: .tournamentNotFound) }
    }

    private static func loadMe(entryID: UUID, rounds: [Round], tournamentID: UUID) async throws -> Me {
        nonisolated struct Pick: Decodable, Sendable { let round_id: UUID; let player_id: UUID }
        nonisolated struct Waiver: Decodable, Sendable { let round_id: UUID }
        nonisolated struct Name: Decodable, Sendable { let id: UUID; let name: String }
        nonisolated struct Slot: Decodable, Sendable { let player1_id: UUID?; let player2_id: UUID? }

        async let status: [EntryStatus] = supabase.from("entry_status").select().eq("entry_id", value: entryID).execute().value
        async let waivers: [Waiver] = supabase.from("pick_waivers").select("round_id").eq("entry_id", value: entryID).execute().value
        let picks: [Pick] = try await supabase.from("picks").select("round_id, player_id").eq("entry_id", value: entryID).execute().value
        let players = Array(Set(picks.map(\.player_id)))
        var names: [UUID: String] = [:]
        var results: [String: String?] = [:]
        var lostRound: [UUID: Int] = [:]
        if !players.isEmpty {
            let roundIDs = rounds.map(\.id)
            let idx = Dictionary(rounds.map { ($0.id, $0.idx) }, uniquingKeysWith: { a, _ in a })
            let rows: [Name] = try await supabase.from("players").select("id, name").in("id", values: players).execute().value
            names = Dictionary(rows.map { ($0.id, $0.name) }, uniquingKeysWith: { a, _ in a })
            let played: [PlayerResult] = try await fetchAll {
                supabase.from("player_results").select("player_id, round_id, result")
                    .in("round_id", values: roundIDs).in("player_id", values: players)
                    .order("player_id").order("round_id").range(from: $0, to: $1)
            }
            for r in played {
                results["\(r.playerID):\(r.roundID)"] = r.result
                if r.result == "lost", let i = idx[r.roundID], i < (lostRound[r.playerID] ?? .max) { lostRound[r.playerID] = i }
            }
            // Withdrawn: once the draw is out, a player in none of its matches was replaced: out before round 1.
            let drawn = try await supabase.from("matches").select("id", head: true, count: .exact)
                .eq("tournament_id", value: tournamentID).execute().count ?? 0
            if drawn > 0 {
                let list = players.map(\.uuidString).joined(separator: ",")
                let slots: [Slot] = try await fetchAll {
                    supabase.from("matches").select("player1_id, player2_id").eq("tournament_id", value: tournamentID)
                        .or("player1_id.in.(\(list)),player2_id.in.(\(list))").order("id").range(from: $0, to: $1)
                }
                let inDraw = Set(slots.flatMap { [$0.player1_id, $0.player2_id] }.compactMap { $0 })
                for p in players where !inDraw.contains(p) && lostRound[p] == nil { lostRound[p] = 0 }
            }
        }
        return Me(
            entryID: entryID, status: try await status.first, picks: Dictionary(picks.map { ($0.round_id, $0.player_id) }, uniquingKeysWith: { a, _ in a }),
            waived: Set(try await waivers.map(\.round_id)), names: names, results: results, lostRound: lostRound
        )
    }

    /// Joins the tournament (RPC `join_tournament`). The database may refuse: its message is thrown.
    static func join(_ id: UUID) async throws {
        try await supabase.rpc("join_tournament", params: ["p_tournament_id": id.uuidString]).execute()
    }
}
