import Foundation
import Supabase

/// What the Leaderboard tab reads besides the draw: who joined, how each entry stands and what they picked
/// (Leaderboard in src/pages/Tournament.tsx). Picks of a round that is not locked are never kept, except mine:
/// the database hides them from others, and so does the app.
struct Leaderboard {
    struct Entry: Identifiable, Hashable {
        let id: UUID
        let userID: UUID?
        let name: String
        let alive: Bool
        /// Rounds won in a row: what the ranking sorts on.
        let survived: Int
        let eliminatedRound: Int?
        /// Round id to player id.
        let picks: [UUID: UUID]
        let waived: Set<UUID>
        let champion: UUID?
    }

    /// An entry and its place. Entries with the same standing share a rank.
    struct Ranked: Identifiable {
        let entry: Entry
        let rank: Int
        let tied: Bool
        var id: UUID { entry.id }
    }

    /// Best first: alive, then rounds survived, then name.
    let entries: [Entry]

    /// The ranking of everyone, or of a league's members only: ranks are counted again among them.
    func ranking(among members: Set<UUID>?) -> [Ranked] {
        let list = members.map { members in entries.filter { $0.userID.map(members.contains) ?? false } } ?? entries
        return zip(list, ranks(list) { $0.alive == $1.alive && $0.survived == $1.survived })
            .map { Ranked(entry: $0, rank: $1.rank, tied: $1.tied) }
    }

    static func load(detail: TournamentDetail, userID: UUID, now: Date) async throws -> Leaderboard {
        let id = detail.tournament.id
        let roundIDs = detail.rounds.map(\.id)
        let locked = Set(detail.rounds.filter { $0.locksAt <= now }.map(\.id))

        async let entries: [EntryRow] = fetchAll {
            supabase.from("entries").select("id, user_id, profiles(username, deleted_at)").eq("tournament_id", value: id)
                .order("joined_at").order("id").range(from: $0, to: $1)
        }
        async let statuses: [StatusRow] = fetchAll {
            supabase.from("entry_status").select("entry_id, alive, eliminated_round, rounds_survived").eq("tournament_id", value: id)
                .order("entry_id").range(from: $0, to: $1)
        }
        async let picks: [PickRow] = roundIDs.isEmpty ? [] : fetchAll {
            supabase.from("picks").select("entry_id, round_id, player_id").in("round_id", values: roundIDs)
                .order("entry_id").order("round_id").range(from: $0, to: $1)
        }
        async let waivers: [WaiverRow] = roundIDs.isEmpty ? [] : fetchAll {
            supabase.from("pick_waivers").select("entry_id, round_id").in("round_id", values: roundIDs)
                .order("entry_id").order("round_id").range(from: $0, to: $1)
        }
        async let champions: [ChampionRow] = fetchAll {
            supabase.from("champion_picks").select("entry_id, player_id, entries!inner(tournament_id)")
                .eq("entries.tournament_id", value: id).order("entry_id").range(from: $0, to: $1)
        }

        let rows = try await entries
        let mine = rows.first { $0.user_id == userID }?.id
        let status = Dictionary(try await statuses.map { ($0.entry_id, $0) }, uniquingKeysWith: { a, _ in a })
        var pickOf: [UUID: [UUID: UUID]] = [:]
        for pick in try await picks where locked.contains(pick.round_id) || pick.entry_id == mine {
            pickOf[pick.entry_id, default: [:]][pick.round_id] = pick.player_id
        }
        var waived: [UUID: Set<UUID>] = [:]
        for waiver in try await waivers { waived[waiver.entry_id, default: []].insert(waiver.round_id) }
        // Admins can read every prediction before the lock: others' show once round 1 locks, as for picks.
        let predictionsOpen = detail.rounds.first { $0.idx == 1 }.map { $0.locksAt <= now } ?? false
        let champion = Dictionary(
            try await champions.filter { predictionsOpen || $0.entry_id == mine }.map { ($0.entry_id, $0.player_id) },
            uniquingKeysWith: { a, _ in a }
        )

        let all = rows.map { row in
            Entry(
                id: row.id, userID: row.user_id,
                name: row.profiles.flatMap { $0.deleted_at == nil ? $0.username : nil } ?? String(localized: .commonDeletedUser),
                alive: status[row.id]?.alive ?? true, survived: status[row.id]?.rounds_survived ?? 0,
                eliminatedRound: status[row.id]?.eliminated_round,
                picks: pickOf[row.id] ?? [:], waived: waived[row.id] ?? [], champion: champion[row.id]
            )
        }
        .sorted {
            if $0.alive != $1.alive { return $0.alive }
            if $0.survived != $1.survived { return $0.survived > $1.survived }
            return $0.name.localizedCompare($1.name) == .orderedAscending
        }
        return Leaderboard(entries: all)
    }
}

private nonisolated struct EntryRow: Decodable, Sendable {
    nonisolated struct Profile: Decodable, Sendable { let username: String; let deleted_at: String? }
    let id: UUID
    let user_id: UUID?
    let profiles: Profile?
}

private nonisolated struct StatusRow: Decodable, Sendable {
    let entry_id: UUID
    let alive: Bool
    let eliminated_round: Int?
    let rounds_survived: Int
}

private nonisolated struct PickRow: Decodable, Sendable { let entry_id: UUID; let round_id: UUID; let player_id: UUID }
private nonisolated struct WaiverRow: Decodable, Sendable { let entry_id: UUID; let round_id: UUID }
private nonisolated struct ChampionRow: Decodable, Sendable { let entry_id: UUID; let player_id: UUID }

/// The Leaderboard tab's data, kept by the page so that going from one tab to another does not read it all again.
@Observable
final class BoardStore {
    private(set) var board: Leaderboard?
    /// Why it could not load. The previous board, if any, stays on screen.
    private(set) var error: String?
    /// When the board shown comes from the offline copy: from when.
    private(set) var offlineSince: Date?
    /// The read of the page this board goes with (`TournamentStore.readAt`).
    private(set) var readAt: Date?

    func load(detail: TournamentDetail, userID: UUID, now: Date) async {
        do {
            let (loaded, since) = try await Offline.read { try await Leaderboard.load(detail: detail, userID: userID, now: now) }
            board = loaded
            offlineSince = since
            readAt = now
            error = nil
        } catch {
            if !wasCancelled(error) { self.error = errorText(error) }
        }
    }
}

// MARK: - One entry's run

extension TournamentDetail {
    /// An entry's rounds up to its elimination: the locked ones, then the one to pick. An open round shows no player
    /// unless the pick is mine (`Leaderboard` keeps no other).
    func run(of entry: Leaderboard.Entry, now: Date) -> [Step] {
        let out = entry.eliminatedRound ?? .max
        let current = rounds.first { $0.locksAt > now }
        return rounds.filter { $0.idx <= out && ($0.locksAt <= now || $0.id == current?.id) }.map { round in
            let player = entry.picks[round.id].flatMap { draw.players[$0] }
            return player == nil && round.locksAt > now
                ? Step(round: round, state: .open, player: nil) : step(round, player: player, waived: entry.waived)
        }
    }
}
